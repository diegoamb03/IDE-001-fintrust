"""
pipeline.py
===========
Orquestador ETL para el proyecto FinTrust.
Ejecuta en orden: validaciones → staging → analytics → vista BI

Estrategias por tabla:
  stg_customers    → CREATE OR REPLACE (cambia poco)
  stg_loans        → MERGE (detecta cambios de status y montos)
  stg_installments → MERGE (detecta cambios de status DUE/PARTIAL/PAID/LATE)
  stg_payments     → MERGE incremental (cursor: loaded_at)
  dm_cartera_diaria → CREATE OR REPLACE (recalcula desde staging limpio)

Uso:
    python pipeline.py                    # pipeline completo
    python pipeline.py --step staging     # solo staging
    python pipeline.py --step analytics   # solo analytics
    python pipeline.py --step views       # solo vista BI
"""

import argparse
import logging
import os
import sys
from datetime import datetime
from pathlib import Path

from google.cloud import bigquery

#  Configuración 
PROJECT_ID  = os.getenv("GCP_PROJECT", "ceiba-497203")
DATASET_STG = "stg_fintrust"
DATASET_DM  = "dm_fintrust"
SQL_DIR     = Path(__file__).parent.parent / "sql"

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s [%(levelname)s] %(message)s",
    handlers=[logging.StreamHandler(sys.stdout)]
)
log = logging.getLogger(__name__)


#  Cliente BigQuery 
def get_client() -> bigquery.Client:
    return bigquery.Client(project=PROJECT_ID)


#  Utilidades 
def ensure_dataset(client: bigquery.Client, dataset_id: str) -> None:
    """Crea el dataset si no existe."""
    dataset_ref = f"{PROJECT_ID}.{dataset_id}"
    dataset = bigquery.Dataset(dataset_ref)
    dataset.location = "US"
    client.create_dataset(dataset, exists_ok=True)
    log.info(f"Dataset listo: {dataset_ref}")


def run_sql_file(client: bigquery.Client, path: Path) -> bigquery.QueryJob:
    """Ejecuta un archivo SQL en BigQuery y retorna el job."""
    sql = path.read_text(encoding="utf-8")
    log.info(f"Ejecutando: {path.name}")
    job = client.query(sql)
    job.result()
    affected = job.num_dml_affected_rows or 0
    log.info(f"OK: {path.name} — filas afectadas: {affected:,}")
    return job


def run_sql_files_ordered(client: bigquery.Client, folder: Path, files: list) -> None:
    """Ejecuta una lista ordenada de archivos SQL."""
    for filename in files:
        path = folder / filename
        if path.exists():
            run_sql_file(client, path)
        else:
            log.warning(f"Archivo no encontrado: {path}")


#  Pasos del pipeline 
def table_exists(client: bigquery.Client, dataset: str, table: str) -> bool:
    """Verifica si una tabla existe en BigQuery."""
    try:
        client.get_table(f"{PROJECT_ID}.{dataset}.{table}")
        return True
    except Exception:
        return False

def table_exists(client: bigquery.Client, dataset: str, table: str) -> bool:
    """Verifica si una tabla existe en BigQuery."""
    try:
        client.get_table(f"{PROJECT_ID}.{dataset}.{table}")
        return True
    except Exception:
        return False

def step_staging(client: bigquery.Client) -> None:
    log.info("-> PASO 1: Staging")
    ensure_dataset(client, DATASET_STG)

    staging_dir = SQL_DIR / "02-staging"

    # stg_customers 
    run_sql_file(client, staging_dir / "stg_customers.sql")

    # stg_loans 
    if not table_exists(client, DATASET_STG, "stg_loans"):
        log.info("Primera carga: stg_loans → CREATE OR REPLACE")
        run_sql_file(client, staging_dir / "stg_loans_init.sql")
    else:
        log.info("Carga incremental: stg_loans → MERGE")
        run_sql_file(client, staging_dir / "stg_loans.sql")

    # stg_installments 
    if not table_exists(client, DATASET_STG, "stg_installments"):
        log.info("Primera carga: stg_installments → CREATE OR REPLACE")
        run_sql_file(client, staging_dir / "stg_installments_init.sql")
    else:
        log.info("Carga incremental: stg_installments → MERGE")
        run_sql_file(client, staging_dir / "stg_installments.sql")

    # stg_payments E
    if not table_exists(client, DATASET_STG, "stg_payments"):
        log.info("Primera carga: stg_payments → CREATE OR REPLACE")
        run_sql_file(client, staging_dir / "stg_payments_init.sql")
    else:
        log.info("Carga incremental: stg_payments → MERGE")
        run_sql_file(client, staging_dir / "stg_payments.sql")

    log.info("Staging completado" )


def step_analytics(client: bigquery.Client) -> None:
    log.info("-> PASO 2: Analytics (Data Mart) ───────────────────────")
    ensure_dataset(client, DATASET_DM)
    run_sql_file(client, SQL_DIR / "03-analytics" / "dm_cartera_diaria.sql")
    log.info("Data mart completado ")


def step_views(client: bigquery.Client) -> None:
    log.info("->PASO 3: Vista BI")
    run_sql_file(client, SQL_DIR / "04-queries-negocio" / "q05_dataset_bi.sql")
    log.info("Vista BI lista")


#-> Main
def main(step: str = "all") -> None:
    start = datetime.now()
    log.info(f"{'='*55}")
    log.info(f"Pipeline FinTrust — {start:%Y-%m-%d %H:%M:%S}")
    log.info(f"Proyecto: {PROJECT_ID} | Step: {step}")
    log.info(f"{'='*55}")

    client = get_client()

    try:
        if step in ("all", "staging"):
            step_staging(client)

        if step in ("all", "analytics"):
            step_analytics(client)

        if step in ("all", "views"):
            step_views(client)

    except Exception as e:
        log.error(f"Error en pipeline: {e}")
        raise

    elapsed = (datetime.now() - start).seconds
    log.info(f"{'='*55}")
    log.info(f"Pipeline completado en {elapsed}s ---------------------")
    log.info(f"{'='*55}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Pipeline ETL FinTrust")
    parser.add_argument(
        "--step",
        choices=["all", "staging", "analytics", "views"],
        default="all",
        help="Paso a ejecutar (default: all)"
    )
    args = parser.parse_args()
    main(step=args.step)
