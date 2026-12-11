SET NOCOUNT ON;
SET XACT_ABORT ON;

IF OBJECT_ID(N'irb_stage.CustomerDefault', N'U') IS NULL
    THROW 52301, 'CustomerDefault staging table is missing.', 1;

IF OBJECT_ID(N'irb_stage.usp_LoadCustomerDefault', N'P') IS NULL
    THROW 52302, 'Customer default loader procedure is missing.', 1;

IF COL_LENGTH(N'irb_stage.CustomerDefault', N'DEFAULT_FLAG_CURR') IS NULL
    THROW 52303, 'DEFAULT_FLAG_CURR column is missing.', 1;

IF COL_LENGTH(N'irb_stage.CustomerDefault', N'DEFAULT_FLAG_12M') IS NOT NULL
    THROW 52307, 'DEFAULT_FLAG_12M must not be part of the CustomerDefault contract.', 1;

IF COL_LENGTH(N'irb_stage.Exposure', N'DEFAULT_FLAG') IS NULL
    THROW 52305, 'Exposure.DEFAULT_FLAG column is missing.', 1;

IF NOT EXISTS
(
    SELECT 1
    FROM sys.key_constraints
    WHERE parent_object_id = OBJECT_ID(N'irb_stage.CustomerDefault')
      AND name = N'PK_CustomerDefault'
)
    THROW 52306, 'CustomerDefault must enforce one row per RUN_ID + CUSTOMER_ID.', 1;

IF NOT EXISTS
(
    SELECT 1
    FROM sys.foreign_keys
    WHERE parent_object_id = OBJECT_ID(N'irb_stage.CustomerDefault')
      AND referenced_object_id = OBJECT_ID(N'irb_control.EngineRun')
)
    THROW 52308, 'CustomerDefault must reference EngineRun.', 1;

DECLARE @CUSTOMER_DEFAULT_LOADER_DEFINITION nvarchar(max) =
    OBJECT_DEFINITION(OBJECT_ID(N'irb_stage.usp_LoadCustomerDefault'));

IF @CUSTOMER_DEFAULT_LOADER_DEFINITION IS NULL
   OR @CUSTOMER_DEFAULT_LOADER_DEFINITION LIKE '%No staged exposures exist for the supplied RUN_ID%'
   OR @CUSTOMER_DEFAULT_LOADER_DEFINITION NOT LIKE '%@EXPOSURE_COUNT > 0%'
    THROW 52309, 'CustomerDefault loader must support loading the snapshot before Exposure exists.', 1;

PRINT 'PASS: customer default staging contract and load-before-exposure dependency are available.';
