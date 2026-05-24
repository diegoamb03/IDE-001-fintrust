-- stg_installments.sql
-- Estrategia: MERGE — detecta cambios de status y montos de cuota
-- Nota: el saldo pendiente real se calcula en dm_cartera_diaria
-- combinando installments + payments. Aquí solo se guarda
-- el plan original y el status actualizado.

MERGE `ceiba-497203.stg_fintrust.stg_installments` AS target
USING (
  WITH cuotas_validas AS (
    SELECT
      i.installment_id,
      i.loan_id,
      -- Corrección anomalía: I135 tiene installment_number=99
      -- en crédito de 10 meses → se marca como anomalía
      CASE
        WHEN i.installment_number > l.term_months THEN NULL
        ELSE i.installment_number
      END                                         AS installment_number,
      i.due_date,
      i.principal_due,
      i.interest_due,
      UPPER(TRIM(i.installment_status))           AS installment_status,
      CASE
        WHEN i.installment_number > l.term_months THEN TRUE
        ELSE FALSE
      END                                         AS _has_anomaly,
      CURRENT_TIMESTAMP()                         AS _loaded_at,
      'raw_fintrust.installments'                 AS _source
    FROM `ceiba-497203.raw_fintrust.installments` i
    JOIN `ceiba-497203.raw_fintrust.loans` l USING (loan_id)
    WHERE i.installment_id IS NOT NULL
      AND i.loan_id IS NOT NULL
      AND i.principal_due >= 0
      AND i.interest_due >= 0
      AND i.installment_status IS NOT NULL
  )
  SELECT * FROM cuotas_validas
) AS source
ON target.installment_id = source.installment_id

-- Status cambió (DUE→PARTIAL, DUE→PAID, PARTIAL→PAID, DUE→LATE)
-- O montos ajustados en la fuente
WHEN MATCHED AND (
  target.installment_status != source.installment_status OR
  target.principal_due      != source.principal_due      OR
  target.interest_due       != source.interest_due       OR
  target.due_date           != source.due_date
) THEN
  UPDATE SET
    installment_status = source.installment_status,
    principal_due      = source.principal_due,
    interest_due       = source.interest_due,
    due_date           = source.due_date,
    _has_anomaly       = source._has_anomaly,
    _loaded_at         = source._loaded_at

-- Cuota nueva → insertar
WHEN NOT MATCHED THEN
  INSERT (
    installment_id, loan_id, installment_number, due_date,
    principal_due, interest_due, installment_status,
    _has_anomaly, _loaded_at, _source
  )
  VALUES (
    source.installment_id, source.loan_id, source.installment_number, source.due_date,
    source.principal_due, source.interest_due, source.installment_status,
    source._has_anomaly, source._loaded_at, source._source
  );
