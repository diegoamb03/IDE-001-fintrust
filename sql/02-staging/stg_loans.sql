-- stg_loans
-- Estrategia: MERGE — detecta cambios en status y campos financieros
-- Clave: loan_id
-- Campos monitoreados: loan_status, principal_amount, annual_rate, term_months

MERGE `ceiba-497203.stg_fintrust.stg_loans` AS target
USING (
  SELECT
    TRIM(loan_id)              AS loan_id,
    TRIM(customer_id)          AS customer_id,
    origination_date,
    principal_amount,
    annual_rate,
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
    AND term_months > 0
) AS source
ON target.loan_id = source.loan_id

-- Cualquier campo financiero o de status cambió → actualizar
WHEN MATCHED AND (
  target.loan_status      != source.loan_status      OR
  target.principal_amount != source.principal_amount OR
  target.annual_rate      != source.annual_rate      OR
  target.term_months      != source.term_months
) THEN
  UPDATE SET
    loan_status      = source.loan_status,
    principal_amount = source.principal_amount,
    annual_rate      = source.annual_rate,
    term_months      = source.term_months,
    _loaded_at       = source._loaded_at

-- Crédito nuevo → insertar
WHEN NOT MATCHED THEN
  INSERT (
    loan_id, customer_id, origination_date, principal_amount,
    annual_rate, term_months, loan_status, product_type,
    _loaded_at, _source
  )
  VALUES (
    source.loan_id, source.customer_id, source.origination_date, source.principal_amount,
    source.annual_rate, source.term_months, source.loan_status, source.product_type,
    source._loaded_at, source._source
  );
