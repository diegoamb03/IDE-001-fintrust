CREATE OR REPLACE TABLE `ceiba-497203.stg_fintrust.stg_loans` AS
SELECT
  TRIM(loan_id)              AS loan_id,
  TRIM(customer_id)          AS customer_id,
  origination_date,
  ROUND(principal_amount, 0) AS principal_amount,
  ROUND(annual_rate, 4)      AS annual_rate,
  term_months,
  UPPER(TRIM(loan_status))   AS loan_status,
  UPPER(TRIM(product_type))  AS product_type,
  CURRENT_TIMESTAMP()        AS _loaded_at,
  'raw_fintrust.loans'       AS _source
FROM `ceiba-497203.raw_fintrust.loans`
WHERE loan_id IS NOT NULL
  AND customer_id IS NOT NULL
  AND principal_amount > 0
  AND annual_rate > 0
  AND annual_rate <= 1
  AND term_months > 0;