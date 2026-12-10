SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE irb_control.usp_RegisterRunParameterManifests
    @RUN_ID bigint
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE
        @PROCESS_DATE date,
        @PARAMETER_VERSION varchar(30),
        @PD_FLOOR_COUNT_BIG bigint,
        @PD_FLOOR_COUNT int,
        @CCF_MAPPING_COUNT_BIG bigint,
        @CCF_MAPPING_COUNT int,
        @OFF_BALANCE_COUNT bigint,
        @OFF_BALANCE_DISTINCT_ACCOUNT_COUNT bigint,
        @MANIFEST_OFF_BALANCE_COUNT bigint,
        @MANIFEST_OFF_BALANCE_DISTINCT_ACCOUNT_COUNT bigint,
        @EXISTING_PARAMETER_VERSION varchar(30),
        @EXISTING_APPROVAL_STATUS varchar(20),
        @EXISTING_EFFECTIVE_DATE date,
        @EXISTING_PARAMETER_COUNT int;

    IF @RUN_ID IS NULL
        THROW 52801, 'RUN_ID is required.', 1;

    IF OBJECT_ID(N'irb_control.EngineRun', N'U') IS NULL
       OR OBJECT_ID(N'irb_control.RunParameterManifest', N'U') IS NULL
       OR OBJECT_ID(N'irb_control.RunInputManifest', N'U') IS NULL
       OR OBJECT_ID(N'irb_param.PDFloor', N'U') IS NULL
       OR OBJECT_ID(N'irb_param.CCFMapping', N'U') IS NULL
       OR OBJECT_ID(N'irb_stage.OffBalanceInput', N'U') IS NULL
        THROW 52802, 'One or more required run, manifest or parameter objects are missing.', 1;

    BEGIN TRY
        BEGIN TRANSACTION;

        SELECT
            @PROCESS_DATE = PROCESS_DATE,
            @PARAMETER_VERSION = PARAMETER_VERSION
        FROM irb_control.EngineRun WITH (UPDLOCK, HOLDLOCK)
        WHERE RUN_ID = @RUN_ID;

        IF @PROCESS_DATE IS NULL
            THROW 52803, 'RUN_ID does not exist.', 1;

        IF NULLIF(LTRIM(RTRIM(@PARAMETER_VERSION)), '') IS NULL
            THROW 52804, 'EngineRun.PARAMETER_VERSION is required.', 1;

        SELECT
            @PD_FLOOR_COUNT_BIG = COUNT_BIG(*)
        FROM irb_param.PDFloor WITH (UPDLOCK, HOLDLOCK)
        WHERE PARAMETER_VERSION = @PARAMETER_VERSION
          AND EFFECTIVE_FROM <= @PROCESS_DATE
          AND (EFFECTIVE_TO IS NULL OR EFFECTIVE_TO >= @PROCESS_DATE)
          AND APPROVAL_STATUS = 'APPROVED';

        IF @PD_FLOOR_COUNT_BIG = 0
            THROW 52805, 'No approved PD_FLOOR parameters are effective for this run.', 1;

        IF @PD_FLOOR_COUNT_BIG > 2147483647
            THROW 52806, 'PD_FLOOR parameter count exceeds the manifest INT capacity.', 1;

        IF EXISTS
        (
            SELECT 1
            FROM irb_param.PDFloor
            WHERE PARAMETER_VERSION = @PARAMETER_VERSION
              AND EFFECTIVE_FROM <= @PROCESS_DATE
              AND (EFFECTIVE_TO IS NULL OR EFFECTIVE_TO >= @PROCESS_DATE)
              AND APPROVAL_STATUS = 'APPROVED'
            GROUP BY EXPOSURE_CLASS, EXPOSURE_SUBCLASS
            HAVING COUNT_BIG(*) > 1
        )
            THROW 52807, 'Multiple approved PD_FLOOR rows overlap for the same exposure class and pool.', 1;

        SET @PD_FLOOR_COUNT = CONVERT(int, @PD_FLOOR_COUNT_BIG);

        SELECT
            @OFF_BALANCE_COUNT = COUNT_BIG(*),
            @OFF_BALANCE_DISTINCT_ACCOUNT_COUNT = COUNT_BIG(DISTINCT LTRIM(RTRIM(ACCOUNT_ID)))
        FROM irb_stage.OffBalanceInput WITH (UPDLOCK, HOLDLOCK)
        WHERE RUN_ID = @RUN_ID;

        SELECT
            @MANIFEST_OFF_BALANCE_COUNT = ROW_COUNT,
            @MANIFEST_OFF_BALANCE_DISTINCT_ACCOUNT_COUNT = DISTINCT_EXPOSURE_COUNT
        FROM irb_control.RunInputManifest WITH (UPDLOCK, HOLDLOCK)
        WHERE RUN_ID = @RUN_ID
          AND INPUT_NAME = 'OFF_BALANCE_INPUT';

        IF EXISTS
        (
            SELECT 1
            FROM irb_stage.OffBalanceInput
            WHERE RUN_ID = @RUN_ID
              AND
              (
                  PROCESS_DATE <> @PROCESS_DATE
                  OR PARAMETER_VERSION <> @PARAMETER_VERSION
              )
        )
            THROW 52815, 'Off-balance records do not match the run PROCESS_DATE and PARAMETER_VERSION.', 1;

        IF @MANIFEST_OFF_BALANCE_COUNT IS NULL
           OR @MANIFEST_OFF_BALANCE_COUNT <> @OFF_BALANCE_COUNT
           OR @MANIFEST_OFF_BALANCE_DISTINCT_ACCOUNT_COUNT IS NULL
           OR @MANIFEST_OFF_BALANCE_DISTINCT_ACCOUNT_COUNT <> @OFF_BALANCE_DISTINCT_ACCOUNT_COUNT
            THROW 52808, 'OFF_BALANCE_INPUT manifest is missing or its row/account counts do not reconcile to the run snapshot.', 1;

        IF @OFF_BALANCE_COUNT = 0
           AND EXISTS
           (
               SELECT 1
               FROM irb_control.RunParameterManifest WITH (UPDLOCK, HOLDLOCK)
               WHERE RUN_ID = @RUN_ID
                 AND PARAMETER_TYPE = 'CCF_MAPPING'
           )
            THROW 52814, 'An existing CCF_MAPPING manifest cannot be retained when the off-balance snapshot is empty; create a new RUN_ID for a changed snapshot.', 1;

        IF @OFF_BALANCE_COUNT > 0
        BEGIN
            SELECT
                @CCF_MAPPING_COUNT_BIG = COUNT_BIG(*)
            FROM irb_param.CCFMapping WITH (UPDLOCK, HOLDLOCK)
            WHERE PARAMETER_VERSION = @PARAMETER_VERSION
              AND APPROVAL_STATUS = 'APPROVED';

            IF @CCF_MAPPING_COUNT_BIG = 0
                THROW 52809, 'Approved CCF_MAPPING parameters are required when the run contains off-balance records.', 1;

            IF @CCF_MAPPING_COUNT_BIG > 2147483647
                THROW 52810, 'CCF_MAPPING parameter count exceeds the manifest INT capacity.', 1;

            SET @CCF_MAPPING_COUNT = CONVERT(int, @CCF_MAPPING_COUNT_BIG);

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
                      OR o.PARAMETER_VERSION <> @PARAMETER_VERSION
                  )
            )
                THROW 52811, 'Off-balance records do not match exactly one approved CCF mapping for the run parameter version.', 1;
        END;

        SELECT
            @EXISTING_PARAMETER_VERSION = PARAMETER_VERSION,
            @EXISTING_APPROVAL_STATUS = APPROVAL_STATUS,
            @EXISTING_EFFECTIVE_DATE = EFFECTIVE_DATE,
            @EXISTING_PARAMETER_COUNT = PARAMETER_COUNT
        FROM irb_control.RunParameterManifest WITH (UPDLOCK, HOLDLOCK)
        WHERE RUN_ID = @RUN_ID
          AND PARAMETER_TYPE = 'PD_FLOOR';

        IF @EXISTING_PARAMETER_VERSION IS NOT NULL
        BEGIN
            IF @EXISTING_PARAMETER_VERSION <> @PARAMETER_VERSION
               OR @EXISTING_APPROVAL_STATUS <> 'APPROVED'
               OR @EXISTING_EFFECTIVE_DATE <> @PROCESS_DATE
               OR @EXISTING_PARAMETER_COUNT <> @PD_FLOOR_COUNT
                THROW 52812, 'Existing PD_FLOOR manifest is immutable and does not match the current approved parameter snapshot.', 1;
        END
        ELSE
        BEGIN
            INSERT INTO irb_control.RunParameterManifest
            (
                RUN_ID,
                PARAMETER_TYPE,
                PARAMETER_VERSION,
                APPROVAL_STATUS,
                EFFECTIVE_DATE,
                PARAMETER_COUNT
            )
            VALUES
            (
                @RUN_ID,
                'PD_FLOOR',
                @PARAMETER_VERSION,
                'APPROVED',
                @PROCESS_DATE,
                @PD_FLOOR_COUNT
            );
        END;

        IF @OFF_BALANCE_COUNT > 0
        BEGIN
            SET @EXISTING_PARAMETER_VERSION = NULL;
            SET @EXISTING_APPROVAL_STATUS = NULL;
            SET @EXISTING_EFFECTIVE_DATE = NULL;
            SET @EXISTING_PARAMETER_COUNT = NULL;

            SELECT
                @EXISTING_PARAMETER_VERSION = PARAMETER_VERSION,
                @EXISTING_APPROVAL_STATUS = APPROVAL_STATUS,
                @EXISTING_EFFECTIVE_DATE = EFFECTIVE_DATE,
                @EXISTING_PARAMETER_COUNT = PARAMETER_COUNT
            FROM irb_control.RunParameterManifest WITH (UPDLOCK, HOLDLOCK)
            WHERE RUN_ID = @RUN_ID
              AND PARAMETER_TYPE = 'CCF_MAPPING';

            IF @EXISTING_PARAMETER_VERSION IS NOT NULL
            BEGIN
                IF @EXISTING_PARAMETER_VERSION <> @PARAMETER_VERSION
                   OR @EXISTING_APPROVAL_STATUS <> 'APPROVED'
                   OR @EXISTING_EFFECTIVE_DATE <> @PROCESS_DATE
                   OR @EXISTING_PARAMETER_COUNT <> @CCF_MAPPING_COUNT
                    THROW 52813, 'Existing CCF_MAPPING manifest is immutable and does not match the current approved parameter snapshot.', 1;
            END
            ELSE
            BEGIN
                INSERT INTO irb_control.RunParameterManifest
                (
                    RUN_ID,
                    PARAMETER_TYPE,
                    PARAMETER_VERSION,
                    APPROVAL_STATUS,
                    EFFECTIVE_DATE,
                    PARAMETER_COUNT
                )
                VALUES
                (
                    @RUN_ID,
                    'CCF_MAPPING',
                    @PARAMETER_VERSION,
                    'APPROVED',
                    @PROCESS_DATE,
                    @CCF_MAPPING_COUNT
                );
            END;
        END;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0
            ROLLBACK TRANSACTION;

        THROW;
    END CATCH;

    SELECT
        RUN_ID,
        PARAMETER_TYPE,
        PARAMETER_VERSION,
        APPROVAL_STATUS,
        EFFECTIVE_DATE,
        PARAMETER_COUNT,
        CAPTURED_AT
    FROM irb_control.RunParameterManifest
    WHERE RUN_ID = @RUN_ID
      AND PARAMETER_TYPE IN ('PD_FLOOR', 'CCF_MAPPING')
    ORDER BY PARAMETER_TYPE;
END;
GO
