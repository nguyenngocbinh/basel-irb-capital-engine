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
   OR @VIEW_DEFINITION NOT LIKE '%IN (0, 1)%'
    THROW 51022, 'Customer default source view does not enforce the 0/1 flag domain.', 1;

DECLARE @LOADER_DEFINITION nvarchar(max) =
    OBJECT_DEFINITION(OBJECT_ID(N'irb_stage.usp_LoadCustomerDefault'));

IF @LOADER_DEFINITION IS NULL
   OR @LOADER_DEFINITION NOT LIKE '%vw_CustomerDefaultSource%'
   OR @LOADER_DEFINITION LIKE '%FROM [DEFAULT].[dbo].[ODR_CUSTOMER_LEVEL_ECL]%'
    THROW 51023, 'Customer default loader must consume the filtered source view.', 1;

PRINT 'Customer default source view contract checks passed.';
