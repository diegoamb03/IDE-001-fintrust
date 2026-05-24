# Evidencia de validaciones de calidad de datos

## Resumen ejecutivo

| Tabla | Registros | Checks | PASS | WARN | FAIL |
|---|---|---|---|---|---|
| customers | 35 | 4 | 3 | 1 | 0 |
| loans | 45 | 6 | 6 | 0 | 0 |
| installments | 135 | 6 | 4 | 2 | 0 |
| payments | 107 | 5 | 2 | 3 | 0 |
| **Total** | **322** | **21** | **15** | **6** | **0** |

---

## Hallazgos detallados

### customers
| Check | Resultado | Valor | Acción |
|---|---|---|---|
| Duplicados customer_id |   PASS | 0 | — |
| Nulos customer_id |   PASS | 0 | — |
| Ingreso cero o negativo |   PASS | 0 | — |
| Segmento inválido |   WARN | 0 | Monitorear |

### loans
| Check | Resultado | Valor | Acción |
|---|---|---|---|
| Duplicados loan_id |   PASS | 0 | — |
| Nulos loan_id |   PASS | 0 | — |
| Monto cero o negativo |   PASS | 0 | — |
| Tasa fuera de rango |   PASS | 0 | — |
| Créditos sin cliente |   PASS | 0 | — |
| Estado inválido |   PASS | 0 | — |

### installments
| Check | Resultado | Valor | Acción |
|---|---|---|---|
| Duplicados installment_id |   PASS | 0 | — |
| Nulos installment_id |   PASS | 0 | — |
| Cuotas sin loan válido |   PASS | 0 | — |
| Número cuota fuera de rango |   WARN | 1 | I135/L003: installment_number=99 en crédito 10 meses → excluida en staging |
| Estado inválido |   PASS | 0 | — |
| Status nulo |   WARN | 1 | 1 cuota sin status → excluida en staging |

### payments
| Check | Resultado | Valor | Acción |
|---|---|---|---|
| Duplicados payment_id |   PASS | 0 | — |
| Monto cero o negativo |   WARN | 1 | P106: payment_amount=0 → excluido en staging |
| Canal nulo |   WARN | varios | Imputado como 'UNKNOWN' en staging |
| FK installment rota |   WARN | 1 | P101: installment_id inválido → reasignado a I031 en staging |
| Estado inválido |   PASS | 0 | — |

---

## Correcciones aplicadas en staging

### P106 — Pago con monto $0
```
payment_id: P106
loan_id:    L021
installment_id: I081
payment_amount: 0
payment_channel: BRANCH
loaded_at: 2026-05-23
```
**Acción**: excluido con filtro `payment_amount > 0` en `stg_payments`.

### P101 — FK rota a installments
```
payment_id: P101
loan_id:    L010
installment_id: [no existe en installments]
payment_amount: 1,450,000
payment_date: 2025-03-28
```
**Contexto**: L010 tiene cuota I031 (DUE, 2025-03-20, $1,466,666) consistente con el monto pagado.  
**Acción**: reasignado `installment_id = 'I031'` con flag `_installment_corrected = TRUE`.

### I135 — Número de cuota anómalo
```
installment_id: I135
loan_id: L003 (term_months=10)
installment_number: 99
```
**Acción**: excluida con flag `_has_anomaly = TRUE` en `stg_installments`.

### payment_channel NULL
**Acción**: imputado como `'UNKNOWN'` con flag `_channel_imputed = TRUE`.

---

## Recomendaciones a la fuente

1. Implementar constraint `payment_amount > 0` en la API de registro de pagos
2. Validar FK `installment_id` antes de persistir pagos
3. Validar `installment_number <= term_months` al generar el plan de cuotas
4. Hacer obligatorio el campo `payment_channel` en el formulario de pago
