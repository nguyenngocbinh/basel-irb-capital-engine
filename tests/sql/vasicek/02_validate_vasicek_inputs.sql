SET NOCOUNT ON;

DECLARE @PROCESS_DATE date = '2026-10-31';

-- 01. Validate process date.
IF @PROCESS_DATE IS NULL
    THROW 51920, 'PROCESS_DATE is required.', 1;

-- 02. Validate PD source availability.
IF NOT EXISTS
(
    SELECT 1
    FROM basel.vw_PortfolioEL_IRB_PD
    WHERE REPORTING_DATE = @PROCESS_DATE
)
    THROW 51921, 'No PD source rows exist for the requested PROCESS_DATE.', 1;

-- 03. Validate PD account keys.
IF EXISTS
(
    SELECT 1
    FROM basel.vw_PortfolioEL_IRB_PD
    WHERE REPORTING_DATE = @PROCESS_DATE
    GROUP BY ACCOUNT_ID
    HAVING ACCOUNT_ID IS NULL OR COUNT_BIG(*) > 1
)
    THROW 51922, 'PD source contains NULL or duplicate ACCOUNT_ID.', 1;

-- 04. Validate PD values and pool classification.
IF EXISTS
(
    SELECT 1
    FROM basel.vw_PortfolioEL_IRB_PD
    WHERE REPORTING_DATE = @PROCESS_DATE
      AND
      (
          CUSTOMER_ID IS NULL
          OR POOL_NAME IS NULL
          OR PD_TTC IS NULL
          OR PD_TTC <= 0
          OR PD_TTC > 1
      )
)
    THROW 51923, 'PD source contains missing pool or invalid PD values.', 1;

-- 05. Validate LGD account keys.
IF EXISTS
(
    SELECT 1
    FROM basel.vw_PortfolioEL_IRB_LGD
    WHERE REPORTING_DATE = @PROCESS_DATE
    GROUP BY ACCOUNT_ID
    HAVING ACCOUNT_ID IS NULL OR COUNT_BIG(*) > 1
)
    THROW 51924, 'LGD source contains NULL or duplicate ACCOUNT_ID.', 1;

-- 06. Validate PD-to-LGD account matching.
IF EXISTS
(
    SELECT 1
    FROM basel.vw_PortfolioEL_IRB_PD AS p
    LEFT JOIN basel.vw_PortfolioEL_IRB_LGD AS l
        ON l.REPORTING_DATE = p.REPORTING_DATE
       AND l.ACCOUNT_ID = p.ACCOUNT_ID
    WHERE p.REPORTING_DATE = @PROCESS_DATE
      AND l.ACCOUNT_ID IS NULL
)
    THROW 51925, 'One or more PD accounts have no matching LGD row.', 1;

-- 07. Validate LGD values.
IF EXISTS
(
    SELECT 1
    FROM basel.vw_PortfolioEL_IRB_PD AS p
    INNER JOIN basel.vw_PortfolioEL_IRB_LGD AS l
        ON l.REPORTING_DATE = p.REPORTING_DATE
       AND l.ACCOUNT_ID = p.ACCOUNT_ID
    WHERE p.REPORTING_DATE = @PROCESS_DATE
      AND
      (
          l.LGD_BE IS NULL
          OR l.LGD_DT IS NULL
          OR l.LGD_BE < 0 OR l.LGD_BE > 1
          OR l.LGD_DT < 0 OR l.LGD_DT > 1
      )
)
    THROW 51926, 'Matched LGD rows contain missing or invalid LGD values.', 1;

-- 08. Validate supported pool list.
IF EXISTS
(
    SELECT 1
    FROM basel.vw_PortfolioEL_IRB_PD
    WHERE REPORTING_DATE = @PROCESS_DATE
      AND POOL_NAME NOT IN
      (
          'RETAIL_LN_MORTGAGE',
          'RETAIL_LN_AUTO',
          'RETAIL_LN_CONS_SEC',
          'RETAIL_LN_CONS_UNSEC',
          'RETAIL_LN_OTHERS',
          'RETAIL_CARD',
          'RETAIL_OVERDRAFT'
      )
)
    THROW 51927, 'Source contains a pool without an explicit initial Vasicek classification.', 1;

-- 09. Return portfolio-level input validation summary.
SELECT
    @PROCESS_DATE AS PROCESS_DATE,
    COUNT_BIG(*) AS PD_ACCOUNT_COUNT,
    COUNT_BIG(DISTINCT p.POOL_NAME) AS POOL_COUNT,
    SUM(CASE WHEN p.PD_TTC = 1 THEN 1 ELSE 0 END) AS DEFAULT_PD_ACCOUNT_COUNT,
    MIN(p.PD_TTC) AS MIN_PD_TTC,
    MAX(p.PD_TTC) AS MAX_PD_TTC,
    MIN(l.LGD_BE) AS MIN_LGD_BE,
    MAX(l.LGD_BE) AS MAX_LGD_BE,
    MIN(l.LGD_DT) AS MIN_LGD_DT,
    MAX(l.LGD_DT) AS MAX_LGD_DT
FROM basel.vw_PortfolioEL_IRB_PD AS p
INNER JOIN basel.vw_PortfolioEL_IRB_LGD AS l
    ON l.REPORTING_DATE = p.REPORTING_DATE
   AND l.ACCOUNT_ID = p.ACCOUNT_ID
WHERE p.REPORTING_DATE = @PROCESS_DATE;

-- 10. Return pool-level input validation summary.
SELECT
    p.POOL_NAME,
    COUNT_BIG(*) AS ACCOUNT_COUNT,
    CONVERT(decimal(19,12), AVG(p.PD_TTC)) AS AVG_PD_TTC,
    CONVERT(decimal(19,12), AVG(l.LGD_BE)) AS AVG_LGD_BE,
    CONVERT(decimal(19,12), AVG(l.LGD_DT)) AS AVG_LGD_DT
FROM basel.vw_PortfolioEL_IRB_PD AS p
INNER JOIN basel.vw_PortfolioEL_IRB_LGD AS l
    ON l.REPORTING_DATE = p.REPORTING_DATE
   AND l.ACCOUNT_ID = p.ACCOUNT_ID
WHERE p.REPORTING_DATE = @PROCESS_DATE
GROUP BY p.POOL_NAME
ORDER BY p.POOL_NAME;
GO
