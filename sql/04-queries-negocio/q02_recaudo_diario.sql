-- q02_recaudo_diario
-- Recaudo diario total y recaudo aplicado a cuotas vencidas
-- stg_payments + stg_installments

WITH pagos_con_cuota AS (
  SELECT
    p.payment_date,
    p.payment_amount,
    p.payment_channel,
    i.installment_status,
    i.due_date,
    -- Pago tardío: llegó después de la fecha de vencimiento
    CASE
      WHEN p.payment_date > i.due_date THEN p.payment_amount
      ELSE 0
    END                                       AS amount_to_overdue
  FROM `ceiba-497203.stg_fintrust.stg_payments` p
  LEFT JOIN `ceiba-497203.stg_fintrust.stg_installments` i
    USING (installment_id)
  WHERE p.payment_amount > 0
)
SELECT
  payment_date                              AS fecha_pago,
  COUNT(*)                                  AS total_pagos,
  SUM(payment_amount)                       AS total_recaudado,
  SUM(amount_to_overdue)                    AS recaudo_mora,
  SUM(payment_amount) - SUM(amount_to_overdue) AS recaudo_corriente,
  ROUND(
    SUM(amount_to_overdue) * 100.0
    / NULLIF(SUM(payment_amount), 0), 2
  )                                         AS pct_recaudo_mora
FROM pagos_con_cuota
GROUP BY 1
ORDER BY 1 DESC;
