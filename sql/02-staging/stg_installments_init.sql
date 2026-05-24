CREATE OR REPLACE TABLE `ceiba-497203.stg_fintrust.stg_installments` AS
SELECT
  i.installment_id,
  i.loan_id,
  CASE
    WHEN i.installment_number > l.term_months THEN NULL
    ELSE i.installment_number
  END                                       AS installment_number,
  i.due_date,
  i.principal_due,
  i.interest_due,
  UPPER(TRIM(i.installment_status))         AS installment_status,
  CASE
    WHEN i.installment_number > l.term_months THEN TRUE
    ELSE FALSE
  END                                       AS _has_anomaly,
  CURRENT_TIMESTAMP()                       AS _loaded_at,
  'raw_fintrust.installments'               AS _source
FROM `ceiba-497203.raw_fintrust.installments` i
JOIN `ceiba-497203.raw_fintrust.loans` l USING (loan_id)
WHERE i.installment_id IS NOT NULL
  AND i.loan_id IS NOT NULL
  AND i.principal_due >= 0
  AND i.interest_due >= 0
  AND i.installment_status IS NOT NULL;