SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE irb_stage.usp_LoadPDInput
    @RUN_ID bigint
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE
        @PROCESS_DATE date,
        @ROW_COUNT bigint,
        @SOURCE_OBJECT nvarchar(256) = N'basel.vw_PortfolioEL_IRB_PD';

    IF @RUN_ID IS NULL
        THROW 52401, 'RUN_ID is required.', 1;

    SELECT @PROCESS_DATE = PROCESS_DATE
    FROM irb_control.EngineRun
    WHERE RUN_ID = @RUN_ID;

    IF @PROCESS_DATE IS NULL
        THROW 52402, 'RUN_ID does not exist or has no PROCESS_DATE.', 1;

    IF OBJECT_ID(N'basel.vw_PortfolioEL_IRB_PD', N'V') IS NULL
        THROW 52403, 'PD source view is missing.', 1;

    IF NOT EXISTS (SELECT 1 FROM irb_stage.Exposure WHERE RUN_ID = @RUN_ID)
        THROW 52405, 'No staged exposures exist for the supplied RUN_ID. Load Exposure from PD population first.', 1;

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
      AND REPORTING_DATE < DATEADD(day, 1, @PROCESS_DATE)
      AND ISNULL(MODUL, '') <> 'lc_bl';

    IF NOT EXISTS (SELECT 1 FROM #PDSource)
        THROW 52408, 'PD source has no rows for the EngineRun PROCESS_DATE.', 1;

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
        SELECT 1
        FROM #PDSource
        WHERE CUSTOMER_ID IS NULL
           OR NULLIF(LTRIM(RTRIM(CUSTOMER_ID)), '') IS NULL
           OR NULLIF(POOL_NAME, '') IS NULL
           OR PD_TTC IS NULL OR PD_TTC < 0 OR PD_TTC > 1
    )
        THROW 52412, 'PD source contains missing required attributes or PD outside [0, 1].', 1;

    IF EXISTS
    (
        SELECT 1
        FROM #PDSource
        WHERE POOL_NAME NOT IN
        (
            'RETAIL_LN_MORTGAGE','RETAIL_LN_AUTO','RETAIL_LN_CONS_SEC',
            'RETAIL_LN_CONS_UNSEC','RETAIL_LN_OTHERS','RETAIL_CARD',
            'RETAIL_OVERDRAFT','CORP_LARGE_LOAN','CORP_MEDIUM_LOAN',
            'CORP_SMALL_LOAN'
        )
    )
        THROW 52423, 'PD source contains a POOL_NAME without an approved staging classification.', 1;

    IF EXISTS
    (
        SELECT 1
        FROM #PDSource AS p
        LEFT JOIN irb_stage.Exposure AS e
          ON e.RUN_ID = @RUN_ID
         AND LTRIM(RTRIM(e.ACCOUNT_ID)) = p.ACCOUNT_ID
        WHERE e.EXPOSURE_ID IS NULL
    )
    OR EXISTS
    (
        SELECT 1
        FROM irb_stage.Exposure AS e
        LEFT JOIN #PDSource AS p
          ON p.ACCOUNT_ID = LTRIM(RTRIM(e.ACCOUNT_ID))
        WHERE e.RUN_ID = @RUN_ID AND p.ACCOUNT_ID IS NULL
    )
        THROW 52415, 'PD source and staged Exposure account sets do not match.', 1;

    IF EXISTS
    (
        SELECT 1
        FROM #PDSource p
        JOIN irb_stage.Exposure e
          ON e.RUN_ID = @RUN_ID AND e.ACCOUNT_ID = p.ACCOUNT_ID
        WHERE e.CUSTOMER_ID <> p.CUSTOMER_ID
           OR e.POOL_NAME <> p.POOL_NAME
    )
        THROW 52419, 'PD source CUSTOMER_ID or POOL_NAME does not match staged Exposure.', 1;

    SELECT @ROW_COUNT = COUNT_BIG(*) FROM #PDSource;

    BEGIN TRY
        BEGIN TRANSACTION;

        DELETE FROM irb_stage.PDInput WHERE RUN_ID = @RUN_ID;

        INSERT INTO irb_stage.PDInput
        (
            RUN_ID, PROCESS_DATE, EXPOSURE_ID, ACCOUNT_ID, CUSTOMER_ID,
            RATING_GRADE, MODEL_TYPE, POOL_ID, POOL_NAME, BUCKET, BUCKET_DESC,
            PD_TTC, PD_ASSIGNMENT_LEVEL, SOURCE_SYSTEM, SOURCE_RECORD_ID
        )
        SELECT
            @RUN_ID, @PROCESS_DATE, e.EXPOSURE_ID, p.ACCOUNT_ID, p.CUSTOMER_ID,
            p.RATING_GRADE, p.MODEL_TYPE, p.POOL_ID, p.POOL_NAME, p.BUCKET,
            p.BUCKET_DESC, p.PD_TTC, NULL, 'PORTFOLIO_EL', p.ACCOUNT_ID
        FROM #PDSource p
        JOIN irb_stage.Exposure e
          ON e.RUN_ID = @RUN_ID AND LTRIM(RTRIM(e.ACCOUNT_ID)) = p.ACCOUNT_ID;

        IF EXISTS (SELECT 1 FROM irb_control.RunInputManifest WHERE RUN_ID=@RUN_ID AND INPUT_NAME='PD_INPUT')
            UPDATE irb_control.RunInputManifest
            SET SOURCE_OBJECT=@SOURCE_OBJECT, SOURCE_SYSTEM='PORTFOLIO_EL',
                ROW_COUNT=@ROW_COUNT, DISTINCT_EXPOSURE_COUNT=@ROW_COUNT,
                CONTENT_HASH=NULL, CAPTURED_AT=SYSUTCDATETIME()
            WHERE RUN_ID=@RUN_ID AND INPUT_NAME='PD_INPUT';
        ELSE
            INSERT INTO irb_control.RunInputManifest
            (RUN_ID,INPUT_NAME,SOURCE_OBJECT,SOURCE_SYSTEM,SOURCE_EXTRACT_ID,ROW_COUNT,DISTINCT_EXPOSURE_COUNT,CONTENT_HASH)
            VALUES (@RUN_ID,'PD_INPUT',@SOURCE_OBJECT,'PORTFOLIO_EL',NULL,@ROW_COUNT,@ROW_COUNT,NULL);

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;

    SELECT @RUN_ID AS RUN_ID, @PROCESS_DATE AS PROCESS_DATE, @ROW_COUNT AS PD_ROW_COUNT;
END;
GO
