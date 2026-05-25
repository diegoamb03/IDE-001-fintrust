-- =============================================================
-- 03-analytics/dm_cartera_diaria.sql
-- Data mart analítico principal — consumo BI (Looker Studio)
-- Granularidad: una fila por cuota activa
-- Incluye todas las dimensiones y métricas para el tablero
-- =============================================================

CREATE OR REPLACE TABLE `ceiba-497203.dm_fintrust.dm_cartera_diaria` AS
WITH pagos_por_cuota AS (
  -- Total pagado por cuota desde staging
  SELECT
    installment_id,
    SUM(payment_amount)   AS total_paid,
    MAX(payment_date)     AS last_payment_date,
    COUNT(*)              AS num_payments
  FROM `ceiba-497203.stg_fintrust.stg_payments`
  GROUP BY 1
),

cartera_base AS (
  SELECT
    -- Dimensiones de cliente
    c.customer_id,
    c.full_name,
    c.city,
    c.segment,
    c.monthly_income,

    -- Dimensiones de crédito
    l.loan_id,
    l.origination_date,
    DATE_TRUNC(l.origination_date, MONTH)     AS cohort_month,
    l.principal_amount,
    l.annual_rate,
    l.term_months,
    l.loan_status,
    l.product_type,

    -- Dimensiones de cuota
    i.installment_id,
    i.installment_number,
    i.due_date,
    i.principal_due,
    i.interest_due,
    i.principal_due + i.interest_due          AS cuota_total,
    i.installment_status,

    -- Pagos aplicados
    COALESCE(p.total_paid, 0)                 AS total_paid,
    p.last_payment_date,
    p.num_payments,

    -- Saldo pendiente real
    GREATEST(
      (i.principal_due + i.interest_due) - COALESCE(p.total_paid, 0),
      0
    )                                         AS saldo_pendiente,

    -- Días de atraso a hoy
    CASE
      WHEN i.installment_status = 'PAID' THEN 0
      WHEN CURRENT_DATE() > i.due_date   THEN DATE_DIFF(CURRENT_DATE(), i.due_date, DAY)
      ELSE 0
    END                                       AS dias_atraso,

    -- Bucket de mora
    CASE
      WHEN i.installment_status = 'PAID'   THEN 'AL DIA'
      WHEN i.installment_status = 'DUE' 
        AND i.due_date >= CURRENT_DATE()   THEN 'VIGENTE'  -- aún no vence
      WHEN i.installment_status = 'DUE'
        AND i.due_date < CURRENT_DATE()
        AND DATE_DIFF(CURRENT_DATE(), i.due_date, DAY) <= 30  THEN 'PAR30'
      WHEN DATE_DIFF(CURRENT_DATE(), i.due_date, DAY) BETWEEN 31 AND 60  THEN 'PAR60'
      WHEN DATE_DIFF(CURRENT_DATE(), i.due_date, DAY) BETWEEN 61 AND 90  THEN 'PAR90'
      WHEN DATE_DIFF(CURRENT_DATE(), i.due_date, DAY) > 90               THEN 'PAR90+'
      ELSE 'SIN_CLASIFICAR'
    END AS bucket_mora,

    -- Flag mora
    CASE
  WHEN i.installment_status IN ('LATE', 'PARTIAL')  THEN TRUE
  WHEN i.installment_status = 'DUE' 
    AND i.due_date < CURRENT_DATE()                 THEN TRUE
  ELSE FALSE
  END AS es_mora                                       ,

    -- Ratio deuda/ingreso
    ROUND(l.principal_amount / NULLIF(c.monthly_income, 0), 2) AS ratio_deuda_ingreso,

    CURRENT_TIMESTAMP()                       AS _loaded_at

  FROM `ceiba-497203.stg_fintrust.stg_loans` l
  JOIN `ceiba-497203.stg_fintrust.stg_customers` c
    USING (customer_id)
  JOIN `ceiba-497203.stg_fintrust.stg_installments` i
    USING (loan_id)
  LEFT JOIN pagos_por_cuota p
    USING (installment_id)
  WHERE i._has_anomaly = FALSE   -- excluye cuotas con anomalías (ej. I135)
)

SELECT * FROM cartera_base;
