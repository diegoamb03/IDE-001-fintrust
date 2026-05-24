-- 02-staging/stg_customers.sql
-- Limpieza y estandarización de clientes
-- Reglas aplicadas:
-- Trim en campos de texto
-- Segmento en UPPER para normalizar
-- Excluye registros sin customer_id

CREATE OR REPLACE TABLE `ceiba-497203.stg_fintrust.stg_customers` AS
SELECT
  TRIM(customer_id)                         AS customer_id,
  TRIM(full_name)                           AS full_name,
  TRIM(city)                                AS city,
  UPPER(TRIM(segment))                      AS segment,
  monthly_income,
  created_at,
  -- Metadata de control
  CURRENT_TIMESTAMP()                       AS _loaded_at,
  'raw_fintrust.customers'                  AS _source
FROM `ceiba-497203.raw_fintrust.customers`
WHERE customer_id IS NOT NULL
  AND monthly_income > 0;
