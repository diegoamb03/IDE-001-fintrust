-- q01_desembolso_diario
--  Desembolso total por día, ciudad y segmento
-- dm_cartera_diaria 

SELECT
  origination_date                          AS fecha_desembolso,
  city                                      AS ciudad,
  segment                                   AS segmento,
  product_type                              AS producto,
  COUNT(DISTINCT loan_id)                   AS total_creditos,
  SUM(principal_amount)                     AS total_desembolsado,
  AVG(principal_amount)                     AS ticket_promedio,
  MIN(principal_amount)                     AS ticket_minimo,
  MAX(principal_amount)                     AS ticket_maximo
FROM `ceiba-497203.dm_fintrust.dm_cartera_diaria`
GROUP BY 1, 2, 3, 4
ORDER BY 1 DESC, 6 DESC;
