-- stg_payment
--  MERGE incremental usando loaded_at como cursor
-- Inserta pagos nuevos, actualiza si cambió el status


MERGE `ceiba-497203.stg_fintrust.stg_payments` AS target
USING (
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
    AND p.payment_status = 'CONFIRMED'
    -- Cursor incremental: solo registros nuevos desde última carga
    AND p.loaded_at > (
      SELECT COALESCE(MAX(loaded_at), TIMESTAMP('2000-01-01'))
      FROM `ceiba-497203.stg_fintrust.stg_payments`
    )
) AS source
ON target.payment_id = source.payment_id

-- Si ya existe y el status cambió → actualizar
WHEN MATCHED AND target.payment_status != source.payment_status THEN
  UPDATE SET
    payment_status         = source.payment_status,
    payment_amount         = source.payment_amount,
    payment_channel        = source.payment_channel,
    _channel_imputed       = source._channel_imputed,
    _installment_corrected = source._installment_corrected,
    _loaded_at_stg         = source._loaded_at_stg

-- Pago nuevo - insertar
WHEN NOT MATCHED THEN
  INSERT (
    payment_id, loan_id, installment_id, payment_date,
    payment_amount, payment_channel, payment_status, loaded_at,
    _channel_imputed, _installment_corrected, _loaded_at_stg, _source
  )
  VALUES (
    source.payment_id, source.loan_id, source.installment_id, source.payment_date,
    source.payment_amount, source.payment_channel, source.payment_status, source.loaded_at,
    source._channel_imputed, source._installment_corrected, source._loaded_at_stg, source._source
  );
