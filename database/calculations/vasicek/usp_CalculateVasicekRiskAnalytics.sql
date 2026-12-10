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
    @RUN_ID bigint
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE
        @PROCESS_DATE date,
        @METHODOLOGY_VERSION varchar(30),
        @PARAMETER_VERSION varchar(30),
        @EXPOSURE_COUNT bigint,
        @PD_COUNT bigint,
        @LGD_COUNT bigint,
        @EAD_COUNT bigint,
        @RESULT_COUNT bigint,
        @PD_FLOOR_COUNT int,
        @MANIFEST_PD_FLOOR_COUNT int;

    IF @RUN_ID IS NULL
        THROW 52601, 'RUN_ID is required.', 1;

    SELECT
        @PROCESS_DATE = PROCESS_DATE,
        @METHODOLOGY_VERSION = METHODOLOGY_VERSION,
        @PARAMETER_VERSION = PARAMETER_VERSION
    FROM irb_control.EngineRun
    WHERE RUN_ID = @RUN_ID;

    IF @PROCESS_DATE IS NULL
        THROW 52602, 'RUN_ID does not exist.', 1;

    IF NULLIF(LTRIM(RTRIM(@METHODOLOGY_VERSION)), '') IS NULL
       OR NULLIF(LTRIM(RTRIM(@PARAMETER_VERSION)), '') IS NULL
        THROW 52603, 'EngineRun must contain METHODOLOGY_VERSION and PARAMETER_VERSION.', 1;

    IF OBJECT_ID(N'irb_stage.CustomerDefault', N'U') IS NULL
        THROW 52604, 'CustomerDefault staging table is missing.', 1;

    IF OBJECT_ID(N'irb_stage.PDInput', N'U') IS NULL
       OR OBJECT_ID(N'irb_stage.LGDInput', N'U') IS NULL
       OR OBJECT_ID(N'irb_stage.Exposure', N'U') IS NULL
       OR OBJECT_ID(N'irb_calc.EADResult', N'U') IS NULL
       OR OBJECT_ID(N'irb_calc.VasicekRiskAnalytics', N'U') IS NULL
        THROW 52605, 'One or more required staging or calculation tables are missing.', 1;

    IF NOT EXISTS
    (
        SELECT 1
        FROM irb_control.RunParameterManifest
        WHERE RUN_ID = @RUN_ID
          AND PARAMETER_TYPE = 'PD_FLOOR'
          AND PARAMETER_VERSION = @PARAMETER_VERSION
          AND APPROVAL_STATUS = 'APPROVED'
          AND EFFECTIVE_DATE <= @PROCESS_DATE
          AND PARAMETER_COUNT > 0
    )
        THROW 52606, 'An approved PD_FLOOR parameter manifest is required for this run.', 1;

    IF NOT EXISTS
    (
        SELECT 1
        FROM irb_control.RunInputManifest
        WHERE RUN_ID = @RUN_ID
          AND INPUT_NAME = 'CUSTOMER_DEFAULT'
    )
       OR NOT EXISTS
    (
        SELECT 1
        FROM irb_control.RunInputManifest
        WHERE RUN_ID = @RUN_ID
          AND INPUT_NAME = 'PD_INPUT'
    )
       OR NOT EXISTS
    (
        SELECT 1
        FROM irb_control.RunInputManifest
        WHERE RUN_ID = @RUN_ID
          AND INPUT_NAME = 'LGD_INPUT'
    )
        THROW 52616, 'Run input manifests for CUSTOMER_DEFAULT, PD_INPUT and LGD_INPUT are required.', 1;

    SELECT @MANIFEST_PD_FLOOR_COUNT = PARAMETER_COUNT
    FROM irb_control.RunParameterManifest
    WHERE RUN_ID = @RUN_ID
      AND PARAMETER_TYPE = 'PD_FLOOR'
      AND PARAMETER_VERSION = @PARAMETER_VERSION
      AND APPROVAL_STATUS = 'APPROVED'
      AND EFFECTIVE_DATE <= @PROCESS_DATE;

    SELECT @PD_FLOOR_COUNT = COUNT(*)
    FROM irb_param.PDFloor
    WHERE PARAMETER_VERSION = @PARAMETER_VERSION
      AND EFFECTIVE_FROM <= @PROCESS_DATE
      AND (EFFECTIVE_TO IS NULL OR EFFECTIVE_TO >= @PROCESS_DATE)
      AND APPROVAL_STATUS = 'APPROVED';

    IF @MANIFEST_PD_FLOOR_COUNT IS NULL
       OR @MANIFEST_PD_FLOOR_COUNT <= 0
       OR @PD_FLOOR_COUNT <> @MANIFEST_PD_FLOOR_COUNT
        THROW 52617, 'Approved PD_FLOOR rows do not reconcile to the run parameter manifest.', 1;

    SELECT @EXPOSURE_COUNT = COUNT_BIG(*)
    FROM irb_stage.Exposure
    WHERE RUN_ID = @RUN_ID;

    SELECT @PD_COUNT = COUNT_BIG(*)
    FROM irb_stage.PDInput
    WHERE RUN_ID = @RUN_ID;

    SELECT @LGD_COUNT = COUNT_BIG(*)
    FROM irb_stage.LGDInput
    WHERE RUN_ID = @RUN_ID;

    SELECT @EAD_COUNT = COUNT_BIG(*)
    FROM irb_calc.EADResult
    WHERE RUN_ID = @RUN_ID;

    IF @EXPOSURE_COUNT = 0
        THROW 52607, 'No staged exposures exist for the supplied RUN_ID.', 1;

    IF @PD_COUNT <> @EXPOSURE_COUNT
       OR @LGD_COUNT <> @EXPOSURE_COUNT
       OR @EAD_COUNT <> @EXPOSURE_COUNT
        THROW 52608, 'Exposure, PDInput, LGDInput and EADResult row counts must reconcile one-to-one.', 1;

    IF EXISTS
    (
        SELECT 1
        FROM irb_stage.Exposure AS e
        LEFT JOIN irb_calc.EADResult AS a
            ON a.RUN_ID = e.RUN_ID
           AND a.EXPOSURE_ID = e.EXPOSURE_ID
        WHERE e.RUN_ID = @RUN_ID
          AND
          (
              a.EXPOSURE_ID IS NULL
              OR a.PROCESS_DATE <> @PROCESS_DATE
              OR a.ACCOUNT_ID <> e.ACCOUNT_ID
              OR ISNULL(a.CUSTOMER_ID, '') <> ISNULL(e.CUSTOMER_ID, '')
              OR a.EXPOSURE_CLASS <> e.EXPOSURE_CLASS
              OR a.DEFAULT_FLAG IS NULL
              OR a.DEFAULT_FLAG <> e.DEFAULT_FLAG
              OR a.CURRENCY_CODE <> e.CURRENCY_CODE
              OR a.TOTAL_EAD IS NULL
              OR a.TOTAL_EAD < 0
              OR a.METHODOLOGY_VERSION <> @METHODOLOGY_VERSION
              OR a.PARAMETER_VERSION <> @PARAMETER_VERSION
          )
    )
        THROW 52620, 'EADResult is missing or inconsistent with the staged exposure snapshot.', 1;

    IF EXISTS
    (
        SELECT 1
        FROM irb_control.RunInputManifest
        WHERE RUN_ID = @RUN_ID
          AND
          (
              (INPUT_NAME = 'PD_INPUT'
               AND (ROW_COUNT <> @PD_COUNT OR ISNULL(DISTINCT_EXPOSURE_COUNT, -1) <> @EXPOSURE_COUNT))
              OR
              (INPUT_NAME = 'LGD_INPUT'
               AND (ROW_COUNT <> @LGD_COUNT OR ISNULL(DISTINCT_EXPOSURE_COUNT, -1) <> @EXPOSURE_COUNT))
              OR
              (INPUT_NAME = 'CUSTOMER_DEFAULT'
               AND ISNULL(DISTINCT_EXPOSURE_COUNT, -1) <> @EXPOSURE_COUNT)
          )
    )
        THROW 52618, 'Run input manifest counts do not reconcile to the staged snapshot.', 1;

    IF EXISTS
    (
        SELECT 1
        FROM irb_stage.Exposure AS e
        LEFT JOIN irb_stage.PDInput AS p
            ON p.RUN_ID = e.RUN_ID
           AND p.EXPOSURE_ID = e.EXPOSURE_ID
        LEFT JOIN irb_stage.LGDInput AS l
            ON l.RUN_ID = e.RUN_ID
           AND l.EXPOSURE_ID = e.EXPOSURE_ID
        WHERE e.RUN_ID = @RUN_ID
          AND
          (
              e.PROCESS_DATE <> @PROCESS_DATE
              OR e.DEFAULT_FLAG IS NULL
              OR p.EXPOSURE_ID IS NULL
              OR l.EXPOSURE_ID IS NULL
              OR p.PROCESS_DATE <> @PROCESS_DATE
              OR l.PROCESS_DATE <> @PROCESS_DATE
              OR p.ACCOUNT_ID <> LTRIM(RTRIM(e.ACCOUNT_ID))
              OR l.ACCOUNT_ID <> LTRIM(RTRIM(e.ACCOUNT_ID))
              OR p.PD_TTC IS NULL
              OR p.PD_TTC < 0 OR p.PD_TTC > 1
              OR l.LGD_BE IS NULL OR l.LGD_BE < 0 OR l.LGD_BE > 1.05
              OR l.LGD_DT IS NULL OR l.LGD_DT < 0 OR l.LGD_DT > 1.05
              OR p.POOL_NAME IS NULL
              OR NULLIF(LTRIM(RTRIM(p.POOL_NAME)), '') IS NULL
              OR p.POOL_NAME NOT IN ('RETAIL_LN_MORTGAGE', 'RETAIL_LN_AUTO', 'RETAIL_LN_CONS_SEC', 'RETAIL_LN_CONS_UNSEC', 'RETAIL_LN_OTHERS', 'RETAIL_CARD', 'RETAIL_OVERDRAFT', 'CORP_LARGE_LOAN', 'CORP_MEDIUM_LOAN', 'CORP_SMALL_LOAN')
              OR (p.CUSTOMER_ID IS NOT NULL AND LTRIM(RTRIM(p.CUSTOMER_ID)) <> LTRIM(RTRIM(e.CUSTOMER_ID)))
              OR (l.CUSTOMER_ID IS NOT NULL AND LTRIM(RTRIM(l.CUSTOMER_ID)) <> LTRIM(RTRIM(e.CUSTOMER_ID)))
              OR e.EXPOSURE_CLASS = 'UNCLASSIFIED'
              OR e.EXPOSURE_CLASS NOT IN ('CORPORATE', 'HOME_MORTGAGE', 'QRRE', 'OTHER_RETAIL')
          )
    )
        THROW 52609, 'Staged exposure, PD or LGD inputs are incomplete, inconsistent or outside the supported contract.', 1;

    IF EXISTS
    (
        SELECT 1
        FROM irb_stage.Exposure AS e
        INNER JOIN irb_stage.PDInput AS p
            ON p.RUN_ID = e.RUN_ID
           AND p.EXPOSURE_ID = e.EXPOSURE_ID
        WHERE e.RUN_ID = @RUN_ID
          AND e.DEFAULT_FLAG = 0
          AND p.PD_TTC = 1
    )
        THROW 52610, 'PD_TTC equals 1 while DEFAULT_FLAG is 0; resolve the default classification conflict.', 1;

    IF EXISTS
    (
        SELECT 1
        FROM irb_stage.Exposure AS e
        LEFT JOIN irb_stage.CustomerDefault AS d
            ON d.RUN_ID = e.RUN_ID
           AND d.CUSTOMER_ID = LTRIM(RTRIM(e.CUSTOMER_ID))
        WHERE e.RUN_ID = @RUN_ID
          AND
          (
              e.CUSTOMER_ID IS NULL
              OR d.CUSTOMER_ID IS NULL
              OR d.PROCESS_DATE <> @PROCESS_DATE
              OR e.DEFAULT_FLAG <> d.DEFAULT_FLAG_CURR
          )
    )
        THROW 52611, 'Exposure default flags do not reconcile to the customer default snapshot.', 1;

    IF EXISTS
    (
        SELECT 1
        FROM irb_stage.Exposure AS e
        INNER JOIN irb_stage.PDInput AS p
            ON p.RUN_ID = e.RUN_ID
           AND p.EXPOSURE_ID = e.EXPOSURE_ID
        WHERE e.RUN_ID = @RUN_ID
          AND e.POOL_NAME IS NOT NULL
          AND e.POOL_NAME <> p.POOL_NAME
    )
        THROW 52612, 'PDInput POOL_NAME does not match the staged Exposure POOL_NAME.', 1;

    IF EXISTS
    (
        SELECT 1
        FROM irb_stage.Exposure AS e
        INNER JOIN irb_stage.PDInput AS p
            ON p.RUN_ID = e.RUN_ID
           AND p.EXPOSURE_ID = e.EXPOSURE_ID
        WHERE e.RUN_ID = @RUN_ID
          AND
          (
              (p.POOL_NAME IN ('CORP_LARGE_LOAN', 'CORP_MEDIUM_LOAN', 'CORP_SMALL_LOAN')
               AND e.EXPOSURE_CLASS <> 'CORPORATE')
              OR
              (p.POOL_NAME = 'RETAIL_LN_MORTGAGE'
               AND e.EXPOSURE_CLASS NOT IN ('HOME_MORTGAGE', 'OTHER_RETAIL'))
              OR
              (p.POOL_NAME IN ('RETAIL_LN_AUTO', 'RETAIL_LN_CONS_SEC', 'RETAIL_LN_CONS_UNSEC', 'RETAIL_LN_OTHERS')
               AND e.EXPOSURE_CLASS <> 'OTHER_RETAIL')
              OR
              (p.POOL_NAME IN ('RETAIL_CARD', 'RETAIL_OVERDRAFT')
               AND e.EXPOSURE_CLASS NOT IN ('QRRE', 'OTHER_RETAIL'))
          )
    )
        THROW 52619, 'Exposure class is inconsistent with the supported pool classification.', 1;


    IF EXISTS
    (
        SELECT e.EXPOSURE_ID
        FROM irb_stage.Exposure AS e
        INNER JOIN irb_stage.PDInput AS p
            ON p.RUN_ID = e.RUN_ID
           AND p.EXPOSURE_ID = e.EXPOSURE_ID
        LEFT JOIN irb_param.PDFloor AS f
            ON f.PARAMETER_VERSION = @PARAMETER_VERSION
           AND f.EXPOSURE_CLASS = e.EXPOSURE_CLASS
           AND f.EXPOSURE_SUBCLASS = p.POOL_NAME
           AND f.EFFECTIVE_FROM <= @PROCESS_DATE
           AND (f.EFFECTIVE_TO IS NULL OR f.EFFECTIVE_TO >= @PROCESS_DATE)
           AND f.APPROVAL_STATUS = 'APPROVED'
        WHERE e.RUN_ID = @RUN_ID
          AND e.DEFAULT_FLAG = 0
        GROUP BY e.EXPOSURE_ID
        HAVING COUNT(f.PD_FLOOR) <> 1
    )
        THROW 52613, 'Each performing exposure must match exactly one effective approved PD floor.', 1;

    IF EXISTS
    (
        SELECT 1
        FROM irb_stage.Exposure AS e
        INNER JOIN irb_stage.PDInput AS p
            ON p.RUN_ID = e.RUN_ID
           AND p.EXPOSURE_ID = e.EXPOSURE_ID
        INNER JOIN irb_param.PDFloor AS f
            ON f.PARAMETER_VERSION = @PARAMETER_VERSION
           AND f.EXPOSURE_CLASS = e.EXPOSURE_CLASS
           AND f.EXPOSURE_SUBCLASS = p.POOL_NAME
           AND f.EFFECTIVE_FROM <= @PROCESS_DATE
           AND (f.EFFECTIVE_TO IS NULL OR f.EFFECTIVE_TO >= @PROCESS_DATE)
           AND f.APPROVAL_STATUS = 'APPROVED'
        WHERE e.RUN_ID = @RUN_ID
          AND e.DEFAULT_FLAG = 0
          AND (f.PD_FLOOR <= 0 OR f.PD_FLOOR >= 1)
    )
        THROW 52614, 'PD floor for performing exposures must be greater than 0 and less than 1.', 1;

    CREATE TABLE #VasicekResult
    (
        RUN_ID bigint NOT NULL,
        PROCESS_DATE date NOT NULL,
        EXPOSURE_ID varchar(100) NOT NULL,
        ACCOUNT_ID varchar(100) NOT NULL,
        CUSTOMER_ID varchar(100) NULL,
        POOL_NAME varchar(100) NOT NULL,
        EXPOSURE_CLASS varchar(30) NOT NULL,
        DEFAULT_FLAG bit NOT NULL,
        CURRENCY_CODE char(3) NOT NULL,
        EAD_TOTAL decimal(28,4) NOT NULL,
        PD_SOURCE decimal(19,12) NOT NULL,
        PD_FLOOR decimal(19,12) NULL,
        PD_IRB decimal(19,12) NOT NULL,
        LGD_BE_SOURCE decimal(19,12) NOT NULL,
        LGD_DT_SOURCE decimal(19,12) NOT NULL,
        ASSET_CORRELATION decimal(19,12) NULL,
        CONDITIONAL_PD_99_9 decimal(19,12) NULL,
        EL_RATE_BE decimal(19,12) NOT NULL,
        EL_RATE_DT decimal(19,12) NOT NULL,
        VAR_RATE_99_9_BE decimal(19,12) NULL,
        VAR_RATE_99_9_DT decimal(19,12) NULL,
        UL_RATE_99_9_BE decimal(19,12) NULL,
        UL_RATE_99_9_DT decimal(19,12) NULL,
        EL_AMOUNT_BE decimal(28,4) NOT NULL,
        EL_AMOUNT_DT decimal(28,4) NOT NULL,
        VAR_AMOUNT_99_9_BE decimal(28,4) NOT NULL,
        VAR_AMOUNT_99_9_DT decimal(28,4) NOT NULL,
        UL_AMOUNT_99_9_BE decimal(28,4) NULL,
        UL_AMOUNT_99_9_DT decimal(28,4) NULL
    );

    ;WITH InputRows AS
    (
        SELECT
            e.RUN_ID,
            e.PROCESS_DATE,
            e.EXPOSURE_ID,
            e.ACCOUNT_ID,
            e.CUSTOMER_ID,
            p.POOL_NAME,
            e.EXPOSURE_CLASS,
            e.DEFAULT_FLAG,
            a.CURRENCY_CODE,
            a.TOTAL_EAD AS EAD_TOTAL,
            p.PD_TTC AS PD_SOURCE,
            CASE WHEN e.DEFAULT_FLAG = 1 THEN NULL ELSE f.PD_FLOOR END AS PD_FLOOR,
            l.LGD_BE AS LGD_BE_SOURCE,
            l.LGD_DT AS LGD_DT_SOURCE,
            CASE
                WHEN e.DEFAULT_FLAG = 1 THEN CONVERT(decimal(19,12), 1)
                WHEN p.PD_TTC < f.PD_FLOOR THEN f.PD_FLOOR
                ELSE p.PD_TTC
            END AS PD_IRB
        FROM irb_stage.Exposure AS e
        INNER JOIN irb_stage.PDInput AS p
            ON p.RUN_ID = e.RUN_ID
           AND p.EXPOSURE_ID = e.EXPOSURE_ID
        INNER JOIN irb_stage.LGDInput AS l
            ON l.RUN_ID = e.RUN_ID
           AND l.EXPOSURE_ID = e.EXPOSURE_ID
        INNER JOIN irb_calc.EADResult AS a
            ON a.RUN_ID = e.RUN_ID
           AND a.EXPOSURE_ID = e.EXPOSURE_ID
        LEFT JOIN irb_param.PDFloor AS f
            ON e.DEFAULT_FLAG = 0
           AND f.PARAMETER_VERSION = @PARAMETER_VERSION
           AND f.EXPOSURE_CLASS = e.EXPOSURE_CLASS
           AND f.EXPOSURE_SUBCLASS = p.POOL_NAME
           AND f.EFFECTIVE_FROM <= @PROCESS_DATE
           AND (f.EFFECTIVE_TO IS NULL OR f.EFFECTIVE_TO >= @PROCESS_DATE)
           AND f.APPROVAL_STATUS = 'APPROVED'
        WHERE e.RUN_ID = @RUN_ID
    ),
    CorrelationRows AS
    (
        SELECT
            i.*,
            CONVERT(float,
                CASE
                    WHEN i.DEFAULT_FLAG = 1 THEN NULL
                    WHEN i.EXPOSURE_CLASS = 'HOME_MORTGAGE' THEN 0.15
                    WHEN i.EXPOSURE_CLASS = 'QRRE' THEN 0.04
                    WHEN i.EXPOSURE_CLASS = 'CORPORATE' THEN
                        0.12 * (1.0 - EXP(-50.0 * CONVERT(float, i.PD_IRB))) / (1.0 - EXP(-50.0))
                        + 0.24 * (1.0 - (1.0 - EXP(-50.0 * CONVERT(float, i.PD_IRB))) / (1.0 - EXP(-50.0)))
                    WHEN i.EXPOSURE_CLASS = 'OTHER_RETAIL' THEN
                        0.03 * (1.0 - EXP(-35.0 * CONVERT(float, i.PD_IRB))) / (1.0 - EXP(-35.0))
                        + 0.16 * (1.0 - (1.0 - EXP(-35.0 * CONVERT(float, i.PD_IRB))) / (1.0 - EXP(-35.0)))
                END
            ) AS ASSET_CORRELATION
        FROM InputRows AS i
    ),
    RiskRows AS
    (
        SELECT
            c.*,
            CONVERT(float,
                CASE
                    WHEN c.DEFAULT_FLAG = 1 THEN 1.0
                    ELSE basel_irb.fn_NormalCdf
                    (
                        (
                            basel_irb.fn_NormalInverse(CONVERT(float, c.PD_IRB))
                            + SQRT(c.ASSET_CORRELATION) * basel_irb.fn_NormalInverse(0.999)
                        ) / SQRT(1.0 - c.ASSET_CORRELATION)
                    )
                END
            ) AS CONDITIONAL_PD_99_9
        FROM CorrelationRows AS c
    )
    INSERT INTO #VasicekResult
    (
        RUN_ID, PROCESS_DATE, EXPOSURE_ID, ACCOUNT_ID, CUSTOMER_ID, POOL_NAME,
        EXPOSURE_CLASS, DEFAULT_FLAG, CURRENCY_CODE, EAD_TOTAL,
        PD_SOURCE, PD_FLOOR, PD_IRB,
        LGD_BE_SOURCE, LGD_DT_SOURCE, ASSET_CORRELATION, CONDITIONAL_PD_99_9,
        EL_RATE_BE, EL_RATE_DT, VAR_RATE_99_9_BE, VAR_RATE_99_9_DT,
        UL_RATE_99_9_BE, UL_RATE_99_9_DT,
        EL_AMOUNT_BE, EL_AMOUNT_DT, VAR_AMOUNT_99_9_BE, VAR_AMOUNT_99_9_DT,
        UL_AMOUNT_99_9_BE, UL_AMOUNT_99_9_DT
    )
    SELECT
        RUN_ID,
        PROCESS_DATE,
        EXPOSURE_ID,
        ACCOUNT_ID,
        CUSTOMER_ID,
        POOL_NAME,
        EXPOSURE_CLASS,
        DEFAULT_FLAG,
        CURRENCY_CODE,
        EAD_TOTAL,
        PD_SOURCE,
        PD_FLOOR,
        PD_IRB,
        LGD_BE_SOURCE,
        LGD_DT_SOURCE,
        ASSET_CORRELATION,
        CONDITIONAL_PD_99_9,
        PD_IRB * LGD_BE_SOURCE,
        PD_IRB * LGD_DT_SOURCE,
        CASE WHEN DEFAULT_FLAG = 1 THEN NULL ELSE CONDITIONAL_PD_99_9 * LGD_BE_SOURCE END,
        CASE WHEN DEFAULT_FLAG = 1 THEN NULL ELSE CONDITIONAL_PD_99_9 * LGD_DT_SOURCE END,
        CASE WHEN DEFAULT_FLAG = 1 THEN NULL
             ELSE LGD_BE_SOURCE * (CONDITIONAL_PD_99_9 - PD_IRB) END,
        CASE WHEN DEFAULT_FLAG = 1 THEN NULL
             ELSE LGD_DT_SOURCE * (CONDITIONAL_PD_99_9 - PD_IRB) END,
        TRY_CONVERT(decimal(28,4), ROUND(EAD_TOTAL * (PD_IRB * LGD_BE_SOURCE), 4)),
        TRY_CONVERT(decimal(28,4), ROUND(EAD_TOTAL * (PD_IRB * LGD_DT_SOURCE), 4)),
        CASE WHEN DEFAULT_FLAG = 1 THEN NULL
             ELSE TRY_CONVERT(decimal(28,4), ROUND(EAD_TOTAL * (CONDITIONAL_PD_99_9 * LGD_BE_SOURCE), 4)) END,
        CASE WHEN DEFAULT_FLAG = 1 THEN NULL
             ELSE TRY_CONVERT(decimal(28,4), ROUND(EAD_TOTAL * (CONDITIONAL_PD_99_9 * LGD_DT_SOURCE), 4)) END,
        CASE WHEN DEFAULT_FLAG = 1 THEN NULL
             ELSE TRY_CONVERT(decimal(28,4), ROUND(EAD_TOTAL * (LGD_BE_SOURCE * (CONDITIONAL_PD_99_9 - PD_IRB)), 4)) END,
        CASE WHEN DEFAULT_FLAG = 1 THEN NULL
             ELSE TRY_CONVERT(decimal(28,4), ROUND(EAD_TOTAL * (LGD_DT_SOURCE * (CONDITIONAL_PD_99_9 - PD_IRB)), 4)) END
    FROM RiskRows;

    IF EXISTS
    (
        SELECT 1
        FROM #VasicekResult
        WHERE EL_AMOUNT_BE IS NULL
           OR EL_AMOUNT_DT IS NULL
           OR (DEFAULT_FLAG = 0 AND
               (VAR_AMOUNT_99_9_BE IS NULL OR VAR_AMOUNT_99_9_DT IS NULL
                OR UL_AMOUNT_99_9_BE IS NULL OR UL_AMOUNT_99_9_DT IS NULL))
    )
        THROW 52621, 'Risk amount calculation exceeded the supported decimal precision.', 1;

    SELECT @RESULT_COUNT = COUNT_BIG(*) FROM #VasicekResult;

    IF @RESULT_COUNT <> @EXPOSURE_COUNT
        THROW 52615, 'Calculated result count does not match staged exposure count.', 1;

    BEGIN TRY
        BEGIN TRANSACTION;

        DELETE FROM irb_calc.VasicekRiskAnalytics
        WHERE RUN_ID = @RUN_ID;

        INSERT INTO irb_calc.VasicekRiskAnalytics
        (
            RUN_ID, PROCESS_DATE, EXPOSURE_ID, ACCOUNT_ID, CUSTOMER_ID, POOL_NAME,
            EXPOSURE_CLASS, DEFAULT_FLAG, CURRENCY_CODE, EAD_TOTAL,
            PD_SOURCE, PD_FLOOR, PD_IRB,
            LGD_BE_SOURCE, LGD_DT_SOURCE, ASSET_CORRELATION, CONDITIONAL_PD_99_9,
            EL_RATE_BE, EL_RATE_DT, VAR_RATE_99_9_BE, VAR_RATE_99_9_DT,
            UL_RATE_99_9_BE, UL_RATE_99_9_DT,
            EL_AMOUNT_BE, EL_AMOUNT_DT, VAR_AMOUNT_99_9_BE, VAR_AMOUNT_99_9_DT,
            UL_AMOUNT_99_9_BE, UL_AMOUNT_99_9_DT,
            METHODOLOGY_VERSION, PARAMETER_VERSION
        )
        SELECT
            RUN_ID, PROCESS_DATE, EXPOSURE_ID, ACCOUNT_ID, CUSTOMER_ID, POOL_NAME,
            EXPOSURE_CLASS, DEFAULT_FLAG, CURRENCY_CODE, EAD_TOTAL,
            PD_SOURCE, PD_FLOOR, PD_IRB,
            LGD_BE_SOURCE, LGD_DT_SOURCE, ASSET_CORRELATION, CONDITIONAL_PD_99_9,
            EL_RATE_BE, EL_RATE_DT, VAR_RATE_99_9_BE, VAR_RATE_99_9_DT,
            UL_RATE_99_9_BE, UL_RATE_99_9_DT,
            EL_AMOUNT_BE, EL_AMOUNT_DT, VAR_AMOUNT_99_9_BE, VAR_AMOUNT_99_9_DT,
            UL_AMOUNT_99_9_BE, UL_AMOUNT_99_9_DT,
            @METHODOLOGY_VERSION, @PARAMETER_VERSION
        FROM #VasicekResult;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0
            ROLLBACK TRANSACTION;

        THROW;
    END CATCH;

    SELECT
        @RUN_ID AS RUN_ID,
        @PROCESS_DATE AS PROCESS_DATE,
        CURRENCY_CODE,
        @EXPOSURE_COUNT AS EXPOSURE_COUNT,
        @RESULT_COUNT AS RESULT_COUNT,
        SUM(CONVERT(bigint, DEFAULT_FLAG)) AS DEFAULT_EXPOSURE_COUNT,
        SUM(CASE WHEN DEFAULT_FLAG = 0 THEN CONVERT(bigint, 1) ELSE CONVERT(bigint, 0) END) AS PERFORMING_EXPOSURE_COUNT,
        SUM(EAD_TOTAL) AS TOTAL_EAD,
        SUM(EL_AMOUNT_BE) AS TOTAL_EL_BE,
        SUM(EL_AMOUNT_DT) AS TOTAL_EL_DT,
        SUM(VAR_AMOUNT_99_9_BE) AS TOTAL_VAR_99_9_BE,
        SUM(VAR_AMOUNT_99_9_DT) AS TOTAL_VAR_99_9_DT,
        SUM(UL_AMOUNT_99_9_BE) AS TOTAL_UL_99_9_BE,
        SUM(UL_AMOUNT_99_9_DT) AS TOTAL_UL_99_9_DT
    FROM #VasicekResult
    GROUP BY CURRENCY_CODE;
END;
GO
