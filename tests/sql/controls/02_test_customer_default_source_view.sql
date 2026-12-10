SET NOCOUNT ON;

IF OBJECT_ID(N'irb_stage.vw_CustomerDefaultSource', N'V') IS NULL
    THROW 51020, 'Customer default source view is missing.', 1;

IF OBJECT_ID(N'irb_stage.usp_LoadCustomerDefault', N'P') IS NULL
    THROW 51021, 'Customer default loader is missing.', 1;

DECLARE @VIEW_DEFINITION nvarchar(max) =
    OBJECT_DEFINITION(OBJECT_ID(N'irb_stage.vw_CustomerDefaultSource'));

IF @VIEW_DEFINITION IS NULL
   OR @VIEW_DEFINITION NOT LIKE '%CURRENT_GB%'
   OR @VIEW_DEFINITION NOT LIKE '%DEFAULT_FLAG%'
   OR @VIEW_DEFINITION NOT LIKE '%WHERE CURRENT_GB IN (0, 1)%'
   OR @VIEW_DEFINITION LIKE '%DEFAULT_FLAG) IN (0, 1)%'
    THROW 51022, 'Customer default source view must filter CURRENT_GB to the 0/1 domain without filtering DEFAULT_FLAG.', 1;

DECLARE @LOADER_DEFINITION nvarchar(max) =
    OBJECT_DEFINITION(OBJECT_ID(N'irb_stage.usp_LoadCustomerDefault'));

IF @LOADER_DEFINITION IS NULL
   OR @LOADER_DEFINITION NOT LIKE '%vw_CustomerDefaultSource%'
    THROW 51023, 'Customer default loader must consume the filtered source view.', 1;

IF @LOADER_DEFINITION NOT LIKE '%RAW_SOURCE_ROW_COUNT%'
   OR @LOADER_DEFINITION NOT LIKE '%VALID_SOURCE_ROW_COUNT%'
   OR @LOADER_DEFINITION NOT LIKE '%52214%'
   OR @LOADER_DEFINITION NOT LIKE '%52215%'
   OR @LOADER_DEFINITION LIKE '%TRY_CONVERT(float, DEFAULT_FLAG) IN (0, 1)%'
    THROW 51024, 'Customer default loader must distinguish missing snapshots and validate the CURRENT_GB domain without restricting DEFAULT_FLAG to 0/1.', 1;

PRINT 'Customer default source diagnostic checks passed.';
