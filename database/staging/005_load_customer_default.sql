SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE irb_stage.usp_LoadCustomerDefault
    @RUN_ID bigint
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE
        @PROCESS_DATE date,
        @SOURCE_ROW_COUNT bigint,
        @CUSTOMER_COUNT bigint,
        @EXPOSURE_COUNT bigint,
        @UPDATED_EXPOSURE_COUNT bigint,
        @SOURCE_OBJECT nvarchar(256) = N'[DEFAULT].[dbo].[ODR_CUSTOMER_LEVEL_ECL]';

    IF @RUN_ID IS NULL
        THROW 52201, 'RUN_ID is required.', 1;

    SELECT @PROCESS_DATE = PROCESS_DATE
    FROM irb_control.EngineRun
    WHERE RUN_ID = @RUN_ID;

    IF @PROCESS_DATE IS NULL
        THROW 52202, 'RUN_ID does not exist or has no PROCESS_DATE.', 1;

    IF OBJECT_ID(N'irb_stage.CustomerDefault', N'U') IS NULL
        THROW 52203, 'CustomerDefault staging table is missing.', 1;

    IF OBJECT_ID(N'irb_stage.Exposure', N'U') IS NULL
        THROW 52204, 'Exposure staging table is missing.', 1;

    CREATE TABLE #CustomerDefaultSource
    (
        CUSTOMER_ID       varchar(100) NOT NULL,
        DEFAULT_FLAG_CURR bit NOT NULL,
        DEFAULT_FLAG_12M  bit NOT NULL
    );

    IF EXISTS
    (
        SELECT 1
        FROM [DEFAULT].[dbo].[ODR_CUSTOMER_LEVEL_ECL]
        WHERE PROCESS_DATE >= @PROCESS_DATE
          AND PROCESS_DATE < DATEADD(day, 1, @PROCESS_DATE)
          AND
          (
              CUSTOMER_ID IS NULL
              OR NULLIF(LTRIM(RTRIM(CONVERT(varchar(100), CUSTOMER_ID))), '') IS NULL
              OR LEN(CONVERT(varchar(max), CUSTOMER_ID)) > 100
              OR TRY_CONVERT(decimal(10,4), CURRENT_GB) IS NULL
              OR TRY_CONVERT(decimal(10,4), CURRENT_GB) NOT IN (0, 1)
              OR TRY_CONVERT(decimal(10,4), DEFAULT_FLAG) IS NULL
              OR TRY_CONVERT(decimal(10,4), DEFAULT_FLAG) NOT IN (0, 1)
          )
    )
        THROW 52205, 'Customer default source contains missing identifiers or flags outside the 0/1 domain.', 1;

    IF EXISTS
    (
        SELECT 1
        FROM [DEFAULT].[dbo].[ODR_CUSTOMER_LEVEL_ECL]
        WHERE PROCESS_DATE >= @PROCESS_DATE
          AND PROCESS_DATE < DATEADD(day, 1, @PROCESS_DATE)
        GROUP BY LTRIM(RTRIM(CONVERT(varchar(100), CUSTOMER_ID)))
        HAVING COUNT_BIG(*) > 1
    )
        THROW 52206, 'Customer default source contains duplicate PROCESS_DATE + CUSTOMER_ID rows.', 1;

    INSERT INTO #CustomerDefaultSource
    (
        CUSTOMER_ID,
        DEFAULT_FLAG_CURR,
        DEFAULT_FLAG_12M
    )
    SELECT
        LTRIM(RTRIM(CONVERT(varchar(100), CUSTOMER_ID))),
        CONVERT(bit, TRY_CONVERT(decimal(10,4), CURRENT_GB)),
        CONVERT(bit, TRY_CONVERT(decimal(10,4), DEFAULT_FLAG))
    FROM [DEFAULT].[dbo].[ODR_CUSTOMER_LEVEL_ECL]
    WHERE PROCESS_DATE >= @PROCESS_DATE
          AND PROCESS_DATE < DATEADD(day, 1, @PROCESS_DATE);

    SELECT
        @SOURCE_ROW_COUNT = COUNT_BIG(*),
        @CUSTOMER_COUNT = COUNT_BIG(DISTINCT CUSTOMER_ID)
    FROM #CustomerDefaultSource;

    IF @SOURCE_ROW_COUNT = 0
        THROW 52207, 'Customer default source has no rows for the EngineRun PROCESS_DATE.', 1;

    SELECT @EXPOSURE_COUNT = COUNT_BIG(*)
    FROM irb_stage.Exposure
    WHERE RUN_ID = @RUN_ID;

    IF @EXPOSURE_COUNT = 0
        THROW 52208, 'No staged exposures exist for the supplied RUN_ID.', 1;

    IF EXISTS
    (
        SELECT 1
        FROM irb_stage.Exposure
        WHERE RUN_ID = @RUN_ID
          AND PROCESS_DATE <> @PROCESS_DATE
    )
        THROW 52212, 'Staged Exposure PROCESS_DATE does not match EngineRun.', 1;


    IF EXISTS
    (
        SELECT 1
        FROM irb_stage.Exposure AS e
        LEFT JOIN #CustomerDefaultSource AS d
            ON d.CUSTOMER_ID = LTRIM(RTRIM(e.CUSTOMER_ID))
        WHERE e.RUN_ID = @RUN_ID
          AND
          (
              e.CUSTOMER_ID IS NULL
              OR d.CUSTOMER_ID IS NULL
          )
    )
        THROW 52209, 'One or more staged exposures have no matching customer default record.', 1;

    BEGIN TRY
        BEGIN TRANSACTION;

        DELETE FROM irb_stage.CustomerDefault
        WHERE RUN_ID = @RUN_ID;

        INSERT INTO irb_stage.CustomerDefault
        (
            RUN_ID,
            PROCESS_DATE,
            CUSTOMER_ID,
            DEFAULT_FLAG_CURR,
            DEFAULT_FLAG_12M,
            SOURCE_SYSTEM,
            SOURCE_OBJECT
        )
        SELECT
            @RUN_ID,
            @PROCESS_DATE,
            CUSTOMER_ID,
            DEFAULT_FLAG_CURR,
            DEFAULT_FLAG_12M,
            'DEFAULT',
            @SOURCE_OBJECT
        FROM #CustomerDefaultSource;

        UPDATE e
        SET e.DEFAULT_FLAG = d.DEFAULT_FLAG_CURR
        FROM irb_stage.Exposure AS e
        INNER JOIN irb_stage.CustomerDefault AS d
            ON d.RUN_ID = e.RUN_ID
           AND d.CUSTOMER_ID = e.CUSTOMER_ID
        WHERE e.RUN_ID = @RUN_ID;

        SET @UPDATED_EXPOSURE_COUNT = @@ROWCOUNT;

        IF @UPDATED_EXPOSURE_COUNT <> @EXPOSURE_COUNT
            THROW 52210, 'Exposure default mapping row count does not match the staged exposure count.', 1;

        IF EXISTS
        (
            SELECT 1
            FROM irb_stage.Exposure
            WHERE RUN_ID = @RUN_ID
              AND DEFAULT_FLAG IS NULL
        )
            THROW 52211, 'One or more staged exposures retain a NULL DEFAULT_FLAG after mapping.', 1;

        IF EXISTS
        (
            SELECT 1
            FROM irb_control.RunInputManifest
            WHERE RUN_ID = @RUN_ID
              AND INPUT_NAME = 'CUSTOMER_DEFAULT'
        )
        BEGIN
            UPDATE irb_control.RunInputManifest
            SET
                SOURCE_OBJECT = @SOURCE_OBJECT,
                SOURCE_SYSTEM = 'DEFAULT',
                ROW_COUNT = @SOURCE_ROW_COUNT,
                DISTINCT_EXPOSURE_COUNT = @EXPOSURE_COUNT,
                CONTENT_HASH = NULL,
                CAPTURED_AT = SYSUTCDATETIME()
            WHERE RUN_ID = @RUN_ID
              AND INPUT_NAME = 'CUSTOMER_DEFAULT';
        END
        ELSE
        BEGIN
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
                'CUSTOMER_DEFAULT',
                @SOURCE_OBJECT,
                'DEFAULT',
                NULL,
                @SOURCE_ROW_COUNT,
                @EXPOSURE_COUNT,
                NULL
            );
        END;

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
        @SOURCE_ROW_COUNT AS SOURCE_ROW_COUNT,
        @CUSTOMER_COUNT AS DISTINCT_CUSTOMER_COUNT,
        @EXPOSURE_COUNT AS EXPOSURE_COUNT,
        @UPDATED_EXPOSURE_COUNT AS UPDATED_EXPOSURE_COUNT;
END;
GO
