# Decisiones técnicas, supuestos y riesgos

## Arquitectura de capas

| Capa | Dataset BQ | Propósito |
|---|---|---|
| Raw | `raw_fintrust` | Fuente sin modificar — inmutable |
| Staging | `stg_fintrust` | Limpieza, estandarización, flags de calidad |
| Analytics | `dm_fintrust` | Data mart listo para BI |

Se eligió ELT sobre ETL: las transformaciones ocurren dentro de BigQuery aprovechando su capacidad de cómputo, sin infraestructura adicional.

---

## Decisiones de diseño

### 1. Staging como tablas físicas, no vistas
Las capas `stg_*` se crean como tablas físicas en lugar de vistas para:
- Aislar errores de fuente sin impactar el data mart
- Permitir auditoría de transformaciones aplicadas
- Mejorar rendimiento de queries analíticas downstream

### 2. Estrategia de actualización por tabla

Cada tabla tiene una estrategia distinta según su frecuencia de cambio y volumen:

| Tabla | Estrategia | Justificación |
|---|---|---|
| `stg_customers` | `CREATE OR REPLACE` | 35 clientes, cambia muy poco |
| `stg_loans` | MERGE | Status cambia (ACTIVE→DEFAULT→CLOSED), posibles refinanciaciones |
| `stg_installments` | MERGE | Status cambia diario (DUE→PARTIAL→PAID→LATE) |
| `stg_payments` | MERGE incremental | Crece diario, usa `loaded_at` como cursor |
| `dm_cartera_diaria` | `CREATE OR REPLACE` | Recalcula saldo real completo desde staging limpio |

#### Por qué MERGE en loans e installments y no CREATE OR REPLACE

`loans` y `installments` tienen campos que pueden cambiar en la fuente:

- `loan_status`: un crédito pasa de ACTIVE → DEFAULT → CLOSED
- `installment_status`: una cuota pasa de DUE → PARTIAL → PAID
- `principal_amount`, `annual_rate`: pueden cambiar por refinanciación
- `principal_due`, `interest_due`: pueden ajustarse en la fuente

Con `CREATE OR REPLACE` estos cambios se capturan pero se pierde trazabilidad de cuándo ocurrieron. Con MERGE se actualiza solo lo que cambió, preservando `_loaded_at` como marca de tiempo del cambio.

#### Por qué el saldo PARTIAL no requiere MERGE especial

En el modelo, `installments` guarda el **plan original** de la cuota. El monto pagado parcialmente vive en `payments`. Por eso el MERGE de `stg_installments` solo necesita detectar el cambio de status (DUE→PARTIAL) — el saldo pendiente real se calcula siempre en `dm_cartera_diaria` restando los pagos:

```sql
GREATEST(
  (principal_due + interest_due) - COALESCE(total_paid, 0),
  0
) AS saldo_pendiente
```

### 3. Granularidad del data mart: por cuota
`dm_cartera_diaria` tiene una fila por cuota (no por crédito ni por cliente). Esto permite:
- Filtrar por cualquier combinación de dimensiones en BI
- Calcular buckets de mora a nivel cuota (PAR30, PAR60, PAR90)
- Agregar a cualquier nivel: cliente, crédito, cohorte, ciudad


---

## Supuestos

1. installment_status refleja el estado actual de la cuota, no histórico. Para análisis de mora se usa `payment_date > due_date` como señal complementaria de verdad.
2. annual_rate está expresada en decimales (0.21 = 21% anual). Valores > 1 se consideran errores de carga.
3. Cuotas PARTIAL se tratan como mora: el cliente no cubrió el monto completo en la fecha de vencimiento.
4. El campo payment_status = 'CONFIRMED'` es el único estado válido para recaudo. Estados `REJECTED` y `PENDING` se excluyen del análisis financiero.
5. La fecha de referencia para días de atraso es `CURRENT_DATE()` — en producción sería parametrizable por fecha de corte.
6. El saldo pendiente de cuotas `PARTIAL` se calcula restando pagos registrados en `payments`. Si un pago parcial no tiene `installment_id` válido, el saldo puede estar sobreestimado.

---

## Riesgos conocidos

| Riesgo | Impacto | Mitigación |
|---|---|---|
| `installment_status` no se actualiza en tiempo real en la fuente | Mora subestimada | Complementar con `payment_date > due_date` en el data mart |
| Pagos sin `installment_id` válido (FK rota) | Recaudo no aplicado a cuotas | Flag `_installment_corrected` en staging + check en `validations.py` |
| Cuotas PARTIAL sin monto parcial explícito en `installments` | Saldo pendiente aproximado | Descontar desde `payments` en `dm_cartera_diaria` |
| Canal de pago NULL | Reportes de canal incompletos | Imputar como `UNKNOWN` + investigar fuente operativa |
| `installment_number = 99` | Cuota fantasma infla cartera | Excluir con flag `_has_anomaly` en staging |

---

## Incrementalidad y monitoreo (propuesta productiva)

```
raw_fintrust (fuente operativa)
      ↓
stg_customers    → CREATE OR REPLACE diario
stg_loans        → MERGE (detecta loan_status, montos)
stg_installments → MERGE (detecta installment_status, montos cuota)
stg_payments     → MERGE incremental (cursor: loaded_at)
      ↓
dm_cartera_diaria → CREATE OR REPLACE (recalcula saldo real)
      ↓
vw_dashboard_cartera → vista siempre fresca para BI
```

Para monitoreo en producción se recomendaría:
- Tabla `pipeline_runs` en BigQuery con timestamp, paso, filas afectadas y status por ejecución
- Alertas en Cloud Monitoring sobre duración del job y filas procesadas = 0
- Notificación por email/Slack si `validations.py` detecta checks FAIL antes de correr staging
- Cloud Scheduler para disparar `pipeline.py` diariamente a las 2:00 AM
