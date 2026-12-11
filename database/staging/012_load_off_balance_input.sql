SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE irb_stage.usp_LoadOffBalanceInput
    @RUN_ID bigint
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE
        @PROCESS_DATE date,
        @PARAMETER_VERSION varchar(30),
        @ROW_COUNT bigint,
        @ACCOUNT_COUNT bigint,
        @SOURCE_OBJECT nvarchar(256) = N'irb_stage.vw_ExposureSource (MODUL = lc_bl; excluded PRODUCT_CODE: B400, BAZZ)';

    IF @RUN_ID IS NULL
        THROW 52501, 'RUN_ID is required.', 1;

    SELECT
        @PROCESS_DATE = PROCESS_DATE,
        @PARAMETER_VERSION = PARAMETER_VERSION
    FROM irb_control.EngineRun
    WHERE RUN_ID = @RUN_ID;

    IF @PROCESS_DATE IS NULL
        THROW 52502, 'RUN_ID does not exist or has no PROCESS_DATE.', 1;

    IF NULLIF(LTRIM(RTRIM(@PARAMETER_VERSION)), '') IS NULL
        THROW 52503, 'EngineRun.PARAMETER_VERSION is required.', 1;

    IF OBJECT_ID(N'irb_stage.vw_ExposureSource', N'V') IS NULL
       OR OBJECT_ID(N'irb_stage.OffBalanceInput', N'U') IS NULL
       OR OBJECT_ID(N'irb_param.CCFMapping', N'U') IS NULL
       OR OBJECT_ID(N'irb_stage.Exposure', N'U') IS NULL
       OR OBJECT_ID(N'irb_control.RunInputManifest', N'U') IS NULL
        THROW 52504, 'One or more required off-balance objects are missing.', 1;

    IF EXISTS
    (
        SELECT 1
        FROM irb_stage.vw_ExposureSource
        WHERE PROCESS_DATE >= @PROCESS_DATE
          AND PROCESS_DATE < DATEADD(day, 1, @PROCESS_DATE)
          AND MODUL = 'lc_bl'
          AND (PRODUCT_CODE IS NULL OR UPPER(LTRIM(RTRIM(CONVERT(varchar(20), PRODUCT_CODE)))) NOT IN ('B400', 'BAZZ'))
          AND
          (
              NULLIF(LTRIM(RTRIM(CONVERT(varchar(100), ACCOUNT_ID))), '') IS NULL
              OR LEN(CONVERT(varchar(max), ACCOUNT_ID)) > 100
              OR NULLIF(LTRIM(RTRIM(CONVERT(varchar(100), CUSTOMER_ID))), '') IS NULL
              OR TRY_CONVERT(decimal(19,4), OS_AMOUNT) IS NULL
              OR TRY_CONVERT(decimal(19,4), OS_AMOUNT) < 0
              OR NULLIF(LTRIM(RTRIM(CONVERT(varchar(20), PRODUCT_CODE))), '') IS NULL
          )
    )
        THROW 52505, 'LC_BL source contains missing account/customer/product code or invalid/negative nominal OS_AMOUNT.', 1;

    IF EXISTS
    (
        SELECT LTRIM(RTRIM(CONVERT(varchar(100), ACCOUNT_ID)))
        FROM irb_stage.vw_ExposureSource
        WHERE PROCESS_DATE >= @PROCESS_DATE
          AND PROCESS_DATE < DATEADD(day, 1, @PROCESS_DATE)
          AND MODUL = 'lc_bl'
          AND (PRODUCT_CODE IS NULL OR UPPER(LTRIM(RTRIM(CONVERT(varchar(20), PRODUCT_CODE)))) NOT IN ('B400', 'BAZZ'))
        GROUP BY LTRIM(RTRIM(CONVERT(varchar(100), ACCOUNT_ID)))
        HAVING COUNT_BIG(*) > 1
    )
        THROW 52506, 'LC_BL source contains duplicate PROCESS_DATE + ACCOUNT_ID rows; SOURCE_RECORD_ID requires a contract-level key.', 1;

    SELECT
        LTRIM(RTRIM(CONVERT(varchar(100), s.ACCOUNT_ID))) AS ACCOUNT_ID,
        LTRIM(RTRIM(CONVERT(varchar(100), s.CUSTOMER_ID))) AS CUSTOMER_ID,
        LTRIM(RTRIM(CONVERT(varchar(20), s.PRODUCT_CODE))) AS PRODUCT_CODE,
        TRY_CONVERT(decimal(19,4), s.OS_AMOUNT) AS NOMINAL_AMOUNT,
        c.PRODUCT_TYPE,
        c.CCF,
        CONVERT(decimal(19,4), ROUND(TRY_CONVERT(decimal(19,4), s.OS_AMOUNT) * c.CCF, 4)) AS CREDIT_EQUIVALENT_AMOUNT
    INTO #OffBalanceSource
    FROM irb_stage.vw_ExposureSource AS s
    INNER JOIN irb_param.CCFMapping AS c
        ON c.PARAMETER_VERSION = @PARAMETER_VERSION
       AND c.PRODUCT_CODE = LTRIM(RTRIM(CONVERT(varchar(20), s.PRODUCT_CODE)))
       AND c.APPROVAL_STATUS = 'APPROVED'
    WHERE s.PROCESS_DATE >= @PROCESS_DATE
      AND s.PROCESS_DATE < DATEADD(day, 1, @PROCESS_DATE)
      AND s.MODUL = 'lc_bl'
      AND (s.PRODUCT_CODE IS NULL OR UPPER(LTRIM(RTRIM(CONVERT(varchar(20), s.PRODUCT_CODE)))) NOT IN ('B400', 'BAZZ'));

    IF (SELECT COUNT_BIG(*) FROM #OffBalanceSource) <>
       (
           SELECT COUNT_BIG(*)
           FROM irb_stage.vw_ExposureSource
           WHERE PROCESS_DATE >= @PROCESS_DATE
             AND PROCESS_DATE < DATEADD(day, 1, @PROCESS_DATE)
             AND MODUL = 'lc_bl'
          AND (PRODUCT_CODE IS NULL OR UPPER(LTRIM(RTRIM(CONVERT(varchar(20), PRODUCT_CODE)))) NOT IN ('B400', 'BAZZ'))
       )
        THROW 52508, 'Every eligible LC_BL PRODUCT_CODE must match exactly one approved CCF mapping for the run parameter version.', 1;

    IF EXISTS
    (
        SELECT ACCOUNT_ID
        FROM #OffBalanceSource
        GROUP BY ACCOUNT_ID
        HAVING COUNT_BIG(*) > 1
    )
        THROW 52509, 'Approved CCF mapping produces multiple off-balance rows for one ACCOUNT_ID.', 1;

    IF EXISTS
    (
        SELECT 1
        FROM #OffBalanceSource AS s
        LEFT JOIN irb_stage.Exposure AS e
            ON e.RUN_ID = @RUN_ID
           AND LTRIM(RTRIM(e.ACCOUNT_ID)) = s.ACCOUNT_ID
        WHERE e.EXPOSURE_ID IS NULL
           OR (e.CUSTOMER_ID IS NOT NULL AND e.CUSTOMER_ID <> s.CUSTOMER_ID)
    )
        THROW 52510, 'LC_BL account/customer does not map to an on-balance Exposure in the same run.', 1;

    SELECT
        @ROW_COUNT = COUNT_BIG(*),
        @ACCOUNT_COUNT = COUNT_BIG(DISTINCT ACCOUNT_ID)
    FROM #OffBalanceSource;

    BEGIN TRY
        BEGIN TRANSACTION;

        DELETE FROM irb_stage.OffBalanceInput
        WHERE RUN_ID = @RUN_ID;

        INSERT INTO irb_stage.OffBalanceInput
        (
            RUN_ID,
            PROCESS_DATE,
            SOURCE_RECORD_ID,
            ACCOUNT_ID,
            CUSTOMER_ID,
            PRODUCT_TYPE,
            PRODUCT_CODE,
            NOMINAL_AMOUNT,
            CCF,
            CREDIT_EQUIVALENT_AMOUNT,
            CURRENCY_CODE,
            PARAMETER_VERSION,
            SOURCE_SYSTEM
        )
        SELECT
            @RUN_ID,
            @PROCESS_DATE,
            s.ACCOUNT_ID,
            s.ACCOUNT_ID,
            s.CUSTOMER_ID,
            s.PRODUCT_TYPE,
            s.PRODUCT_CODE,
            s.NOMINAL_AMOUNT,
            s.CCF,
            s.CREDIT_EQUIVALENT_AMOUNT,
            'VND',
            @PARAMETER_VERSION,
            'PORTFOLIO_EL'
        FROM #OffBalanceSource AS s;

        IF EXISTS
        (
            SELECT 1
            FROM irb_control.RunInputManifest
            WHERE RUN_ID = @RUN_ID
              AND INPUT_NAME = 'OFF_BALANCE_INPUT'
        )
            UPDATE irb_control.RunInputManifest
            SET SOURCE_OBJECT = @SOURCE_OBJECT,
                SOURCE_SYSTEM = 'PORTFOLIO_EL',
                ROW_COUNT = @ROW_COUNT,
                DISTINCT_EXPOSURE_COUNT = @ACCOUNT_COUNT,
                CONTENT_HASH = NULL,
                CAPTURED_AT = SYSUTCDATETIME()
            WHERE RUN_ID = @RUN_ID
              AND INPUT_NAME = 'OFF_BALANCE_INPUT';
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
                'OFF_BALANCE_INPUT',
                @SOURCE_OBJECT,
                'PORTFOLIO_EL',
                NULL,
                @ROW_COUNT,
                @ACCOUNT_COUNT,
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
        @ROW_COUNT AS OFF_BALANCE_ROW_COUNT,
        @ACCOUNT_COUNT AS DISTINCT_ACCOUNT_COUNT,
        @SOURCE_OBJECT AS SOURCE_OBJECT;
END;
GO
