SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE irb_stage.usp_LoadExposure
    @RUN_ID bigint
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE
        @PROCESS_DATE date,
        @SOURCE_ROW_COUNT bigint,
        @EXPOSURE_ROW_COUNT bigint,
        @SOURCE_OBJECT nvarchar(256) = N'irb_stage.vw_ExposureSource',
        @PD_SOURCE_OBJECT nvarchar(256) = N'basel.vw_PortfolioEL_IRB_PD';

    IF @RUN_ID IS NULL
        THROW 52301, 'RUN_ID is required.', 1;

    SELECT @PROCESS_DATE = PROCESS_DATE
    FROM irb_control.EngineRun
    WHERE RUN_ID = @RUN_ID;

    IF @PROCESS_DATE IS NULL
        THROW 52302, 'RUN_ID does not exist or has no PROCESS_DATE.', 1;

    IF OBJECT_ID(N'irb_stage.Exposure', N'U') IS NULL
        THROW 52303, 'Exposure staging table is missing.', 1;

    IF OBJECT_ID(N'irb_stage.vw_ExposureSource', N'V') IS NULL
        THROW 52304, 'Exposure source view is missing.', 1;

    IF OBJECT_ID(N'basel.vw_PortfolioEL_IRB_PD', N'V') IS NULL
        THROW 52305, 'PD source view is missing; POOL_ID, POOL_NAME and RATING_GRADE are required.', 1;

    IF EXISTS
    (
        SELECT 1
        FROM irb_stage.vw_ExposureSource
        WHERE PROCESS_DATE >= @PROCESS_DATE
          AND PROCESS_DATE < DATEADD(day, 1, @PROCESS_DATE)
          AND
          (
              NULLIF(LTRIM(RTRIM(CONVERT(varchar(100), ACCOUNT_ID))), '') IS NULL
              OR LEN(CONVERT(varchar(max), ACCOUNT_ID)) > 100
              OR NULLIF(LTRIM(RTRIM(CONVERT(varchar(100), CONTRACT_ID))), '') IS NULL
              OR LEN(CONVERT(varchar(max), CONTRACT_ID)) > 100
              OR NULLIF(LTRIM(RTRIM(CONVERT(varchar(100), CUSTOMER_ID))), '') IS NULL
              OR LEN(CONVERT(varchar(max), CUSTOMER_ID)) > 100
              OR TRY_CONVERT(decimal(19,4), OS_AMOUNT) IS NULL
              OR TRY_CONVERT(decimal(19,4), OS_AMOUNT) < 0
          )
    )
        THROW 52306, 'Exposure source contains missing account/contract identifiers or invalid/negative OS_AMOUNT.', 1;

    IF EXISTS
    (
        SELECT LTRIM(RTRIM(CONVERT(varchar(100), ACCOUNT_ID)))
        FROM irb_stage.vw_ExposureSource
        WHERE PROCESS_DATE >= @PROCESS_DATE
          AND PROCESS_DATE < DATEADD(day, 1, @PROCESS_DATE)
        GROUP BY LTRIM(RTRIM(CONVERT(varchar(100), ACCOUNT_ID)))
        HAVING COUNT_BIG(*) > 1
    )
        THROW 52307, 'Exposure source contains duplicate PROCESS_DATE + ACCOUNT_ID rows.', 1;

    SELECT
        LTRIM(RTRIM(CONVERT(varchar(100), s.ACCOUNT_ID))) AS ACCOUNT_ID,
        LTRIM(RTRIM(CONVERT(varchar(100), s.CUSTOMER_ID))) AS CUSTOMER_ID,
        LTRIM(RTRIM(CONVERT(varchar(100), s.CONTRACT_ID))) AS SOURCE_RECORD_ID,
        TRY_CONVERT(decimal(19,4), s.OS_AMOUNT) AS OUTSTANDING_BALANCE,
        LTRIM(RTRIM(CONVERT(varchar(100), p.POOL_ID))) AS POOL_ID,
        LTRIM(RTRIM(CONVERT(varchar(100), p.POOL_NAME))) AS POOL_NAME,
        CONVERT(varchar(50), p.RATING) AS RATING_GRADE
    INTO #ExposureSource
    FROM irb_stage.vw_ExposureSource AS s
    INNER JOIN basel.vw_PortfolioEL_IRB_PD AS p
        ON p.REPORTING_DATE >= @PROCESS_DATE
       AND p.REPORTING_DATE < DATEADD(day, 1, @PROCESS_DATE)
       AND LTRIM(RTRIM(CONVERT(varchar(100), p.ACCOUNT_ID))) =
           LTRIM(RTRIM(CONVERT(varchar(100), s.ACCOUNT_ID)))
    WHERE s.PROCESS_DATE >= @PROCESS_DATE
      AND s.PROCESS_DATE < DATEADD(day, 1, @PROCESS_DATE);

    IF NOT EXISTS
    (
        SELECT 1
        FROM irb_stage.vw_ExposureSource
        WHERE PROCESS_DATE >= @PROCESS_DATE
          AND PROCESS_DATE < DATEADD(day, 1, @PROCESS_DATE)
    )
        THROW 52308, 'Exposure source has no rows for the EngineRun PROCESS_DATE.', 1;

    IF EXISTS
    (
        SELECT 1
        FROM irb_stage.vw_ExposureSource AS s
        LEFT JOIN basel.vw_PortfolioEL_IRB_PD AS p
            ON p.REPORTING_DATE >= @PROCESS_DATE
           AND p.REPORTING_DATE < DATEADD(day, 1, @PROCESS_DATE)
           AND LTRIM(RTRIM(CONVERT(varchar(100), p.ACCOUNT_ID))) =
               LTRIM(RTRIM(CONVERT(varchar(100), s.ACCOUNT_ID)))
        WHERE s.PROCESS_DATE >= @PROCESS_DATE
          AND s.PROCESS_DATE < DATEADD(day, 1, @PROCESS_DATE)
          AND p.ACCOUNT_ID IS NULL
    )
        THROW 52309, 'One or more source contracts have no matching PD row for POOL_NAME mapping.', 1;

    IF EXISTS
    (
        SELECT ACCOUNT_ID
        FROM #ExposureSource
        GROUP BY ACCOUNT_ID
        HAVING COUNT_BIG(*) > 1
    )
        THROW 52310, 'PD join produces duplicate rows per contract; verify uniqueness in basel.vw_PortfolioEL_IRB_PD.', 1;

    IF EXISTS
    (
        SELECT 1
        FROM #ExposureSource
        WHERE POOL_NAME IS NULL
           OR NULLIF(POOL_NAME, '') IS NULL
           OR LEN(POOL_ID) > 100
           OR LEN(POOL_NAME) > 100
           OR LEN(RATING_GRADE) > 50
           OR POOL_NAME NOT IN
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
        THROW 52311, 'PD source contains missing or unsupported pool attributes for Exposure classification.', 1;

    SELECT @SOURCE_ROW_COUNT = COUNT_BIG(*) FROM #ExposureSource;

    IF @SOURCE_ROW_COUNT <>
    (
        SELECT COUNT_BIG(*)
        FROM irb_stage.vw_ExposureSource
        WHERE PROCESS_DATE >= @PROCESS_DATE
          AND PROCESS_DATE < DATEADD(day, 1, @PROCESS_DATE)
    )
        THROW 52312, 'Exposure source and PD-mapped contract counts do not reconcile.', 1;

    BEGIN TRY
        BEGIN TRANSACTION;

        DELETE FROM irb_stage.Exposure
        WHERE RUN_ID = @RUN_ID;

        INSERT INTO irb_stage.Exposure
        (
            RUN_ID,
            PROCESS_DATE,
            EXPOSURE_ID,
            ACCOUNT_ID,
            CUSTOMER_ID,
            EXPOSURE_CLASS,
            IRB_APPROACH,
            POOL_ID,
            POOL_NAME,
            RATING_GRADE,
            OUTSTANDING_BALANCE,
            DEFAULT_FLAG,
            CURRENCY_CODE,
            SOURCE_SYSTEM,
            SOURCE_RECORD_ID
        )
        SELECT
            @RUN_ID,
            @PROCESS_DATE,
            s.ACCOUNT_ID,
            s.ACCOUNT_ID,
            s.CUSTOMER_ID,
            CASE
                WHEN s.POOL_NAME = 'RETAIL_LN_MORTGAGE' THEN 'HOME_MORTGAGE'
                WHEN s.POOL_NAME IN ('RETAIL_CARD', 'RETAIL_OVERDRAFT') THEN 'QRRE'
                WHEN s.POOL_NAME IN ('CORP_LARGE_LOAN', 'CORP_MEDIUM_LOAN', 'CORP_SMALL_LOAN') THEN 'CORPORATE'
                ELSE 'OTHER_RETAIL'
            END,
            NULL,
            s.POOL_ID,
            s.POOL_NAME,
            s.RATING_GRADE,
            s.OUTSTANDING_BALANCE,
            NULL,
            'VND',
            'DEFAULT',
            s.SOURCE_RECORD_ID
        FROM #ExposureSource AS s;

        SET @EXPOSURE_ROW_COUNT = @@ROWCOUNT;

        IF EXISTS
        (
            SELECT 1
            FROM irb_control.RunInputManifest
            WHERE RUN_ID = @RUN_ID
              AND INPUT_NAME = 'EXPOSURE'
        )
            UPDATE irb_control.RunInputManifest
            SET SOURCE_OBJECT = @SOURCE_OBJECT,
                SOURCE_SYSTEM = 'DEFAULT',
                ROW_COUNT = @EXPOSURE_ROW_COUNT,
                DISTINCT_EXPOSURE_COUNT = @EXPOSURE_ROW_COUNT,
                CONTENT_HASH = NULL,
                CAPTURED_AT = SYSUTCDATETIME()
            WHERE RUN_ID = @RUN_ID
              AND INPUT_NAME = 'EXPOSURE';
        ELSE
            INSERT INTO irb_control.RunInputManifest
            (
                RUN_ID,
                INPUT_NAME,
                SOURCE_OBJECT,
                SOURCE_SYSTEM,
                SOURCE_EXTRACT_ID,
                ROW_COUNT,
                DISTINCT_EXPOSURE_COUNT,
                CONTENT_HASH
            )
            VALUES
            (
                @RUN_ID,
                'EXPOSURE',
                @SOURCE_OBJECT,
                'DEFAULT',
                NULL,
                @EXPOSURE_ROW_COUNT,
                @EXPOSURE_ROW_COUNT,
                NULL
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
        @EXPOSURE_ROW_COUNT AS EXPOSURE_ROW_COUNT,
        @PD_SOURCE_OBJECT AS POOL_MAPPING_SOURCE;
END;
GO
