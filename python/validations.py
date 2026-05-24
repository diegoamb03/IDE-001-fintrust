"""

Controles de calidad de datos para el proyecto FinTrust.
Ejecuta checks sobre raw_fintrust y reporta resultados.


"""

import argparse
import logging
import os
import sys
from dataclasses import dataclass, field
from typing import List

from google.cloud import bigquery

PROJECT_ID = os.getenv("GCP_PROJECT", "ceiba-497203")
DATASET    = "raw_fintrust"

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s [%(levelname)s] %(message)s",
    handlers=[logging.StreamHandler(sys.stdout)]
)
log = logging.getLogger(__name__)


#  Estructura de resultado 
@dataclass
class CheckResult:
    table:       str
    check_name:  str
    status:      str   
    value:       int   = 0
    description: str   = ""


#  Runner 
def run_check(
    client: bigquery.Client,
    table: str,
    check_name: str,
    sql: str,
    threshold: int = 0,
    warn_only: bool = False
) -> CheckResult:
    """Ejecuta una query de validación y retorna el resultado."""
    try:
        rows = list(client.query(sql).result())
        value = rows[0][0] if rows else 0
        if value > threshold:
            status = "WARN" if warn_only else "FAIL"
        else:
            status = "PASS"
        result = CheckResult(table=table, check_name=check_name, status=status, value=value)
    except Exception as e:
        result = CheckResult(
            table=table, check_name=check_name,
            status="FAIL", value=-1, description=str(e)
        )
    icon = {"PASS": "", "WARN": "", "FAIL": ""}.get(result.status, "?")
    log.info(f"{icon} [{table}] {check_name}: {result.value} → {result.status}")
    return result


#  Checks por tabla 
def check_customers(client: bigquery.Client) -> List[CheckResult]:
    t = f"`{PROJECT_ID}.{DATASET}.customers`"
    results = []

    results.append(run_check(client, "customers", "duplicados_customer_id",
        f"SELECT COUNT(*) - COUNT(DISTINCT customer_id) FROM {t}"))

    results.append(run_check(client, "customers", "nulos_customer_id",
        f"SELECT COUNTIF(customer_id IS NULL) FROM {t}"))

    results.append(run_check(client, "customers", "ingreso_cero_o_negativo",
        f"SELECT COUNTIF(monthly_income <= 0) FROM {t}", warn_only=True))

    results.append(run_check(client, "customers", "segmento_invalido",
        f"""SELECT COUNTIF(segment NOT IN ('Mass Market','Premium','SME'))
            FROM {t}""", warn_only=True))

    return results


def check_loans(client: bigquery.Client) -> List[CheckResult]:
    t  = f"`{PROJECT_ID}.{DATASET}.loans`"
    tc = f"`{PROJECT_ID}.{DATASET}.customers`"
    results = []

    results.append(run_check(client, "loans", "duplicados_loan_id",
        f"SELECT COUNT(*) - COUNT(DISTINCT loan_id) FROM {t}"))

    results.append(run_check(client, "loans", "nulos_loan_id",
        f"SELECT COUNTIF(loan_id IS NULL) FROM {t}"))

    results.append(run_check(client, "loans", "monto_cero_o_negativo",
        f"SELECT COUNTIF(principal_amount <= 0) FROM {t}"))

    results.append(run_check(client, "loans", "tasa_fuera_rango",
        f"SELECT COUNTIF(annual_rate <= 0 OR annual_rate > 1) FROM {t}"))

    results.append(run_check(client, "loans", "creditos_sin_cliente",
        f"""SELECT COUNT(*) FROM {t} l
            LEFT JOIN {tc} c USING (customer_id)
            WHERE c.customer_id IS NULL"""))

    results.append(run_check(client, "loans", "estado_invalido",
        f"""SELECT COUNTIF(loan_status NOT IN ('ACTIVE','CLOSED','DEFAULT'))
            FROM {t}"""))

    return results


def check_installments(client: bigquery.Client) -> List[CheckResult]:
    t  = f"`{PROJECT_ID}.{DATASET}.installments`"
    tl = f"`{PROJECT_ID}.{DATASET}.loans`"
    results = []

    results.append(run_check(client, "installments", "duplicados_installment_id",
        f"SELECT COUNT(*) - COUNT(DISTINCT installment_id) FROM {t}"))

    results.append(run_check(client, "installments", "nulos_installment_id",
        f"SELECT COUNTIF(installment_id IS NULL) FROM {t}"))

    results.append(run_check(client, "installments", "cuotas_sin_loan_valido",
        f"""SELECT COUNT(*) FROM {t} i
            LEFT JOIN {tl} l USING (loan_id)
            WHERE l.loan_id IS NULL"""))

    results.append(run_check(client, "installments", "numero_cuota_fuera_rango",
        f"""SELECT COUNT(*) FROM {t} i
            JOIN {tl} l USING (loan_id)
            WHERE i.installment_number > l.term_months""", warn_only=True))

    results.append(run_check(client, "installments", "estado_invalido",
        f"""SELECT COUNTIF(installment_status NOT IN
                ('PAID','DUE','LATE','PARTIAL'))
            FROM {t}"""))

    results.append(run_check(client, "installments", "status_nulo",
        f"SELECT COUNTIF(installment_status IS NULL) FROM {t}", warn_only=True))

    return results


def check_payments(client: bigquery.Client) -> List[CheckResult]:
    t  = f"`{PROJECT_ID}.{DATASET}.payments`"
    ti = f"`{PROJECT_ID}.{DATASET}.installments`"
    results = []

    results.append(run_check(client, "payments", "duplicados_payment_id",
        f"SELECT COUNT(*) - COUNT(DISTINCT payment_id) FROM {t}"))

    results.append(run_check(client, "payments", "monto_cero_o_negativo",
        f"SELECT COUNTIF(payment_amount <= 0) FROM {t}", warn_only=True))

    results.append(run_check(client, "payments", "canal_nulo",
        f"SELECT COUNTIF(payment_channel IS NULL) FROM {t}", warn_only=True))

    results.append(run_check(client, "payments", "fk_installment_rota",
        f"""SELECT COUNT(*) FROM {t} p
            LEFT JOIN {ti} i USING (installment_id)
            WHERE p.installment_id IS NOT NULL
              AND i.installment_id IS NULL""", warn_only=True))

    results.append(run_check(client, "payments", "estado_invalido",
        f"""SELECT COUNTIF(payment_status NOT IN ('CONFIRMED','REJECTED','PENDING'))
            FROM {t}"""))

    return results


# Reporte final 
def print_report(results: List[CheckResult]) -> None:
    total  = len(results)
    passed = sum(1 for r in results if r.status == "PASS")
    warned = sum(1 for r in results if r.status == "WARN")
    failed = sum(1 for r in results if r.status == "FAIL")

    log.info("=" * 55)
    log.info(f"REPORTE DE CALIDAD — {total} checks")
    log.info(f"   PASS: {passed}    WARN: {warned}   FAIL: {failed}")
    log.info("=" * 55)

    if failed > 0:
        log.error("Checks FAIL detectados — revisar antes de continuar:")
        for r in results:
            if r.status == "FAIL":
                log.error(f"  [{r.table}] {r.check_name} = {r.value}")
        sys.exit(1)
    else:
        log.info("Todos los checks críticos pasaron ")


# Main 
def main(table: str = "all") -> None:
    client  = bigquery.Client(project=PROJECT_ID)
    results = []

    runners = {
        "customers":    check_customers,
        "loans":        check_loans,
        "installments": check_installments,
        "payments":     check_payments,
    }

    if table == "all":
        for fn in runners.values():
            results.extend(fn(client))
    elif table in runners:
        results.extend(runners[table](client))
    else:
        log.error(f"Tabla desconocida: {table}")
        sys.exit(1)

    print_report(results)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Validaciones de calidad FinTrust")
    parser.add_argument(
        "--table",
        choices=["all", "customers", "loans", "installments", "payments"],
        default="all"
    )
    args = parser.parse_args()
    main(table=args.table)
