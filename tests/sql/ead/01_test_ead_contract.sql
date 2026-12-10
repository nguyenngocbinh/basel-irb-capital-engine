SET NOCOUNT ON;
SET XACT_ABORT ON;

IF OBJECT_ID(N'irb_calc.EADResult', N'U') IS NULL
    THROW 52801, 'EADResult table is missing.', 1;

IF OBJECT_ID(N'irb_calc.usp_CalculateEAD', N'P') IS NULL
    THROW 52802, 'EAD calculation procedure is missing.', 1;

IF COL_LENGTH(N'irb_stage.OffBalanceInput', N'CURRENCY_CODE') IS NULL
    THROW 52803, 'OffBalanceInput.CURRENCY_CODE is missing.', 1;

IF NOT EXISTS
(
    SELECT 1
    FROM sys.key_constraints
    WHERE parent_object_id = OBJECT_ID(N'irb_calc.EADResult')
      AND name = N'PK_EADResult'
)
    THROW 52804, 'EADResult must enforce one row per RUN_ID + EXPOSURE_ID.', 1;

IF NOT EXISTS
(
    SELECT 1
    FROM sys.foreign_keys
    WHERE parent_object_id = OBJECT_ID(N'irb_calc.EADResult')
      AND referenced_object_id = OBJECT_ID(N'irb_control.EngineRun')
)
    THROW 52805, 'EADResult must reference EngineRun.', 1;

IF COL_LENGTH(N'irb_calc.EADResult', N'ON_BALANCE_EAD') IS NULL
   OR COL_LENGTH(N'irb_calc.EADResult', N'OFF_BALANCE_CREDIT_EQUIVALENT') IS NULL
   OR COL_LENGTH(N'irb_calc.EADResult', N'TOTAL_EAD') IS NULL
    THROW 52806, 'EAD result components are incomplete.', 1;

IF NOT EXISTS
(
    SELECT 1
    FROM sys.check_constraints
    WHERE parent_object_id = OBJECT_ID(N'irb_calc.EADResult')
      AND name = N'CK_EADResult_Amounts'
)
    THROW 52807, 'EAD amount reconciliation constraint is missing.', 1;

IF NOT EXISTS
(
    SELECT 1
    FROM sys.parameters AS p
    INNER JOIN sys.objects AS o
        ON o.object_id = p.object_id
    WHERE o.object_id = OBJECT_ID(N'irb_calc.usp_CalculateEAD')
      AND p.name = N'@RUN_ID'
      AND TYPE_NAME(p.user_type_id) = N'bigint'
)
    THROW 52808, 'EAD calculation must accept @RUN_ID bigint.', 1;

PRINT 'PASS: EAD calculation contract is available.';

IF COL_LENGTH(N'irb_param.CCFMapping', N'PRODUCT_CODE') IS NULL
    THROW 52809, 'CCFMapping.PRODUCT_CODE is missing.', 1;

IF COL_LENGTH(N'irb_stage.OffBalanceInput', N'PRODUCT_CODE') IS NULL
    THROW 52810, 'OffBalanceInput.PRODUCT_CODE is missing.', 1;

IF COL_LENGTH(N'irb_param.CCFMapping', N'ERA_CONTRACT_TYPE') IS NOT NULL
    THROW 52811, 'CCFMapping must use PRODUCT_CODE instead of ERA_CONTRACT_TYPE.', 1;

IF COL_LENGTH(N'irb_stage.OffBalanceInput', N'ERA_CONTRACT_TYPE') IS NOT NULL
    THROW 52812, 'OffBalanceInput must use PRODUCT_CODE instead of ERA_CONTRACT_TYPE.', 1;

IF NOT EXISTS
(
    SELECT 1
    FROM sys.key_constraints AS kc
    INNER JOIN sys.index_columns AS ic
        ON ic.object_id = kc.parent_object_id
       AND ic.index_id = kc.unique_index_id
    INNER JOIN sys.columns AS c
        ON c.object_id = ic.object_id
       AND c.column_id = ic.column_id
    WHERE kc.parent_object_id = OBJECT_ID(N'irb_param.CCFMapping')
      AND kc.name = N'PK_CCFMapping'
      AND c.name = N'PRODUCT_CODE'
)
    THROW 52813, 'CCFMapping primary key must include PRODUCT_CODE.', 1;

PRINT 'PASS: CCF mapping uses PRODUCT_TYPE + PRODUCT_CODE.';

DECLARE @EAD_DEFINITION nvarchar(max) =
    OBJECT_DEFINITION(OBJECT_ID(N'irb_calc.usp_CalculateEAD'));

IF @EAD_DEFINITION IS NULL
   OR @EAD_DEFINITION NOT LIKE N'%c.PRODUCT_CODE = o.PRODUCT_CODE%'
   OR @EAD_DEFINITION NOT LIKE N'%o.NOMINAL_AMOUNT * c.CCF%'
   OR @EAD_DEFINITION LIKE N'%ERA_CONTRACT_TYPE%'
    THROW 52814, 'EAD calculation must derive off-balance CCF from approved PRODUCT_CODE mapping.', 1;

PRINT 'PASS: EAD calculation resolves CCF by PRODUCT_TYPE + PRODUCT_CODE.';
