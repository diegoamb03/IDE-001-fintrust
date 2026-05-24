# IDE-001-fintrust — FinTrust Data Pipeline

Solución analítica de punta a punta para FinTrust, fintech de crédito de consumo.  
Construida sobre **GCP + BigQuery + Python**.

![Python](https://img.shields.io/badge/Python-3.11-blue)
![BigQuery](https://img.shields.io/badge/BigQuery-GCP-orange)
![Status](https://img.shields.io/badge/Status-Complete-green)

---

## Arquitectura

```
raw_fintrust (fuente — inmutable)
      ↓
stg_fintrust (limpieza, estandarización, flags de calidad)
      ↓
dm_fintrust  (data mart analítico para BI)
      ↓
vw_dashboard_cartera (vista lista para Looker Studio / Power BI)
```

---

## Estructura del repositorio

```
IDE-001-fintrust/
├── README.md
├── docs/
│   ├── decisiones-tecnicas.md
│   └── evidencia-calidad-datos.md
├── sql/
│   ├── 01-raw/
│   │   └── create_raw_tables.sql
│   ├── 02-staging/
│   │   ├── stg_customers.sql            ← CREATE OR REPLACE (siempre)
│   │   ├── stg_loans_init.sql           ← primera carga (CREATE OR REPLACE)
│   │   ├── stg_loans.sql                ← cargas siguientes (MERGE)
│   │   ├── stg_installments_init.sql    ← primera carga (CREATE OR REPLACE)
│   │   ├── stg_installments.sql         ← cargas siguientes (MERGE)
│   │   ├── stg_payments_init.sql        ← primera carga (CREATE OR REPLACE)
│   │   └── stg_payments.sql             ← cargas siguientes (MERGE incremental)
│   ├── 03-analytics/
│   │   └── dm_cartera_diaria.sql
│   └── 04-queries-negocio/
│       ├── q01_desembolso_diario.sql
│       ├── q02_recaudo_diario.sql
│       ├── q03_cartera_por_cohorte.sql
│       ├── q04_top_atraso.sql
│       └── q05_dataset_bi.sql
├── python/
│   ├── pipeline.py
│   ├── validations.py
│   └── requirements.txt
└── bonus/
    └── llm_proposal.md
```

---

## Estrategia de actualización por tabla

| Tabla | Primera carga | Cargas siguientes | Justificación |
|---|---|---|---|
| `stg_customers` | `CREATE OR REPLACE` | `CREATE OR REPLACE` | 35 clientes, cambia muy poco |
| `stg_loans` | `_init.sql` | MERGE | Detecta cambios en `loan_status` y montos |
| `stg_installments` | `_init.sql` | MERGE | Detecta cambios de status (DUE→PARTIAL→PAID→LATE) |
| `stg_payments` | `_init.sql` | MERGE incremental | Crece diario, cursor `loaded_at` |
| `dm_cartera_diaria` | `CREATE OR REPLACE` | `CREATE OR REPLACE` | Recalcula saldo real completo desde staging |

El pipeline detecta automáticamente si es primera carga o incremental — no requiere configuración manual.

---

## Setup rápido

### 1. Instalar dependencias

```bash
cd python
pip install -r requirements.txt
```

### 2. Autenticarse con GCP

```bash
gcloud auth application-default login
gcloud config set project ceiba-497203
```

### 3. Ejecutar validaciones de calidad

```bash
python python/validations.py
```

### 4. Ejecutar pipeline completo

```bash
python python/pipeline.py
```

O por pasos:

```bash
python python/pipeline.py --step staging    # solo staging
python python/pipeline.py --step analytics  # solo data mart
python python/pipeline.py --step views      # solo vista BI
```

---

## Orden de ejecución SQL (manual)

Si prefieres correr los SQL directamente en BigQuery Console:

```
-- Primera vez
01-raw/create_raw_tables.sql
02-staging/stg_customers.sql
02-staging/stg_loans_init.sql
02-staging/stg_installments_init.sql
02-staging/stg_payments_init.sql
03-analytics/dm_cartera_diaria.sql
04-queries-negocio/q05_dataset_bi.sql

-- Ejecuciones siguientes
02-staging/stg_customers.sql
02-staging/stg_loans.sql
02-staging/stg_installments.sql
02-staging/stg_payments.sql
03-analytics/dm_cartera_diaria.sql
```

---

## Proyecto GCP

| Campo | Valor |
|---|---|
| Project | `ceiba-497203` |
| Dataset raw | `raw_fintrust` |
| Dataset staging | `stg_fintrust` |
| Dataset analytics | `dm_fintrust` |
| Region | `US` |

---

## Preguntas de negocio respondidas

| # | Pregunta | Script |
|---|---|---|
| 1 | Desembolso total por día, ciudad y segmento | `q01_desembolso_diario.sql` |
| 2 | Recaudo diario total y recaudo en mora | `q02_recaudo_diario.sql` |
| 3 | Cartera al día vs mora por cohorte | `q03_cartera_por_cohorte.sql` |
| 4 | Top 10 créditos con mayor atraso | `q04_top_atraso.sql` |
| 5 | Vista lista para BI | `q05_dataset_bi.sql` |

---

## Uso de IA

Este proyecto fue desarrollado con asistencia de Claude (Anthropic) para:
- Generación y revisión de queries SQL analíticas
- Diseño de la capa staging y data mart
- Identificación de issues de calidad de datos
- Estructura del pipeline Python

Todas las queries fueron revisadas, validadas contra los datos reales en BigQuery y ajustadas según los resultados obtenidos.
