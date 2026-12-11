SET NOCOUNT ON;
SET XACT_ABORT ON;

IF OBJECT_ID(N'irb_stage.Exposure', N'U') IS NULL
    THROW 52351, 'Exposure staging table is missing.', 1;

IF OBJECT_ID(N'irb_stage.vw_ExposureSource', N'V') IS NULL
    THROW 52352, 'Exposure source view is missing.', 1;

IF OBJECT_ID(N'irb_stage.usp_LoadExposure', N'P') IS NULL
    THROW 52353, 'Exposure loader procedure is missing.', 1;

IF COL_LENGTH(N'irb_stage.Exposure', N'OUTSTANDING_BALANCE') IS NULL
    THROW 52354, 'Exposure.OUTSTANDING_BALANCE column is missing.', 1;

IF NOT EXISTS
(
    SELECT 1
    FROM sys.sql_modules
    WHERE object_id = OBJECT_ID(N'irb_stage.usp_LoadExposure')
      AND definition LIKE '%vw_ExposureSource%'
)
    THROW 52355, 'Exposure loader must use the PD-derived Exposure source view.', 1;

IF NOT EXISTS
(
    SELECT 1
    FROM sys.sql_modules
    WHERE object_id = OBJECT_ID(N'irb_stage.usp_LoadExposure')
      AND definition LIKE '%''VND''%'
)
    THROW 52356, 'Exposure loader must assign VND currency to source balances.', 1;

IF NOT EXISTS
(
    SELECT 1
    FROM sys.sql_modules
    WHERE object_id = OBJECT_ID(N'irb_stage.usp_LoadExposure')
      AND definition LIKE '%RETAIL_LN_MORTGAGE%'
      AND definition LIKE '%HOME_MORTGAGE%'
      AND definition LIKE '%RETAIL_CARD%'
      AND definition LIKE '%QRRE%'
      AND definition LIKE '%CORP_LARGE_LOAN%'
      AND definition LIKE '%CORPORATE%'
)
    THROW 52357, 'Exposure class mapping is incomplete.', 1;


IF NOT EXISTS
(
    SELECT 1
    FROM sys.sql_modules
    WHERE object_id = OBJECT_ID(N'irb_stage.vw_ExposureSource')
      AND definition LIKE '%VISA028_CLEAN%'
      AND definition LIKE '%CARD_NUMBER%'
      AND definition LIKE '%ACCOUNT_NUMBER%'
      AND definition LIKE '%REPLACE%'
)
    THROW 52358, 'Exposure source view must resolve credit card ACCOUNT_ID through VISA028_CLEAN.', 1;

IF NOT EXISTS
(
    SELECT 1
    FROM sys.sql_modules
    WHERE object_id = OBJECT_ID(N'irb_stage.vw_ExposureSource')
      AND definition LIKE '%MODUL%'
      AND definition LIKE '%''CC''%'
)
    THROW 52359, 'Exposure source view must distinguish credit card contracts from other products.', 1;

IF NOT EXISTS
(
    SELECT 1
    FROM sys.sql_modules
    WHERE object_id = OBJECT_ID(N'irb_stage.usp_LoadExposure')
      AND definition LIKE '%CUSTOMER_DEFAULT%'
      AND definition LIKE '%DEFAULT_FLAG_CURR%'
      AND definition LIKE '%DISTINCT_EXPOSURE_COUNT%'
)
    THROW 52360, 'Exposure loader must consume CustomerDefault and reconcile its manifest after loading.', 1;

PRINT 'PASS: exposure staging contract and loader dependencies are available.';
