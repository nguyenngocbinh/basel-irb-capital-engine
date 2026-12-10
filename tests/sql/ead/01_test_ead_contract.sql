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
