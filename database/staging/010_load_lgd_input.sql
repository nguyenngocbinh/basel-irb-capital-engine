SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE irb_stage.usp_LoadLGDInput
    @RUN_ID bigint
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE
        @PROCESS_DATE date,
        @ROW_COUNT bigint,
        @PD_COUNT bigint,
        @SOURCE_OBJECT nvarchar(256) = N'basel.vw_PortfolioEL_IRB_LGD';

    IF @RUN_ID IS NULL
        THROW 52431, 'RUN_ID is required.', 1;

    SELECT @PROCESS_DATE = PROCESS_DATE
    FROM irb_control.EngineRun
    WHERE RUN_ID = @RUN_ID;

    IF @PROCESS_DATE IS NULL
        THROW 52432, 'RUN_ID does not exist or has no PROCESS_DATE.', 1;

    IF OBJECT_ID(N'basel.vw_PortfolioEL_IRB_LGD', N'V') IS NULL
        THROW 52433, 'LGD source view is missing.', 1;

    IF NOT EXISTS (SELECT 1 FROM irb_stage.PDInput WHERE RUN_ID = @RUN_ID)
        THROW 52434, 'PDInput is empty. Load PDInput before LGDInput.', 1;

    IF EXISTS
    (
        SELECT 1
        FROM basel.vw_PortfolioEL_IRB_LGD l
        INNER JOIN irb_stage.PDInput p
          ON p.RUN_ID = @RUN_ID
         AND p.ACCOUNT_ID = LTRIM(RTRIM(CONVERT(varchar(100), l.ACCOUNT_ID)))
        WHERE l.REPORTING_DATE >= @PROCESS_DATE
          AND l.REPORTING_DATE < DATEADD(day, 1, @PROCESS_DATE)
          AND
          (
              l.ACCOUNT_ID IS NULL
              OR NULLIF(LTRIM(RTRIM(CONVERT(varchar(100), l.ACCOUNT_ID))), '') IS NULL
              OR LEN(CONVERT(varchar(max), l.ACCOUNT_ID)) > 100
              OR LEN(CONVERT(varchar(max), l.MODEL_NAME)) > 100
              OR LEN(CONVERT(varchar(max), l.PREBIN)) > 100
              OR LEN(CONVERT(varchar(max), l.REBIN)) > 100
          )
    )
        THROW 52435, 'LGD source contains NULL account identifiers or values exceeding staging column lengths.', 1;

    SELECT
        LTRIM(RTRIM(CONVERT(varchar(100), l.ACCOUNT_ID))) AS ACCOUNT_ID,
        CONVERT(varchar(100), l.MODEL_NAME) AS MODEL_NAME,
        CONVERT(varchar(100), l.PREBIN) AS PREBIN,
        CONVERT(varchar(100), l.REBIN) AS REBIN,
        TRY_CONVERT(decimal(19,12), l.LGD_BE) AS LGD_BE,
        TRY_CONVERT(decimal(19,12), l.LGD_DT) AS LGD_DT
    INTO #LGDSource
    FROM basel.vw_PortfolioEL_IRB_LGD l
    INNER JOIN irb_stage.PDInput p
      ON p.RUN_ID = @RUN_ID
     AND p.ACCOUNT_ID = LTRIM(RTRIM(CONVERT(varchar(100), l.ACCOUNT_ID)))
    WHERE l.REPORTING_DATE >= @PROCESS_DATE
      AND l.REPORTING_DATE < DATEADD(day, 1, @PROCESS_DATE);

    IF EXISTS
    (
        SELECT ACCOUNT_ID
        FROM #LGDSource
        GROUP BY ACCOUNT_ID
        HAVING ACCOUNT_ID IS NULL OR COUNT_BIG(*) > 1
    )
        THROW 52436, 'LGD source contains NULL or duplicate ACCOUNT_ID values.', 1;

    IF EXISTS
    (
        SELECT 1
        FROM #LGDSource
        WHERE LGD_BE IS NULL OR LGD_DT IS NULL
           OR LGD_BE < 0 OR LGD_BE > 1.05
           OR LGD_DT < 0 OR LGD_DT > 1.05
    )
        THROW 52437, 'LGD source contains missing or invalid LGD values; valid range is [0, 1.05].', 1;

    SELECT @PD_COUNT = COUNT_BIG(*) FROM irb_stage.PDInput WHERE RUN_ID=@RUN_ID;

    SELECT @ROW_COUNT = COUNT_BIG(*) FROM #LGDSource;

    BEGIN TRY
        BEGIN TRANSACTION;

        DELETE FROM irb_stage.LGDInput WHERE RUN_ID=@RUN_ID;

        INSERT INTO irb_stage.LGDInput
        (
            RUN_ID, PROCESS_DATE, EXPOSURE_ID, ACCOUNT_ID, CUSTOMER_ID,
            MODEL_NAME, PREBIN, REBIN, LGD_BE, LGD_DT, SOURCE_SYSTEM, SOURCE_RECORD_ID
        )
        SELECT
            @RUN_ID, @PROCESS_DATE, p.EXPOSURE_ID,
            l.ACCOUNT_ID, p.CUSTOMER_ID,
            l.MODEL_NAME, l.PREBIN, l.REBIN, l.LGD_BE, l.LGD_DT,
            'PORTFOLIO_EL', l.ACCOUNT_ID
        FROM #LGDSource l
        INNER JOIN irb_stage.PDInput p
          ON p.RUN_ID=@RUN_ID AND p.ACCOUNT_ID=l.ACCOUNT_ID;

        IF EXISTS (SELECT 1 FROM irb_control.RunInputManifest WHERE RUN_ID=@RUN_ID AND INPUT_NAME='LGD_INPUT')
            UPDATE irb_control.RunInputManifest
            SET SOURCE_OBJECT=@SOURCE_OBJECT, SOURCE_SYSTEM='PORTFOLIO_EL',
                ROW_COUNT=@ROW_COUNT, DISTINCT_EXPOSURE_COUNT=@ROW_COUNT,
                CONTENT_HASH=NULL, CAPTURED_AT=SYSUTCDATETIME()
            WHERE RUN_ID=@RUN_ID AND INPUT_NAME='LGD_INPUT';
        ELSE
            INSERT INTO irb_control.RunInputManifest
            (RUN_ID,INPUT_NAME,SOURCE_OBJECT,SOURCE_SYSTEM,SOURCE_EXTRACT_ID,ROW_COUNT,DISTINCT_EXPOSURE_COUNT,CONTENT_HASH)
            VALUES (@RUN_ID,'LGD_INPUT',@SOURCE_OBJECT,'PORTFOLIO_EL',NULL,@ROW_COUNT,@ROW_COUNT,NULL);

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;

    SELECT
        @RUN_ID AS RUN_ID,
        @PROCESS_DATE AS PROCESS_DATE,
        @PD_COUNT AS PD_ROW_COUNT,
        @ROW_COUNT AS LGD_LOADED_COUNT,
        @PD_COUNT - (SELECT COUNT_BIG(*) FROM irb_stage.LGDInput WHERE RUN_ID=@RUN_ID AND EXPOSURE_ID IN (SELECT EXPOSURE_ID FROM irb_stage.PDInput WHERE RUN_ID=@RUN_ID)) AS LGD_MISSING_COUNT;
END;
GO
