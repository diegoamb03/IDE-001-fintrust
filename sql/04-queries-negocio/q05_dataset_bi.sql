
-- q05_dataset_bi.sql
-- Vista lista para conectar con Looker Studio / Power BI / Tableau
-- Granularidad: una fila por cuota — todas las dimensiones y métricas
-- Crear como vista para que siempre refleje datos frescos


CREATE OR REPLACE VIEW `ceiba-497203.dm_fintrust.vw_dashboard_cartera` AS
SELECT
  -- ── Fecha de referencia ──────────────────────────────────
  CURRENT_DATE()                            AS fecha_reporte,

  -- ── Dimensiones de cliente ───────────────────────────────
  customer_id,
  full_name                                 AS cliente,
  city                                      AS ciudad,
  segment                                   AS segmento,
  monthly_income                            AS ingreso_mensual,

  -- ── Dimensiones de crédito ───────────────────────────────
  loan_id,
  origination_date                          AS fecha_desembolso,
  cohort_month                              AS cohorte_mes,
  principal_amount                          AS monto_desembolsado,
  annual_rate                               AS tasa_anual,
  term_months                               AS plazo_meses,
  loan_status                               AS estado_credito,
  product_type                              AS producto,

  -- ── Dimensiones de cuota ─────────────────────────────────
  installment_id,
  installment_number                        AS numero_cuota,
  due_date                                  AS fecha_vencimiento,
  principal_due                             AS capital_cuota,
  interest_due                              AS interes_cuota,
  cuota_total,
  installment_status                        AS estado_cuota,

  -- ── Métricas de pago ─────────────────────────────────────
  total_paid                                AS total_pagado,
  last_payment_date                         AS ultimo_pago,
  num_payments                              AS num_pagos,
  saldo_pendiente,

  -- ── Métricas de mora ─────────────────────────────────────
  dias_atraso,
  bucket_mora,
  es_mora,

  -- ── Métricas de riesgo ───────────────────────────────────
  ratio_deuda_ingreso,

  -- ── Metadata ─────────────────────────────────────────────
  _loaded_at

FROM `ceiba-497203.dm_fintrust.dm_cartera_diaria`;
