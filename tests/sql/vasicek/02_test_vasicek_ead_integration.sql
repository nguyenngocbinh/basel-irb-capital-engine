SET NOCOUNT ON;
SET XACT_ABORT ON;

IF OBJECT_ID(N'irb_calc.EADResult', N'U') IS NULL
    THROW 52640, 'EADResult table is missing.', 1;

IF OBJECT_ID(N'irb_calc.VasicekRiskAnalytics', N'U') IS NULL
    THROW 52641, 'VasicekRiskAnalytics table is missing.', 1;

IF OBJECT_ID(N'basel_irb.usp_CalculateVasicekRiskAnalytics', N'P') IS NULL
    THROW 52642, 'Vasicek calculation procedure is missing.', 1;

IF COL_LENGTH(N'irb_calc.VasicekRiskAnalytics', N'EAD_TOTAL') IS NULL
   OR COL_LENGTH(N'irb_calc.VasicekRiskAnalytics', N'CURRENCY_CODE') IS NULL
   OR COL_LENGTH(N'irb_calc.VasicekRiskAnalytics', N'EL_AMOUNT_BE') IS NULL
   OR COL_LENGTH(N'irb_calc.VasicekRiskAnalytics', N'EL_AMOUNT_DT') IS NULL
   OR COL_LENGTH(N'irb_calc.VasicekRiskAnalytics', N'VAR_AMOUNT_99_9_BE') IS NULL
   OR COL_LENGTH(N'irb_calc.VasicekRiskAnalytics', N'VAR_AMOUNT_99_9_DT') IS NULL
   OR COL_LENGTH(N'irb_calc.VasicekRiskAnalytics', N'UL_AMOUNT_99_9_BE') IS NULL
   OR COL_LENGTH(N'irb_calc.VasicekRiskAnalytics', N'UL_AMOUNT_99_9_DT') IS NULL
    THROW 52643, 'Vasicek amount output columns are incomplete.', 1;

IF COL_LENGTH(N'irb_calc.VasicekRiskAnalytics', N'VAR_RATE_99_9_BE') IS NULL
   OR COL_LENGTH(N'irb_calc.VasicekRiskAnalytics', N'VAR_RATE_99_9_DT') IS NULL
    THROW 52644, 'Vasicek VaR rate output columns are incomplete.', 1;

DECLARE @DEFINITION nvarchar(max) =
    OBJECT_DEFINITION(OBJECT_ID(N'basel_irb.usp_CalculateVasicekRiskAnalytics'));

IF @DEFINITION IS NULL
   OR @DEFINITION NOT LIKE N'%irb_calc.EADResult%'
   OR @DEFINITION NOT LIKE N'%a.EXPOSURE_ID = e.EXPOSURE_ID%'
   OR @DEFINITION NOT LIKE N'%a.TOTAL_EAD%'
   OR @DEFINITION NOT LIKE N'%a.METHODOLOGY_VERSION <> @METHODOLOGY_VERSION%'
   OR @DEFINITION NOT LIKE N'%EL_AMOUNT_BE%'
   OR @DEFINITION NOT LIKE N'%VAR_AMOUNT_99_9_BE%'
   OR @DEFINITION NOT LIKE N'%UL_AMOUNT_99_9_BE%'
   OR @DEFINITION NOT LIKE N'%CASE WHEN DEFAULT_FLAG = 1 THEN NULL%'
   OR @DEFINITION NOT LIKE N'%THROW 52620%'
   OR @DEFINITION NOT LIKE N'%GROUP BY CURRENCY_CODE%'
    THROW 52645, 'Vasicek procedure must reconcile EADResult and calculate EAD-weighted risk amounts.', 1;

IF @DEFINITION LIKE N'%RegulatoryLGDInput%'
   OR @DEFINITION LIKE N'%CollateralInput%'
   OR @DEFINITION LIKE N'%CollateralAllocationInput%'
    THROW 52646, 'Vasicek calculation must remain independent of deferred collateral and regulatory LGD inputs.', 1;

IF NOT EXISTS
(
    SELECT 1
    FROM sys.check_constraints
    WHERE parent_object_id = OBJECT_ID(N'irb_calc.VasicekRiskAnalytics')
      AND name = N'CK_VasicekRiskAnalytics_Amounts'
)
    THROW 52647, 'Vasicek amount validation constraint is missing.', 1;

PRINT 'PASS: Vasicek consumes the EAD snapshot and exposes EL, VaR and UL amounts.';