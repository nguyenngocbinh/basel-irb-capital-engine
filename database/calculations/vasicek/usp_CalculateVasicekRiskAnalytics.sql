SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

IF SCHEMA_ID(N'basel_irb') IS NULL
    EXEC(N'CREATE SCHEMA basel_irb AUTHORIZATION dbo;');
GO

CREATE OR ALTER FUNCTION basel_irb.fn_NormalInverse
(
    @Probability float
)
RETURNS float
AS
BEGIN
    IF @Probability IS NULL OR @Probability <= 0.0 OR @Probability >= 1.0
        RETURN NULL;

    DECLARE
        @a1 float = -3.969683028665376e+01,
        @a2 float =  2.209460984245205e+02,
        @a3 float = -2.759285104469687e+02,
        @a4 float =  1.383577518672690e+02,
        @a5 float = -3.066479806614716e+01,
        @a6 float =  2.506628277459239e+00,
        @b1 float = -5.447609879822406e+01,
        @b2 float =  1.615858368580409e+02,
        @b3 float = -1.556989798598866e+02,
        @b4 float =  6.680131188771972e+01,
        @b5 float = -1.328068155288572e+01,
        @c1 float = -7.784894002430293e-03,
        @c2 float = -3.223964580411365e-01,
        @c3 float = -2.400758277161838e+00,
        @c4 float = -2.549732539343734e+00,
        @c5 float =  4.374664141464968e+00,
        @c6 float =  2.938163982698783e+00,
        @d1 float =  7.784695709041462e-03,
        @d2 float =  3.224671290700398e-01,
        @d3 float =  2.445134137142996e+00,
        @d4 float =  3.754408661907416e+00,
        @pLow float = 0.02425,
        @q float,
        @r float,
        @x float;

    IF @Probability < @pLow
    BEGIN
        SET @q = SQRT(-2.0 * LOG(@Probability));
        SET @x =
            (((((@c1 * @q + @c2) * @q + @c3) * @q + @c4) * @q + @c5) * @q + @c6) /
            (((( @d1 * @q + @d2) * @q + @d3) * @q + @d4) * @q + 1.0);
    END
    ELSE IF @Probability <= 1.0 - @pLow
    BEGIN
        SET @q = @Probability - 0.5;
        SET @r = @q * @q;
        SET @x =
            (((((@a1 * @r + @a2) * @r + @a3) * @r + @a4) * @r + @a5) * @r + @a6) * @q /
            (((((@b1 * @r + @b2) * @r + @b3) * @r + @b4) * @r + @b5) * @r + 1.0);
    END
    ELSE
    BEGIN
        SET @q = SQRT(-2.0 * LOG(1.0 - @Probability));
        SET @x = -((((( @c1 * @q + @c2) * @q + @c3) * @q + @c4) * @q + @c5) * @q + @c6) /
                 (((( @d1 * @q + @d2) * @q + @d3) * @q + @d4) * @q + 1.0);
    END;

    RETURN @x;
END;
GO

CREATE OR ALTER FUNCTION basel_irb.fn_NormalCdf
(
    @Value float
)
RETURNS float
AS
BEGIN
    IF @Value IS NULL
        RETURN NULL;

    DECLARE
        @x float = ABS(@Value),
        @t float,
        @density float,
        @tail float;

    SET @t = 1.0 / (1.0 + 0.2316419 * @x);
    SET @density = 0.398942280401433 * EXP(-0.5 * @x * @x);
    SET @tail = @density * @t *
        (0.319381530 + @t * (-0.356563782 + @t *
        (1.781477937 + @t * (-1.821255978 + @t * 1.330274429))));

    IF @Value >= 0.0
        RETURN 1.0 - @tail;

    RETURN @tail;
END;
GO

CREATE OR ALTER PROCEDURE basel_irb.usp_CalculateVasicekRiskAnalytics
    @ProcessDate date
AS
BEGIN
    SET NOCOUNT ON;

    -- 01. Validate procedure parameters.
    IF @ProcessDate IS NULL
        THROW 52001, 'PROCESS_DATE is required.', 1;

    -- 02. Validate PD source availability and account keys.
    IF NOT EXISTS
    (
        SELECT 1
        FROM basel.vw_PortfolioEL_IRB_PD
        WHERE REPORTING_DATE = @ProcessDate
    )
        THROW 52002, 'No PD source rows exist for the requested PROCESS_DATE.', 1;

    IF EXISTS
    (
        SELECT 1
        FROM basel.vw_PortfolioEL_IRB_PD
        WHERE REPORTING_DATE = @ProcessDate
        GROUP BY ACCOUNT_ID
        HAVING ACCOUNT_ID IS NULL OR COUNT_BIG(*) > 1
    )
        THROW 52003, 'PD source contains NULL or duplicate ACCOUNT_ID.', 1;

    -- 03. Validate PD values and supported pool mapping.
    IF EXISTS
    (
        SELECT 1
        FROM basel.vw_PortfolioEL_IRB_PD
        WHERE REPORTING_DATE = @ProcessDate
          AND
          (
              CUSTOMER_ID IS NULL
              OR POOL_NAME IS NULL
              OR PD_TTC IS NULL
              OR PD_TTC < 0.0
              OR PD_TTC > 1.0
          )
    )
        THROW 52004, 'PD source contains missing identifiers, pool, or PD values outside [0, 1].', 1;

    IF EXISTS
    (
        SELECT 1
        FROM basel.vw_PortfolioEL_IRB_PD
        WHERE REPORTING_DATE = @ProcessDate
          AND POOL_NAME NOT IN
          (
              'RETAIL_LN_MORTGAGE',
              'RETAIL_LN_AUTO',
              'RETAIL_LN_CONS_SEC',
              'RETAIL_LN_CONS_UNSEC',
              'RETAIL_LN_OTHERS',
              'RETAIL_CARD',
              'RETAIL_OVERDRAFT',
              'CORP_LARGE_LOAN',
              'CORP_MEDIUM_LOAN',
              'CORP_SMALL_LOAN'
          )
    )
        THROW 52005, 'Source contains a pool without an explicit initial Vasicek classification.', 1;

    -- 04. Validate LGD source keys and values.
    IF EXISTS
    (
        SELECT 1
        FROM basel.vw_PortfolioEL_IRB_LGD
        WHERE REPORTING_DATE = @ProcessDate
        GROUP BY ACCOUNT_ID
        HAVING ACCOUNT_ID IS NULL OR COUNT_BIG(*) > 1
    )
        THROW 52006, 'LGD source contains NULL or duplicate ACCOUNT_ID.', 1;

    IF EXISTS
    (
        SELECT 1
        FROM basel.vw_PortfolioEL_IRB_PD AS p
        INNER JOIN basel.vw_PortfolioEL_IRB_LGD AS l
            ON l.REPORTING_DATE = p.REPORTING_DATE
           AND l.ACCOUNT_ID = p.ACCOUNT_ID
        WHERE p.REPORTING_DATE = @ProcessDate
          AND
          (
              l.LGD_BE IS NULL
              OR l.LGD_DT IS NULL
              OR l.LGD_BE < 0.0 OR l.LGD_BE > 1.05
              OR l.LGD_DT < 0.0 OR l.LGD_DT > 1.05
          )
    )
        THROW 52007, 'Matched LGD rows contain missing or invalid LGD values.', 1;

    -- 05. Validate PD-LGD account-level reconciliation.
    IF EXISTS
    (
        SELECT 1
        FROM basel.vw_PortfolioEL_IRB_PD AS p
        LEFT JOIN basel.vw_PortfolioEL_IRB_LGD AS l
            ON l.REPORTING_DATE = p.REPORTING_DATE
           AND l.ACCOUNT_ID = p.ACCOUNT_ID
        WHERE p.REPORTING_DATE = @ProcessDate
          AND l.ACCOUNT_ID IS NULL
    )
        THROW 52008, 'One or more PD accounts have no matching LGD row.', 1;

    IF EXISTS
    (
        SELECT 1
        FROM basel.vw_PortfolioEL_IRB_LGD AS l
        LEFT JOIN basel.vw_PortfolioEL_IRB_PD AS p
            ON p.REPORTING_DATE = l.REPORTING_DATE
           AND p.ACCOUNT_ID = l.ACCOUNT_ID
        WHERE l.REPORTING_DATE = @ProcessDate
          AND p.ACCOUNT_ID IS NULL
    )
        THROW 52009, 'One or more LGD accounts have no matching PD row.', 1;

    ;WITH SourceData AS
    (
        SELECT
            p.REPORTING_DATE AS PROCESS_DATE,
            CONVERT(varchar(100), p.ACCOUNT_ID) AS ACCOUNT_ID,
            CONVERT(varchar(100), p.CUSTOMER_ID) AS CUSTOMER_ID,
            CONVERT(varchar(100), p.POOL_NAME) AS POOL_NAME,
            CONVERT(float, p.PD_TTC) AS PD_TTC,
            CONVERT(float, l.LGD_BE) AS LGD_BE,
            CONVERT(float, l.LGD_DT) AS LGD_DT
        FROM basel.vw_PortfolioEL_IRB_PD AS p
        INNER JOIN basel.vw_PortfolioEL_IRB_LGD AS l
            ON l.REPORTING_DATE = p.REPORTING_DATE
           AND l.ACCOUNT_ID = p.ACCOUNT_ID
        WHERE p.REPORTING_DATE = @ProcessDate
    ),
    PoolClassification AS
    (
        SELECT
            s.*,
            CASE
                WHEN s.POOL_NAME IN
                (
                    'CORP_LARGE_LOAN',
                    'CORP_MEDIUM_LOAN',
                    'CORP_SMALL_LOAN'
                )
                    THEN 'CORPORATE'
                WHEN s.POOL_NAME = 'RETAIL_LN_MORTGAGE'
                    THEN 'RESIDENTIAL_MORTGAGE'
                WHEN s.POOL_NAME IN ('RETAIL_CARD', 'RETAIL_OVERDRAFT')
                    THEN 'QUALIFYING_REVOLVING_RETAIL'
                ELSE 'OTHER_RETAIL'
            END AS EXPOSURE_CLASS,
            CASE
                WHEN s.POOL_NAME = 'RETAIL_LN_MORTGAGE' THEN 0.15
                WHEN s.POOL_NAME IN ('RETAIL_CARD', 'RETAIL_OVERDRAFT') THEN 0.04
                ELSE NULL
            END AS FIXED_ASSET_CORRELATION,
            CASE
                WHEN s.POOL_NAME IN
                (
                    'CORP_LARGE_LOAN',
                    'CORP_MEDIUM_LOAN',
                    'CORP_SMALL_LOAN'
                )
                    THEN CONVERT(float, NULL)
                WHEN s.POOL_NAME IN ('RETAIL_CARD', 'RETAIL_OVERDRAFT')
                    THEN 0.001
                ELSE 0.0005
            END AS PD_FLOOR
        FROM SourceData AS s
    ),
    AdjustedPD AS
    (
        SELECT
            p.*,
            CONVERT(float,
                CASE
                    WHEN p.PD_TTC = 1.0 THEN 1.0
                    WHEN p.PD_TTC < p.PD_FLOOR THEN p.PD_FLOOR
                    ELSE p.PD_TTC
                END
            ) AS PD_IRB
        FROM PoolClassification AS p
    ),
    NonDefaultCorrelation AS
    (
        SELECT
            p.*,
            CONVERT(float,
                CASE
                    WHEN p.FIXED_ASSET_CORRELATION IS NOT NULL
                        THEN p.FIXED_ASSET_CORRELATION
                    WHEN p.EXPOSURE_CLASS = 'CORPORATE'
                        THEN
                            0.12 * (1.0 - EXP(-50.0 * p.PD_IRB)) / (1.0 - EXP(-50.0))
                            + 0.24 * (1.0 - (1.0 - EXP(-50.0 * p.PD_IRB)) / (1.0 - EXP(-50.0)))
                    ELSE
                        0.03 * (1.0 - EXP(-35.0 * p.PD_IRB)) / (1.0 - EXP(-35.0))
                        + 0.16 * (1.0 - (1.0 - EXP(-35.0 * p.PD_IRB)) / (1.0 - EXP(-35.0)))
                END
            ) AS ASSET_CORRELATION
        FROM AdjustedPD AS p
        WHERE p.PD_TTC < 1.0
    ),
    NonDefaultRisk AS
    (
        SELECT
            c.*,
            basel_irb.fn_NormalCdf
            (
                (
                    basel_irb.fn_NormalInverse(c.PD_IRB)
                    + SQRT(c.ASSET_CORRELATION) * basel_irb.fn_NormalInverse(0.999)
                ) / SQRT(1.0 - c.ASSET_CORRELATION)
            ) AS CONDITIONAL_PD_99_9,
            basel_irb.fn_NormalCdf
            (
                (
                    basel_irb.fn_NormalInverse(c.PD_IRB)
                    + SQRT(c.ASSET_CORRELATION) * basel_irb.fn_NormalInverse(0.75)
                ) / SQRT(1.0 - c.ASSET_CORRELATION)
            ) AS CONDITIONAL_PD_75
        FROM NonDefaultCorrelation AS c
    ),
    ResultRows AS
    (
        SELECT
            PROCESS_DATE,
            ACCOUNT_ID,
            CUSTOMER_ID,
            POOL_NAME,
            EXPOSURE_CLASS,
            CONVERT(bit, 0) AS IS_DEFAULT,
            PD_TTC,
            PD_FLOOR,
            PD_IRB,
            LGD_BE,
            LGD_DT,
            ASSET_CORRELATION,
            CONDITIONAL_PD_75,
            CONDITIONAL_PD_99_9,
            PD_IRB * LGD_BE AS EL_RATE_BE,
            PD_IRB * LGD_DT AS EL_RATE_DT,
            LGD_BE * (CONDITIONAL_PD_75 - PD_IRB) AS UL_VASICEK_75_BE,
            LGD_DT * (CONDITIONAL_PD_75 - PD_IRB) AS UL_VASICEK_75_DT,
            LGD_BE * (CONDITIONAL_PD_99_9 - PD_IRB) AS UL_VASICEK_99_9_BE,
            LGD_DT * (CONDITIONAL_PD_99_9 - PD_IRB) AS UL_VASICEK_99_9_DT,
            LGD_BE * (CONDITIONAL_PD_99_9 - PD_IRB) AS IRB_CAPITAL_K_BE,
            LGD_DT * (CONDITIONAL_PD_99_9 - PD_IRB) AS IRB_CAPITAL_K_DT
        FROM NonDefaultRisk

        UNION ALL

        -- Defaulted exposures are reported separately and excluded from the non-default Vasicek capital formula.
        SELECT
            PROCESS_DATE,
            ACCOUNT_ID,
            CUSTOMER_ID,
            POOL_NAME,
            EXPOSURE_CLASS,
            CONVERT(bit, 1) AS IS_DEFAULT,
            PD_TTC,
            PD_FLOOR,
            CONVERT(float, 1.0) AS PD_IRB,
            LGD_BE,
            LGD_DT,
            CONVERT(float, NULL) AS ASSET_CORRELATION,
            CONVERT(float, 1.0) AS CONDITIONAL_PD_75,
            CONVERT(float, 1.0) AS CONDITIONAL_PD_99_9,
            LGD_BE AS EL_RATE_BE,
            LGD_DT AS EL_RATE_DT,
            CONVERT(float, NULL) AS UL_VASICEK_75_BE,
            CONVERT(float, NULL) AS UL_VASICEK_75_DT,
            CONVERT(float, NULL) AS UL_VASICEK_99_9_BE,
            CONVERT(float, NULL) AS UL_VASICEK_99_9_DT,
            CONVERT(float, NULL) AS IRB_CAPITAL_K_BE,
            CONVERT(float, NULL) AS IRB_CAPITAL_K_DT
        FROM AdjustedPD
        WHERE PD_TTC = 1.0
    )
    SELECT
        PROCESS_DATE,
        ACCOUNT_ID,
        CUSTOMER_ID,
        POOL_NAME,
        EXPOSURE_CLASS,
        IS_DEFAULT,
        PD_TTC,
        PD_FLOOR,
        PD_IRB,
        LGD_BE,
        LGD_DT,
        ASSET_CORRELATION,
        CONDITIONAL_PD_75,
        CONDITIONAL_PD_99_9,
        EL_RATE_BE,
        EL_RATE_DT,
        UL_VASICEK_75_BE,
        UL_VASICEK_75_DT,
        UL_VASICEK_99_9_BE,
        UL_VASICEK_99_9_DT,
        IRB_CAPITAL_K_BE,
        IRB_CAPITAL_K_DT
    FROM ResultRows
    ORDER BY IS_DEFAULT, POOL_NAME, ACCOUNT_ID;
END;
GO
