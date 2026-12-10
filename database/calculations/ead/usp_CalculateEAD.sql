SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE irb_calc.usp_CalculateEAD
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
        @OFF_BALANCE_COUNT bigint,
        @MANIFEST_OFF_BALANCE_COUNT bigint,
        @MANIFEST_DISTINCT_ACCOUNT_COUNT bigint,
        @DISTINCT_ACCOUNT_COUNT bigint,
        @CCF_PARAMETER_COUNT int,
        @MANIFEST_CCF_PARAMETER_COUNT int,
        @RESULT_COUNT bigint;

    IF @RUN_ID IS NULL
        THROW 52710, 'RUN_ID is required.', 1;

    SELECT
        @PROCESS_DATE = PROCESS_DATE,
        @METHODOLOGY_VERSION = METHODOLOGY_VERSION,
        @PARAMETER_VERSION = PARAMETER_VERSION
    FROM irb_control.EngineRun
    WHERE RUN_ID = @RUN_ID;

    IF @PROCESS_DATE IS NULL
        THROW 52711, 'RUN_ID does not exist or has no PROCESS_DATE.', 1;

    IF NULLIF(LTRIM(RTRIM(@METHODOLOGY_VERSION)), '') IS NULL
       OR NULLIF(LTRIM(RTRIM(@PARAMETER_VERSION)), '') IS NULL
        THROW 52712, 'EngineRun must contain METHODOLOGY_VERSION and PARAMETER_VERSION.', 1;

    IF OBJECT_ID(N'irb_stage.Exposure', N'U') IS NULL
       OR OBJECT_ID(N'irb_stage.OffBalanceInput', N'U') IS NULL
       OR OBJECT_ID(N'irb_calc.EADResult', N'U') IS NULL
       OR OBJECT_ID(N'irb_control.RunInputManifest', N'U') IS NULL
       OR OBJECT_ID(N'irb_control.RunParameterManifest', N'U') IS NULL
       OR OBJECT_ID(N'irb_param.CCFMapping', N'U') IS NULL
        THROW 52713, 'One or more required EAD objects are missing.', 1;

    IF NOT EXISTS
    (
        SELECT 1
        FROM irb_control.RunInputManifest
        WHERE RUN_ID = @RUN_ID
          AND INPUT_NAME = 'OFF_BALANCE_INPUT'
    )
        THROW 52714, 'OFF_BALANCE_INPUT manifest is required, including when the source population is empty.', 1;

    SELECT @EXPOSURE_COUNT = COUNT_BIG(*)
    FROM irb_stage.Exposure
    WHERE RUN_ID = @RUN_ID;

    SELECT @OFF_BALANCE_COUNT = COUNT_BIG(*)
    FROM irb_stage.OffBalanceInput
    WHERE RUN_ID = @RUN_ID;

    SELECT
        @MANIFEST_OFF_BALANCE_COUNT = ROW_COUNT,
        @MANIFEST_DISTINCT_ACCOUNT_COUNT = DISTINCT_EXPOSURE_COUNT
    FROM irb_control.RunInputManifest
    WHERE RUN_ID = @RUN_ID
      AND INPUT_NAME = 'OFF_BALANCE_INPUT';

    IF @EXPOSURE_COUNT = 0
        THROW 52715, 'No staged exposures exist for the supplied RUN_ID.', 1;

    SELECT @DISTINCT_ACCOUNT_COUNT = COUNT_BIG(DISTINCT LTRIM(RTRIM(ACCOUNT_ID)))
    FROM irb_stage.OffBalanceInput
    WHERE RUN_ID = @RUN_ID;

    IF @MANIFEST_OFF_BALANCE_COUNT IS NULL
       OR @MANIFEST_OFF_BALANCE_COUNT <> @OFF_BALANCE_COUNT
       OR (@MANIFEST_DISTINCT_ACCOUNT_COUNT IS NOT NULL
           AND @MANIFEST_DISTINCT_ACCOUNT_COUNT <> @DISTINCT_ACCOUNT_COUNT)
        THROW 52716, 'OFF_BALANCE_INPUT row count or distinct account count does not reconcile to its run manifest.', 1;

    IF EXISTS
    (
        SELECT 1
        FROM irb_stage.Exposure
        WHERE RUN_ID = @RUN_ID
          AND
          (
              PROCESS_DATE <> @PROCESS_DATE
              OR OUTSTANDING_BALANCE IS NULL
              OR OUTSTANDING_BALANCE < 0
              OR NULLIF(LTRIM(RTRIM(CURRENCY_CODE)), '') IS NULL
              OR LEN(LTRIM(RTRIM(CURRENCY_CODE))) <> 3
              OR NULLIF(LTRIM(RTRIM(ACCOUNT_ID)), '') IS NULL
          )
    )
        THROW 52717, 'Exposure contains a missing balance, currency, account key or mismatched PROCESS_DATE.', 1;

    IF EXISTS
    (
        SELECT ACCOUNT_ID
        FROM irb_stage.Exposure
        WHERE RUN_ID = @RUN_ID
        GROUP BY ACCOUNT_ID
        HAVING COUNT_BIG(*) > 1
    )
        THROW 52718, 'EAD aggregation requires one EXPOSURE_ID per ACCOUNT_ID until an explicit allocation contract is available.', 1;

    IF EXISTS
    (
        SELECT 1
        FROM irb_stage.OffBalanceInput
        WHERE RUN_ID = @RUN_ID
          AND
          (
              PROCESS_DATE <> @PROCESS_DATE
              OR PARAMETER_VERSION <> @PARAMETER_VERSION
              OR NULLIF(LTRIM(RTRIM(ACCOUNT_ID)), '') IS NULL
              OR NULLIF(LTRIM(RTRIM(PRODUCT_TYPE)), '') IS NULL
              OR NULLIF(LTRIM(RTRIM(PRODUCT_CODE)), '') IS NULL
              OR NOMINAL_AMOUNT < 0
              OR CCF < 0 OR CCF > 1
              OR CREDIT_EQUIVALENT_AMOUNT < 0
              OR CURRENCY_CODE IS NULL
              OR LEN(LTRIM(RTRIM(CURRENCY_CODE))) <> 3
              OR CREDIT_EQUIVALENT_AMOUNT <>
                    CONVERT(decimal(19,4), ROUND(NOMINAL_AMOUNT * CCF, 4))
          )
    )
        THROW 52719, 'OffBalanceInput contains an invalid date, parameter version, amount, CCF or currency.', 1;

    IF EXISTS
    (
        SELECT 1
        FROM irb_stage.OffBalanceInput AS o
        LEFT JOIN irb_stage.Exposure AS e
            ON e.RUN_ID = o.RUN_ID
           AND LTRIM(RTRIM(e.ACCOUNT_ID)) = LTRIM(RTRIM(o.ACCOUNT_ID))
        WHERE o.RUN_ID = @RUN_ID
          AND
          (
              e.EXPOSURE_ID IS NULL
              OR o.CURRENCY_CODE <> e.CURRENCY_CODE
              OR (o.CUSTOMER_ID IS NOT NULL AND e.CUSTOMER_ID IS NOT NULL
                  AND LTRIM(RTRIM(o.CUSTOMER_ID)) <> LTRIM(RTRIM(e.CUSTOMER_ID)))
          )
    )
        THROW 52720, 'OffBalanceInput contains an unmatched account or inconsistent customer/currency mapping.', 1;

    IF @OFF_BALANCE_COUNT > 0
    BEGIN
        IF OBJECT_ID(N'irb_param.CCFMapping', N'U') IS NULL
            THROW 52727, 'CCFMapping parameter table is missing.', 1;

        SELECT @MANIFEST_CCF_PARAMETER_COUNT = PARAMETER_COUNT
        FROM irb_control.RunParameterManifest
        WHERE RUN_ID = @RUN_ID
          AND PARAMETER_TYPE = 'CCF_MAPPING'
          AND PARAMETER_VERSION = @PARAMETER_VERSION
          AND APPROVAL_STATUS = 'APPROVED'
          AND EFFECTIVE_DATE <= @PROCESS_DATE;

        SELECT @CCF_PARAMETER_COUNT = COUNT(*)
        FROM irb_param.CCFMapping
        WHERE PARAMETER_VERSION = @PARAMETER_VERSION
          AND APPROVAL_STATUS = 'APPROVED';

        IF @MANIFEST_CCF_PARAMETER_COUNT IS NULL
           OR @MANIFEST_CCF_PARAMETER_COUNT <= 0
           OR @CCF_PARAMETER_COUNT <> @MANIFEST_CCF_PARAMETER_COUNT
            THROW 52721, 'Approved CCF_MAPPING rows do not reconcile to the run parameter manifest.', 1;

        IF EXISTS
        (
            SELECT 1
            FROM irb_stage.OffBalanceInput AS o
            LEFT JOIN irb_param.CCFMapping AS c
                ON c.PARAMETER_VERSION = @PARAMETER_VERSION
               AND c.PRODUCT_TYPE = o.PRODUCT_TYPE
               AND c.PRODUCT_CODE = o.PRODUCT_CODE
               AND c.APPROVAL_STATUS = 'APPROVED'
            WHERE o.RUN_ID = @RUN_ID
              AND
              (
                  c.PRODUCT_TYPE IS NULL
                  OR o.CCF <> c.CCF
                  OR o.CREDIT_EQUIVALENT_AMOUNT <>
                        CONVERT(decimal(19,4), ROUND(o.NOMINAL_AMOUNT * c.CCF, 4))
              )
        )
            THROW 52722, 'OffBalanceInput CCF does not match exactly one approved CCF mapping.', 1;
    END;

    CREATE TABLE #OffBalanceAggregate
    (
        ACCOUNT_ID varchar(100) NOT NULL PRIMARY KEY,
        OFF_BALANCE_NOMINAL_AMOUNT decimal(28,4) NOT NULL,
        OFF_BALANCE_CREDIT_EQUIVALENT decimal(28,4) NOT NULL,
        OFF_BALANCE_CONTRACT_COUNT bigint NOT NULL
    );

    INSERT INTO #OffBalanceAggregate
    (
        ACCOUNT_ID,
        OFF_BALANCE_NOMINAL_AMOUNT,
        OFF_BALANCE_CREDIT_EQUIVALENT,
        OFF_BALANCE_CONTRACT_COUNT
    )
    SELECT
        LTRIM(RTRIM(o.ACCOUNT_ID)),
        TRY_CONVERT(decimal(28,4), SUM(o.NOMINAL_AMOUNT)),
        TRY_CONVERT
        (
            decimal(28,4),
            SUM(CONVERT(decimal(19,4), ROUND(o.NOMINAL_AMOUNT * c.CCF, 4)))
        ),
        COUNT_BIG(*)
    FROM irb_stage.OffBalanceInput AS o
    INNER JOIN irb_param.CCFMapping AS c
        ON c.PARAMETER_VERSION = @PARAMETER_VERSION
       AND c.PRODUCT_TYPE = o.PRODUCT_TYPE
       AND c.PRODUCT_CODE = o.PRODUCT_CODE
       AND c.APPROVAL_STATUS = 'APPROVED'
    WHERE o.RUN_ID = @RUN_ID
    GROUP BY LTRIM(RTRIM(o.ACCOUNT_ID));

    IF EXISTS
    (
        SELECT 1
        FROM #OffBalanceAggregate
        WHERE OFF_BALANCE_NOMINAL_AMOUNT IS NULL
           OR OFF_BALANCE_CREDIT_EQUIVALENT IS NULL
    )
        THROW 52724, 'Aggregated off-balance amounts exceed the supported decimal precision.', 1;

    CREATE TABLE #EADResult
    (
        RUN_ID bigint NOT NULL,
        PROCESS_DATE date NOT NULL,
        EXPOSURE_ID varchar(100) NOT NULL,
        ACCOUNT_ID varchar(100) NOT NULL,
        CUSTOMER_ID varchar(100) NULL,
        EXPOSURE_CLASS varchar(30) NOT NULL,
        IRB_APPROACH varchar(10) NULL,
        DEFAULT_FLAG bit NULL,
        CURRENCY_CODE char(3) NOT NULL,
        ON_BALANCE_EAD decimal(28,4) NOT NULL,
        OFF_BALANCE_NOMINAL_AMOUNT decimal(28,4) NOT NULL,
        OFF_BALANCE_CREDIT_EQUIVALENT decimal(28,4) NOT NULL,
        TOTAL_EAD decimal(28,4) NOT NULL,
        OFF_BALANCE_CONTRACT_COUNT bigint NOT NULL
    );

    INSERT INTO #EADResult
    (
        RUN_ID, PROCESS_DATE, EXPOSURE_ID, ACCOUNT_ID, CUSTOMER_ID,
        EXPOSURE_CLASS, IRB_APPROACH, DEFAULT_FLAG, CURRENCY_CODE,
        ON_BALANCE_EAD, OFF_BALANCE_NOMINAL_AMOUNT,
        OFF_BALANCE_CREDIT_EQUIVALENT, TOTAL_EAD, OFF_BALANCE_CONTRACT_COUNT
    )
    SELECT
        e.RUN_ID,
        e.PROCESS_DATE,
        e.EXPOSURE_ID,
        e.ACCOUNT_ID,
        e.CUSTOMER_ID,
        e.EXPOSURE_CLASS,
        e.IRB_APPROACH,
        e.DEFAULT_FLAG,
        e.CURRENCY_CODE,
        CONVERT(decimal(28,4), e.OUTSTANDING_BALANCE),
        COALESCE(o.OFF_BALANCE_NOMINAL_AMOUNT, CONVERT(decimal(28,4), 0)),
        COALESCE(o.OFF_BALANCE_CREDIT_EQUIVALENT, CONVERT(decimal(28,4), 0)),
        CONVERT(decimal(28,4), e.OUTSTANDING_BALANCE)
            + COALESCE(o.OFF_BALANCE_CREDIT_EQUIVALENT, CONVERT(decimal(28,4), 0)),
        COALESCE(o.OFF_BALANCE_CONTRACT_COUNT, CONVERT(bigint, 0))
    FROM irb_stage.Exposure AS e
    LEFT JOIN #OffBalanceAggregate AS o
        ON o.ACCOUNT_ID = LTRIM(RTRIM(e.ACCOUNT_ID))
    WHERE e.RUN_ID = @RUN_ID;

    IF EXISTS
    (
        SELECT 1
        FROM #EADResult
        WHERE TOTAL_EAD < ON_BALANCE_EAD
           OR TOTAL_EAD <> ON_BALANCE_EAD + OFF_BALANCE_CREDIT_EQUIVALENT
    )
        THROW 52725, 'Calculated EAD does not reconcile to on-balance and off-balance components.', 1;

    SELECT @RESULT_COUNT = COUNT_BIG(*) FROM #EADResult;

    IF @RESULT_COUNT <> @EXPOSURE_COUNT
        THROW 52726, 'EAD result count does not match staged exposure count.', 1;

    BEGIN TRY
        BEGIN TRANSACTION;

        DELETE FROM irb_calc.EADResult
        WHERE RUN_ID = @RUN_ID;

        INSERT INTO irb_calc.EADResult
        (
            RUN_ID, PROCESS_DATE, EXPOSURE_ID, ACCOUNT_ID, CUSTOMER_ID,
            EXPOSURE_CLASS, IRB_APPROACH, DEFAULT_FLAG, CURRENCY_CODE,
            ON_BALANCE_EAD, OFF_BALANCE_NOMINAL_AMOUNT,
            OFF_BALANCE_CREDIT_EQUIVALENT, TOTAL_EAD,
            OFF_BALANCE_CONTRACT_COUNT, EAD_METHOD,
            METHODOLOGY_VERSION, PARAMETER_VERSION
        )
        SELECT
            RUN_ID, PROCESS_DATE, EXPOSURE_ID, ACCOUNT_ID, CUSTOMER_ID,
            EXPOSURE_CLASS, IRB_APPROACH, DEFAULT_FLAG, CURRENCY_CODE,
            ON_BALANCE_EAD, OFF_BALANCE_NOMINAL_AMOUNT,
            OFF_BALANCE_CREDIT_EQUIVALENT, TOTAL_EAD,
            OFF_BALANCE_CONTRACT_COUNT,
            'ON_BALANCE_PLUS_CCF_OFF_BALANCE',
            @METHODOLOGY_VERSION,
            @PARAMETER_VERSION
        FROM #EADResult;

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
        @EXPOSURE_COUNT AS EXPOSURE_COUNT,
        @OFF_BALANCE_COUNT AS OFF_BALANCE_CONTRACT_COUNT,
        @RESULT_COUNT AS EAD_RESULT_COUNT,
        SUM(ON_BALANCE_EAD) AS ON_BALANCE_EAD,
        SUM(OFF_BALANCE_CREDIT_EQUIVALENT) AS OFF_BALANCE_EAD,
        SUM(TOTAL_EAD) AS TOTAL_EAD
    FROM #EADResult;
END;
GO
