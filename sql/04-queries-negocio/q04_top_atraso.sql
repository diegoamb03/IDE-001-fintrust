-- q04_top_atraso
Top 10 créditos con mayor atraso y saldo pendiente
-- Fuente: dm_cartera_diaria

WITH resumen_credito AS (
  SELECT
    loan_id,
    customer_id,
    full_name,
    city,
    segment,
    product_type,
    loan_status,
    origination_date,
    principal_amount,
    annual_rate,
    -- Cuota vencida más antigua
    MIN(CASE WHEN es_mora THEN due_date END)  AS primera_cuota_vencida,
    -- Días de atraso desde la primera cuota vencida
    DATE_DIFF(
      CURRENT_DATE(),
      MIN(CASE WHEN es_mora THEN due_date END),
      DAY
    )                                         AS dias_atraso,
    -- Cuotas en mora
    COUNTIF(es_mora)                          AS cuotas_en_mora,
    -- Saldo total pendiente
    SUM(CASE WHEN installment_status != 'PAID'
             THEN saldo_pendiente ELSE 0 END) AS saldo_pendiente_total,
    -- Solo saldo en mora
    SUM(CASE WHEN es_mora
             THEN saldo_pendiente ELSE 0 END) AS saldo_en_mora,
    -- Bucket más severo
    MAX(bucket_mora)                          AS bucket_mora_max,
    -- Ratio deuda/ingreso
    MAX(ratio_deuda_ingreso)                  AS ratio_deuda_ingreso
  FROM `ceiba-497203.dm_fintrust.dm_cartera_diaria`
  GROUP BY 1,2,3,4,5,6,7,8,9,10
)
SELECT
  ROW_NUMBER() OVER (ORDER BY dias_atraso DESC, saldo_en_mora DESC) AS ranking,
  loan_id,
  full_name,
  city,
  segment,
  product_type,
  loan_status,
  origination_date,
  principal_amount,
  dias_atraso,
  cuotas_en_mora,
  saldo_pendiente_total,
  saldo_en_mora,
  bucket_mora_max,
  ratio_deuda_ingreso
FROM resumen_credito
WHERE dias_atraso > 0
ORDER BY dias_atraso DESC, saldo_en_mora DESC
LIMIT 10;
