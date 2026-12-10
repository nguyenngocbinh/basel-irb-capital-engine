SET NOCOUNT ON;
SET XACT_ABORT ON;

IF OBJECT_ID(N'irb_stage.usp_LoadPortfolioELInputs', N'P') IS NULL
    THROW 52501, 'Portfolio EL input loader procedure is missing.', 1;

IF OBJECT_ID(N'basel_irb.usp_CalculateVasicekRiskAnalytics', N'P') IS NULL
    THROW 52502, 'Run-based Vasicek calculation procedure is missing.', 1;

IF OBJECT_ID(N'irb_calc.VasicekRiskAnalytics', N'U') IS NULL
    THROW 52503, 'VasicekRiskAnalytics result table is missing.', 1;

IF NOT EXISTS
(
    SELECT 1
    FROM sys.parameters AS p
    INNER JOIN sys.objects AS o
        ON o.object_id = p.object_id
    WHERE o.object_id = OBJECT_ID(N'basel_irb.usp_CalculateVasicekRiskAnalytics')
      AND p.name = N'@RUN_ID'
      AND TYPE_NAME(p.user_type_id) = N'bigint'
)
    THROW 52504, 'Vasicek calculation must accept @RUN_ID bigint.', 1;

IF EXISTS
(
    SELECT 1
    FROM sys.parameters AS p
    WHERE p.object_id = OBJECT_ID(N'basel_irb.usp_CalculateVasicekRiskAnalytics')
      AND p.name = N'@ProcessDate'
)
    THROW 52505, 'Vasicek calculation must not accept PROCESS_DATE as its run key.', 1;

IF NOT EXISTS
(
    SELECT 1
    FROM sys.check_constraints
    WHERE parent_object_id = OBJECT_ID(N'irb_stage.LGDInput')
      AND name = N'CK_IRBLGDInput_BE'
      AND definition LIKE '%1.05%'
)
    THROW 52506, 'LGD BE staging constraint must permit values up to 1.05.', 1;

IF NOT EXISTS
(
    SELECT 1
    FROM sys.check_constraints
    WHERE parent_object_id = OBJECT_ID(N'irb_stage.LGDInput')
      AND name = N'CK_IRBLGDInput_DT'
      AND definition LIKE '%1.05%'
)
    THROW 52507, 'LGD DT staging constraint must permit values up to 1.05.', 1;

IF COL_LENGTH(N'irb_calc.VasicekRiskAnalytics', N'DEFAULT_FLAG') IS NULL
    THROW 52508, 'Calculation output must persist DEFAULT_FLAG.', 1;

IF COL_LENGTH(N'irb_calc.VasicekRiskAnalytics', N'UL_RATE_99_9_BE') IS NULL
    THROW 52509, 'Calculation output must persist 99.9% Vasicek UL rate.', 1;

PRINT 'PASS: run-based Vasicek calculation contract is available.';
