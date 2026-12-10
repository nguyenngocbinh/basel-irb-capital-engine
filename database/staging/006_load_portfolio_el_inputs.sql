SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE irb_stage.usp_LoadPortfolioELInputs
    @RUN_ID bigint
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE
        @PROCESS_DATE date,
        @EXPOSURE_COUNT bigint,
        @PD_ROW_COUNT bigint,
        @LGD_ROW_COUNT bigint,
        @SOURCE_PD nvarchar(256) = N'basel.vw_PortfolioEL_IRB_PD',
        @SOURCE_LGD nvarchar(256) = N'basel.vw_PortfolioEL_IRB_LGD';

    IF @RUN_ID IS NULL
        THROW 52401, 'RUN_ID is required.', 1;

    SELECT @PROCESS_DATE = PROCESS_DATE
    FROM irb_control.EngineRun
    WHERE RUN_ID = @RUN_ID;

    IF @PROCESS_DATE IS NULL
        THROW 52402, 'RUN_ID does not exist or has no PROCESS_DATE.', 1;

    IF OBJECT_ID(N'basel.vw_PortfolioEL_IRB_PD', N'V') IS NULL
        THROW 52403, 'PD source view basel.vw_PortfolioEL_IRB_PD is missing.', 1;

    IF OBJECT_ID(N'basel.vw_PortfolioEL_IRB_LGD', N'V') IS NULL
        THROW 52404, 'LGD source view basel.vw_PortfolioEL_IRB_LGD is missing.', 1;

    IF NOT EXISTS
    (
        SELECT 1
        FROM irb_stage.Exposure
        WHERE RUN_ID = @RUN_ID
    )
        THROW 52405, 'No staged exposures exist for the supplied RUN_ID.', 1;

    IF EXISTS
    (
        SELECT 1
        FROM irb_stage.Exposure
        WHERE RUN_ID = @RUN_ID
          AND
          (
              PROCESS_DATE <> @PROCESS_DATE
              OR NULLIF(LTRIM(RTRIM(ACCOUNT_ID)), '') IS NULL
              OR NULLIF(LTRIM(RTRIM(CUSTOMER_ID)), '') IS NULL
          )
    )
        THROW 52406, 'Staged Exposure PROCESS_DATE does not match EngineRun.', 1;

    IF EXISTS
    (
        SELECT LTRIM(RTRIM(ACCOUNT_ID)) AS ACCOUNT_ID
        FROM irb_stage.Exposure
        WHERE RUN_ID = @RUN_ID
        GROUP BY LTRIM(RTRIM(ACCOUNT_ID))
        HAVING COUNT_BIG(*) > 1
    )
        THROW 52407, 'Portfolio EL adapter requires one staged EXPOSURE per ACCOUNT_ID in a run.', 1;

    IF EXISTS
    (
        SELECT 1
        FROM basel.vw_PortfolioEL_IRB_PD
        WHERE REPORTING_DATE >= @PROCESS_DATE
          AND REPORTING_DATE < DATEADD(day, 1, @PROCESS_DATE)
          AND
          (
              NULLIF(LTRIM(RTRIM(CONVERT(varchar(max), ACCOUNT_ID))), '') IS NULL
              OR LEN(CONVERT(varchar(max), ACCOUNT_ID)) > 100
              OR LEN(CONVERT(varchar(max), CUSTOMER_ID)) > 100
              OR LEN(CONVERT(varchar(max), RATING)) > 50
              OR LEN(CONVERT(varchar(max), MODEL_TYPE)) > 50
              OR LEN(CONVERT(varchar(max), POOL_ID)) > 100
              OR LEN(CONVERT(varchar(max), POOL_NAME)) > 100
              OR LEN(CONVERT(varchar(max), BUCKET)) > 100
              OR LEN(CONVERT(nvarchar(max), BUCKET_DESC)) > 200
          )
    )
        THROW 52421, 'PD source contains NULL account identifiers or values exceeding the staging column lengths.', 1;

    IF EXISTS
    (
        SELECT 1
        FROM basel.vw_PortfolioEL_IRB_LGD
        WHERE REPORTING_DATE >= @PROCESS_DATE
          AND REPORTING_DATE < DATEADD(day, 1, @PROCESS_DATE)
          AND
          (
              ACCOUNT_ID IS NULL
              OR LEN(CONVERT(varchar(max), ACCOUNT_ID)) > 100
              OR LEN(CONVERT(varchar(max), MODEL_NAME)) > 100
              OR LEN(CONVERT(varchar(max), PREBIN)) > 100
              OR LEN(CONVERT(varchar(max), REBIN)) > 100
          )
    )
        THROW 52422, 'LGD source contains NULL account identifiers or values exceeding the staging column lengths.', 1;

    SELECT
        LTRIM(RTRIM(CONVERT(varchar(100), ACCOUNT_ID))) AS ACCOUNT_ID,
        LTRIM(RTRIM(CONVERT(varchar(100), CUSTOMER_ID))) AS CUSTOMER_ID,
        CONVERT(varchar(50), RATING) AS RATING_GRADE,
        CONVERT(varchar(50), MODEL_TYPE) AS MODEL_TYPE,
        CONVERT(varchar(100), POOL_ID) AS POOL_ID,
        CONVERT(varchar(100), POOL_NAME) AS POOL_NAME,
        CONVERT(varchar(100), BUCKET) AS BUCKET,
        CONVERT(nvarchar(200), BUCKET_DESC) AS BUCKET_DESC,
        TRY_CONVERT(decimal(19,12), PD_TTC) AS PD_TTC
    INTO #PDSource
    FROM basel.vw_PortfolioEL_IRB_PD
    WHERE REPORTING_DATE >= @PROCESS_DATE
      AND REPORTING_DATE < DATEADD(day, 1, @PROCESS_DATE);

    SELECT
        LTRIM(RTRIM(CONVERT(varchar(100), ACCOUNT_ID))) AS ACCOUNT_ID,
        CONVERT(varchar(100), MODEL_NAME) AS MODEL_NAME,
        CONVERT(varchar(100), PREBIN) AS PREBIN,
        CONVERT(varchar(100), REBIN) AS REBIN,
        TRY_CONVERT(decimal(19,12), LGD_BE) AS LGD_BE,
        TRY_CONVERT(decimal(19,12), LGD_DT) AS LGD_DT
    INTO #LGDSource
    FROM basel.vw_PortfolioEL_IRB_LGD
    WHERE REPORTING_DATE >= @PROCESS_DATE
      AND REPORTING_DATE < DATEADD(day, 1, @PROCESS_DATE);

    IF NOT EXISTS (SELECT 1 FROM #PDSource)
        THROW 52408, 'PD source view has no rows for the EngineRun PROCESS_DATE.', 1;

    IF NOT EXISTS (SELECT 1 FROM #LGDSource)
        THROW 52409, 'LGD source view has no rows for the EngineRun PROCESS_DATE.', 1;

    IF EXISTS
    (
        SELECT ACCOUNT_ID
        FROM #PDSource
        GROUP BY ACCOUNT_ID
        HAVING ACCOUNT_ID IS NULL OR COUNT_BIG(*) > 1
    )
        THROW 52410, 'PD source contains NULL or duplicate ACCOUNT_ID values.', 1;

    IF EXISTS
    (
        SELECT ACCOUNT_ID
        FROM #LGDSource
        GROUP BY ACCOUNT_ID
        HAVING ACCOUNT_ID IS NULL OR COUNT_BIG(*) > 1
    )
        THROW 52411, 'LGD source contains NULL or duplicate ACCOUNT_ID values.', 1;

    IF EXISTS
    (
        SELECT 1
        FROM #PDSource
        WHERE CUSTOMER_ID IS NULL
           OR NULLIF(LTRIM(RTRIM(CUSTOMER_ID)), '') IS NULL
           OR POOL_NAME IS NULL
           OR NULLIF(LTRIM(RTRIM(POOL_NAME)), '') IS NULL
           OR PD_TTC IS NULL
           OR PD_TTC < 0
           OR PD_TTC > 1
    )
        THROW 52412, 'PD source contains missing required attributes or PD outside [0, 1].', 1;

    IF EXISTS
    (
        SELECT 1
        FROM #LGDSource
        WHERE LGD_BE IS NULL
           OR LGD_DT IS NULL
           OR LGD_BE < 0
           OR LGD_BE > 1.05
           OR LGD_DT < 0
           OR LGD_DT > 1.05
    )
        THROW 52413, 'LGD source contains missing or invalid LGD values; valid range is [0, 1.05].', 1;

    IF EXISTS
    (
        SELECT 1
        FROM #PDSource
        WHERE POOL_NAME NOT IN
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
        THROW 52423, 'PD source contains a POOL_NAME without an approved staging classification.', 1;


    SELECT @EXPOSURE_COUNT = COUNT_BIG(*)
    FROM irb_stage.Exposure
    WHERE RUN_ID = @RUN_ID;

    SELECT @PD_ROW_COUNT = COUNT_BIG(*) FROM #PDSource;
    SELECT @LGD_ROW_COUNT = COUNT_BIG(*) FROM #LGDSource;

    DECLARE
        @PD_WITHOUT_EXPOSURE bigint,
        @EXPOSURE_WITHOUT_PD bigint,
        @LGD_WITHOUT_PD bigint,
        @PD_WITHOUT_LGD bigint;

    SELECT @PD_WITHOUT_EXPOSURE = COUNT_BIG(*)
    FROM #PDSource AS p
    LEFT JOIN irb_stage.Exposure AS e
        ON e.RUN_ID = @RUN_ID
       AND LTRIM(RTRIM(e.ACCOUNT_ID)) = p.ACCOUNT_ID
    WHERE e.EXPOSURE_ID IS NULL;

    SELECT @EXPOSURE_WITHOUT_PD = COUNT_BIG(*)
    FROM irb_stage.Exposure AS e
    LEFT JOIN #PDSource AS p
        ON p.ACCOUNT_ID = LTRIM(RTRIM(e.ACCOUNT_ID))
    WHERE e.RUN_ID = @RUN_ID
      AND p.ACCOUNT_ID IS NULL;

    SELECT @LGD_WITHOUT_PD = COUNT_BIG(*)
    FROM #LGDSource AS l
    LEFT JOIN #PDSource AS p
        ON p.ACCOUNT_ID = l.ACCOUNT_ID
    WHERE p.ACCOUNT_ID IS NULL;

    SELECT @PD_WITHOUT_LGD = COUNT_BIG(*)
    FROM #PDSource AS p
    LEFT JOIN #LGDSource AS l
        ON l.ACCOUNT_ID = p.ACCOUNT_ID
    WHERE l.ACCOUNT_ID IS NULL;

    IF @PD_WITHOUT_EXPOSURE > 0 OR @EXPOSURE_WITHOUT_PD > 0
        THROW 52415, 'PD and staged Exposure account sets do not match. Inspect #PDSource and irb_stage.Exposure by RUN_ID and PROCESS_DATE.', 1;

    IF @LGD_WITHOUT_PD > 0 OR @PD_WITHOUT_LGD > 0
        THROW 52417, 'PD and LGD account sets do not match. Inspect #PDSource and #LGDSource by ACCOUNT_ID.', 1;

    IF @PD_ROW_COUNT <> @EXPOSURE_COUNT OR @LGD_ROW_COUNT <> @EXPOSURE_COUNT
        THROW 52414, 'PD, LGD and Exposure counts differ despite account-set checks; inspect source duplicates and account normalization.', 1;

    IF EXISTS
    (
        SELECT 1
        FROM #PDSource AS p
        INNER JOIN irb_stage.Exposure AS e
            ON e.RUN_ID = @RUN_ID
           AND LTRIM(RTRIM(e.ACCOUNT_ID)) = p.ACCOUNT_ID
        WHERE e.CUSTOMER_ID IS NOT NULL
          AND LTRIM(RTRIM(e.CUSTOMER_ID)) <> LTRIM(RTRIM(p.CUSTOMER_ID))
    )
        THROW 52419, 'PD source CUSTOMER_ID does not match the staged Exposure CUSTOMER_ID.', 1;

    IF EXISTS
    (
        SELECT 1
        FROM #PDSource AS p
        INNER JOIN irb_stage.Exposure AS e
            ON e.RUN_ID = @RUN_ID
           AND LTRIM(RTRIM(e.ACCOUNT_ID)) = p.ACCOUNT_ID
        WHERE e.POOL_NAME IS NOT NULL
          AND e.POOL_NAME <> p.POOL_NAME
    )
        THROW 52420, 'PD source POOL_NAME does not match the staged Exposure POOL_NAME.', 1;

    BEGIN TRY
        BEGIN TRANSACTION;

        DELETE FROM irb_stage.PDInput WHERE RUN_ID = @RUN_ID;
        DELETE FROM irb_stage.LGDInput WHERE RUN_ID = @RUN_ID;

        INSERT INTO irb_stage.PDInput
        (
            RUN_ID, PROCESS_DATE, EXPOSURE_ID, ACCOUNT_ID, CUSTOMER_ID,
            RATING_GRADE, MODEL_TYPE, POOL_ID, POOL_NAME, BUCKET, BUCKET_DESC,
            PD_TTC, PD_ASSIGNMENT_LEVEL, SOURCE_SYSTEM, SOURCE_RECORD_ID
        )
        SELECT
            @RUN_ID,
            @PROCESS_DATE,
            e.EXPOSURE_ID,
            p.ACCOUNT_ID,
            p.CUSTOMER_ID,
            p.RATING_GRADE,
            p.MODEL_TYPE,
            p.POOL_ID,
            p.POOL_NAME,
            p.BUCKET,
            p.BUCKET_DESC,
            p.PD_TTC,
            NULL,
            'PORTFOLIO_EL',
            p.ACCOUNT_ID
        FROM #PDSource AS p
        INNER JOIN irb_stage.Exposure AS e
            ON e.RUN_ID = @RUN_ID
           AND LTRIM(RTRIM(e.ACCOUNT_ID)) = p.ACCOUNT_ID;

        INSERT INTO irb_stage.LGDInput
        (
            RUN_ID, PROCESS_DATE, EXPOSURE_ID, ACCOUNT_ID, CUSTOMER_ID,
            MODEL_NAME, PREBIN, REBIN, LGD_BE, LGD_DT, SOURCE_SYSTEM, SOURCE_RECORD_ID
        )
        SELECT
            @RUN_ID,
            @PROCESS_DATE,
            e.EXPOSURE_ID,
            l.ACCOUNT_ID,
            e.CUSTOMER_ID,
            l.MODEL_NAME,
            l.PREBIN,
            l.REBIN,
            l.LGD_BE,
            l.LGD_DT,
            'PORTFOLIO_EL',
            l.ACCOUNT_ID
        FROM #LGDSource AS l
        INNER JOIN irb_stage.Exposure AS e
            ON e.RUN_ID = @RUN_ID
           AND LTRIM(RTRIM(e.ACCOUNT_ID)) = l.ACCOUNT_ID;

        IF EXISTS
        (
            SELECT 1
            FROM irb_control.RunInputManifest
            WHERE RUN_ID = @RUN_ID
              AND INPUT_NAME = 'PD_INPUT'
        )
            UPDATE irb_control.RunInputManifest
            SET SOURCE_OBJECT = @SOURCE_PD, SOURCE_SYSTEM = 'PORTFOLIO_EL',
                ROW_COUNT = @PD_ROW_COUNT, DISTINCT_EXPOSURE_COUNT = @PD_ROW_COUNT,
                CONTENT_HASH = NULL, CAPTURED_AT = SYSUTCDATETIME()
            WHERE RUN_ID = @RUN_ID AND INPUT_NAME = 'PD_INPUT';
        ELSE
            INSERT INTO irb_control.RunInputManifest
            (
                RUN_ID, INPUT_NAME, SOURCE_OBJECT, SOURCE_SYSTEM, SOURCE_EXTRACT_ID,
                ROW_COUNT, DISTINCT_EXPOSURE_COUNT, CONTENT_HASH
            )
            VALUES
            (
                @RUN_ID, 'PD_INPUT', @SOURCE_PD, 'PORTFOLIO_EL', NULL,
                @PD_ROW_COUNT, @PD_ROW_COUNT, NULL
            );

        IF EXISTS
        (
            SELECT 1
            FROM irb_control.RunInputManifest
            WHERE RUN_ID = @RUN_ID
              AND INPUT_NAME = 'LGD_INPUT'
        )
            UPDATE irb_control.RunInputManifest
            SET SOURCE_OBJECT = @SOURCE_LGD, SOURCE_SYSTEM = 'PORTFOLIO_EL',
                ROW_COUNT = @LGD_ROW_COUNT, DISTINCT_EXPOSURE_COUNT = @LGD_ROW_COUNT,
                CONTENT_HASH = NULL, CAPTURED_AT = SYSUTCDATETIME()
            WHERE RUN_ID = @RUN_ID AND INPUT_NAME = 'LGD_INPUT';
        ELSE
            INSERT INTO irb_control.RunInputManifest
            (
                RUN_ID, INPUT_NAME, SOURCE_OBJECT, SOURCE_SYSTEM, SOURCE_EXTRACT_ID,
                ROW_COUNT, DISTINCT_EXPOSURE_COUNT, CONTENT_HASH
            )
            VALUES
            (
                @RUN_ID, 'LGD_INPUT', @SOURCE_LGD, 'PORTFOLIO_EL', NULL,
                @LGD_ROW_COUNT, @LGD_ROW_COUNT, NULL
            );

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
        @PD_ROW_COUNT AS PD_ROW_COUNT,
        @LGD_ROW_COUNT AS LGD_ROW_COUNT;
END;
GO
