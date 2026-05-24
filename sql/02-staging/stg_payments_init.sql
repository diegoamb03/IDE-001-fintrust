CREATE OR REPLACE TABLE `ceiba-497203.stg_fintrust.stg_payments` AS
SELECT
  p.payment_id,
  p.loan_id,
  CASE
    WHEN p.payment_id = 'P101' THEN 'I031'
    ELSE p.installment_id
  END                                                   AS installment_id,
  p.payment_date,
  p.payment_amount,
  COALESCE(UPPER(TRIM(p.payment_channel)), 'UNKNOWN')   AS payment_channel,
  UPPER(TRIM(p.payment_status))                         AS payment_status,
  p.loaded_at,
  CASE WHEN p.payment_channel IS NULL THEN TRUE ELSE FALSE END AS _channel_imputed,
  CASE WHEN p.payment_id = 'P101'     THEN TRUE ELSE FALSE END AS _installment_corrected,
  CURRENT_TIMESTAMP()                                          AS _loaded_at_stg,
  'raw_fintrust.payments'                                      AS _source
FROM `ceiba-497203.raw_fintrust.payments` p
WHERE p.payment_amount > 0
  AND p.payment_status = 'CONFIRMED';