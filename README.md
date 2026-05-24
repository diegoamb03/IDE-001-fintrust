# IDE-001-fintrust — FinTrust Data Pipeline

Solución analítica de punta a punta para FinTrust, fintech de crédito de consumo.  
Construida sobre **GCP + BigQuery + Python**.

---

## Arquitectura

```
raw_fintrust (fuente)
      ↓
stg_fintrust (limpieza y estandarización)
      ↓
dm_fintrust  (data mart analítico para BI)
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
│   │   ├── stg_customers.sql
│   │   ├── stg_loans.sql
│   │   ├── stg_installments.sql
│   │   └── stg_payments.sql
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

## Setup rápido

### 1. Instalar dependencias

```bash
cd python
pip install -r requirements.txt
```

### 2. Configurar credenciales GCP

```bash
export GOOGLE_APPLICATION_CREDENTIALS="/ruta/a/service-account.json"
export GCP_PROJECT="ceiba-497203"
```

### 3. Ejecutar validaciones de calidad

```bash
python python/validations.py
```

### 4. Ejecutar pipeline completo

```bash
python python/pipeline.py
```

---

## Orden de ejecución SQL

```
01-raw/create_raw_tables.sql        ← solo si las tablas no existen
02-staging/stg_customers.sql
02-staging/stg_loans.sql
02-staging/stg_installments.sql
02-staging/stg_payments.sql
03-analytics/dm_cartera_diaria.sql
04-queries-negocio/*.sql            ← consultas de negocio sobre el DM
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

## Uso de IA


- Diseño de la capa staging y data mart
- Identificación de issues de calidad de datos

Todas las queries fueron revisadas, validadas contra los datos reales y ajustadas según los resultados obtenidos en BigQuery.
