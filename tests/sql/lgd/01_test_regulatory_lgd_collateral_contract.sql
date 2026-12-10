SET NOCOUNT ON;
SET XACT_ABORT ON;

IF OBJECT_ID(N'irb_stage.CollateralInput', N'U') IS NULL
    THROW 53001, 'CollateralInput table is missing.', 1;

IF OBJECT_ID(N'irb_stage.CollateralAllocationInput', N'U') IS NULL
    THROW 53002, 'CollateralAllocationInput table is missing.', 1;

IF OBJECT_ID(N'irb_stage.RegulatoryLGDInput', N'U') IS NULL
    THROW 53003, 'RegulatoryLGDInput table is missing.', 1;

IF OBJECT_ID(N'irb_stage.usp_ValidateRegulatoryLGDInputs', N'P') IS NULL
    THROW 53004, 'Regulatory LGD validation procedure is missing.', 1;

IF NOT EXISTS
(
    SELECT 1
    FROM sys.key_constraints
    WHERE parent_object_id = OBJECT_ID(N'irb_stage.CollateralInput')
      AND name = N'PK_CollateralInput'
)
    THROW 53005, 'CollateralInput must be unique by RUN_ID + COLLATERAL_ID.', 1;

IF NOT EXISTS
(
    SELECT 1
    FROM sys.key_constraints
    WHERE parent_object_id = OBJECT_ID(N'irb_stage.CollateralAllocationInput')
      AND name = N'PK_CollateralAllocationInput'
)
    THROW 53006, 'Collateral allocation must be unique by RUN_ID + EXPOSURE_ID + COLLATERAL_ID.', 1;

IF NOT EXISTS
(
    SELECT 1
    FROM sys.key_constraints
    WHERE parent_object_id = OBJECT_ID(N'irb_stage.RegulatoryLGDInput')
      AND name = N'PK_RegulatoryLGDInput'
)
    THROW 53007, 'Regulatory LGD input must be unique by RUN_ID + EXPOSURE_ID.', 1;

IF NOT EXISTS
(
    SELECT 1
    FROM sys.foreign_keys
    WHERE parent_object_id = OBJECT_ID(N'irb_stage.CollateralAllocationInput')
      AND referenced_object_id = OBJECT_ID(N'irb_stage.Exposure')
)
    THROW 53008, 'Collateral allocation must reference a staged exposure.', 1;

IF NOT EXISTS
(
    SELECT 1
    FROM sys.foreign_keys
    WHERE parent_object_id = OBJECT_ID(N'irb_stage.CollateralAllocationInput')
      AND referenced_object_id = OBJECT_ID(N'irb_stage.CollateralInput')
)
    THROW 53009, 'Collateral allocation must reference a staged collateral item.', 1;

IF NOT EXISTS
(
    SELECT 1
    FROM sys.check_constraints
    WHERE parent_object_id = OBJECT_ID(N'irb_stage.RegulatoryLGDInput')
      AND name = N'CK_RegulatoryLGDInput_LGD'
)
    THROW 53010, 'Regulatory LGD must be constrained to [0, 1].', 1;

DECLARE @VALIDATOR nvarchar(max) =
    OBJECT_DEFINITION(OBJECT_ID(N'irb_stage.usp_ValidateRegulatoryLGDInputs'));

IF @VALIDATOR IS NULL
   OR @VALIDATOR NOT LIKE N'%LGD_REGULATORY%'
   OR @VALIDATOR NOT LIKE N'%COLLATERAL_ALLOCATION_INPUT%'
   OR @VALIDATOR NOT LIKE N'%SUM(a.ALLOCATED_AMOUNT) > c.GROSS_MARKET_VALUE%'
   OR @VALIDATOR NOT LIKE N'%LGDCalibration%'
    THROW 53011, 'Regulatory LGD validator is missing required reconciliation controls.', 1;

PRINT 'PASS: Regulatory LGD and collateral staging contracts are available.';

IF COL_LENGTH(N'irb_stage.CollateralInput', N'VALUATION_DATE') IS NULL
   OR COL_LENGTH(N'irb_stage.CollateralInput', N'GROSS_MARKET_VALUE') IS NULL
   OR COL_LENGTH(N'irb_stage.CollateralInput', N'CURRENCY_CODE') IS NULL
    THROW 53012, 'Collateral valuation contract is incomplete.', 1;

IF COL_LENGTH(N'irb_stage.CollateralAllocationInput', N'ALLOCATED_AMOUNT') IS NULL
   OR COL_LENGTH(N'irb_stage.CollateralAllocationInput', N'CURRENCY_CODE') IS NULL
    THROW 53013, 'Collateral allocation contract is incomplete.', 1;

IF COL_LENGTH(N'irb_stage.RegulatoryLGDInput', N'ASSIGNMENT_LEVEL') IS NULL
   OR COL_LENGTH(N'irb_stage.RegulatoryLGDInput', N'ASSIGNMENT_KEY') IS NULL
   OR COL_LENGTH(N'irb_stage.RegulatoryLGDInput', N'RULE_REFERENCE') IS NULL
   OR COL_LENGTH(N'irb_stage.RegulatoryLGDInput', N'EVIDENCE_REFERENCE') IS NULL
   OR COL_LENGTH(N'irb_stage.RegulatoryLGDInput', N'PARAMETER_VERSION') IS NULL
    THROW 53014, 'Regulatory LGD assignment and provenance fields are incomplete.', 1;

DECLARE @VALIDATOR nvarchar(max) =
    OBJECT_DEFINITION(OBJECT_ID(N'irb_stage.usp_ValidateRegulatoryLGDInputs'));

IF @VALIDATOR IS NULL
   OR @VALIDATOR NOT LIKE N'%LGD_REGULATORY%'
   OR @VALIDATOR NOT LIKE N'%COLLATERAL_ALLOCATION_INPUT%'
   OR @VALIDATOR NOT LIKE N'%SUM(a.ALLOCATED_AMOUNT) > c.GROSS_MARKET_VALUE%'
   OR @VALIDATOR NOT LIKE N'%LGDCalibration%'
   OR @VALIDATOR NOT LIKE N'%HAVING COUNT_BIG(*) > 1%'
    THROW 53015, 'Regulatory LGD validator is missing assignment or collateral reconciliation controls.', 1;

PRINT 'PASS: Regulatory LGD and collateral input contracts are complete.';
