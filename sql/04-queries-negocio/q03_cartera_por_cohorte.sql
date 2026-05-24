
-- q03_cartera_por_cohorte
-- Cartera al día vs cartera en mora por cohorte de originación
-- Fuente: dm_cartera_diaria

SELECT
  cohort_month                              AS cohorte_mes,
  product_type                              AS producto,
  COUNT(DISTINCT loan_id)                   AS total_creditos,
  -- Cartera vigente (DUE pero no vencidas aún)
  SUM(CASE WHEN installment_status = 'DUE' AND NOT es_mora
           THEN saldo_pendiente ELSE 0 END) AS cartera_al_dia,
  -- Cartera en mora
  SUM(CASE WHEN es_mora
           THEN saldo_pendiente ELSE 0 END) AS cartera_en_mora,
  -- Total cartera activa (excluye PAID)
  SUM(CASE WHEN installment_status != 'PAID'
           THEN saldo_pendiente ELSE 0 END) AS saldo_total_activo,
  -- % mora sobre cartera activa
  ROUND(
    SUM(CASE WHEN es_mora THEN saldo_pendiente ELSE 0 END) * 100.0
    / NULLIF(SUM(CASE WHEN installment_status != 'PAID'
                      THEN saldo_pendiente ELSE 0 END), 0), 2
  )                                         AS pct_mora,
  -- Distribución por bucket
  COUNTIF(bucket_mora = 'PAR30')            AS cuotas_par30,
  COUNTIF(bucket_mora = 'PAR60')            AS cuotas_par60,
  COUNTIF(bucket_mora = 'PAR90')            AS cuotas_par90,
  COUNTIF(bucket_mora = 'PAR90+')           AS cuotas_par90_plus
FROM `ceiba-497203.dm_fintrust.dm_cartera_diaria`
WHERE installment_status != 'PAID'
GROUP BY 1, 2
ORDER BY 1, 2;
