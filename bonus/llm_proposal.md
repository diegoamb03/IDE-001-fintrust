# Bonus: Propuesta de uso de LLMs

## Enfoque elegido: Explicación automática de anomalías de cartera

### Problema
El equipo financiero detecta anomalías en los indicadores diarios (picos de mora, caídas en recaudo, cohortes con deterioro acelerado) pero no siempre tiene contexto inmediato para interpretarlas. Hoy generan los números pero redactan el análisis manualmente.

### Propuesta
Un módulo ligero que toma los resultados de las queries de negocio, detecta variaciones significativas respecto al día anterior, y genera automáticamente una explicación en lenguaje natural usando Claude.

### Arquitectura

```
dm_fintrust.vw_dashboard_cartera
        ↓
  Python: detectar anomalías
  (variación > 15% vs día anterior)
        ↓
  Claude API (claude-sonnet-4-6)
  prompt: "Dado este resumen de cartera,
           explica en 3 bullets qué cambió
           y qué riesgo representa"
        ↓
  Texto narrativo → correo / Slack / Looker
```

### Ejemplo de output

**Input (métricas del día):**
```json
{
  "fecha": "2025-04-15",
  "total_recaudado": 1776800,
  "pct_mora": 48.21,
  "pct_mora_ayer": 12.5,
  "nuevos_creditos": 3,
  "cohorte_mayor_deterioro": "2025-01-01"
}
```

**Output generado por Claude:**
> - El porcentaje de recaudo en mora subió de 12.5% a 48.2% en un día, señal de que los pagos del día fueron principalmente de clientes con cuotas vencidas, no recaudo corriente.
> - La cohorte de enero 2025 muestra el mayor deterioro: revisar si hay concentración de clientes del segmento SME con ratio deuda/ingreso alto.
> - Se recomienda activar gestión de cobranza preventiva sobre los 3 créditos nuevos desembolsados hoy antes de que entren en ventana de mora.

### Límites y consideraciones
- No reemplaza el juicio del analista — es una primera capa de interpretación
- Requiere prompt engineering cuidadoso para evitar alucinaciones en contexto financiero
- El modelo no tiene acceso directo a BigQuery — recibe solo el resumen en JSON
- En producción se correría como parte del pipeline diario post-carga

### Código prototipo

```python
import anthropic
import json

def explain_portfolio_anomalies(metrics: dict) -> str:
    client = anthropic.Anthropic()
    
    prompt = f"""
    Eres un analista financiero senior de una fintech de crédito de consumo.
    Analiza estas métricas diarias de cartera y genera exactamente 3 bullets
    explicando qué cambió, por qué es relevante y qué acción recomiendas.
    Sé conciso y directo. No inventes datos que no estén en el input.
    
    Métricas:
    {json.dumps(metrics, ensure_ascii=False, indent=2)}
    """
    
    response = client.messages.create(
        model="claude-sonnet-4-6",
        max_tokens=400,
        messages=[{"role": "user", "content": prompt}]
    )
    
    return response.content[0].text

# Uso
metrics = {
    "fecha": "2025-04-15",
    "total_recaudado": 1776800,
    "pct_mora_hoy": 48.21,
    "pct_mora_ayer": 12.5,
    "nuevos_creditos_hoy": 3,
    "cohorte_mayor_deterioro": "2025-01-01",
    "creditos_default": 2
}

explicacion = explain_portfolio_anomalies(metrics)
print(explicacion)
```

### Esfuerzo estimado
- Prototipo funcional: 1 día
- Integrado al pipeline con envío por email: 2-3 días adicionales
- No requiere infraestructura adicional más allá de la API key de Anthropic
