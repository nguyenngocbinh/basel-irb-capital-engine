IF OBJECT_ID(N'irb_calc.VasicekRiskAnalytics', N'U') IS NULL
    THROW 52630, 'VasicekRiskAnalytics table is missing.', 1;
GO

IF COL_LENGTH(N'irb_calc.VasicekRiskAnalytics', N'CURRENCY_CODE') IS NULL
    ALTER TABLE irb_calc.VasicekRiskAnalytics ADD CURRENCY_CODE char(3) NULL;
GO

IF COL_LENGTH(N'irb_calc.VasicekRiskAnalytics', N'EAD_TOTAL') IS NULL
    ALTER TABLE irb_calc.VasicekRiskAnalytics ADD EAD_TOTAL decimal(28,4) NULL;
GO

IF COL_LENGTH(N'irb_calc.VasicekRiskAnalytics', N'VAR_RATE_99_9_BE') IS NULL
    ALTER TABLE irb_calc.VasicekRiskAnalytics ADD VAR_RATE_99_9_BE decimal(19,12) NULL;
GO

IF COL_LENGTH(N'irb_calc.VasicekRiskAnalytics', N'VAR_RATE_99_9_DT') IS NULL
    ALTER TABLE irb_calc.VasicekRiskAnalytics ADD VAR_RATE_99_9_DT decimal(19,12) NULL;
GO

IF COL_LENGTH(N'irb_calc.VasicekRiskAnalytics', N'EL_AMOUNT_BE') IS NULL
    ALTER TABLE irb_calc.VasicekRiskAnalytics ADD EL_AMOUNT_BE decimal(28,4) NULL;
GO

IF COL_LENGTH(N'irb_calc.VasicekRiskAnalytics', N'EL_AMOUNT_DT') IS NULL
    ALTER TABLE irb_calc.VasicekRiskAnalytics ADD EL_AMOUNT_DT decimal(28,4) NULL;
GO

IF COL_LENGTH(N'irb_calc.VasicekRiskAnalytics', N'VAR_AMOUNT_99_9_BE') IS NULL
    ALTER TABLE irb_calc.VasicekRiskAnalytics ADD VAR_AMOUNT_99_9_BE decimal(28,4) NULL;
GO

IF COL_LENGTH(N'irb_calc.VasicekRiskAnalytics', N'VAR_AMOUNT_99_9_DT') IS NULL
    ALTER TABLE irb_calc.VasicekRiskAnalytics ADD VAR_AMOUNT_99_9_DT decimal(28,4) NULL;
GO

IF COL_LENGTH(N'irb_calc.VasicekRiskAnalytics', N'UL_AMOUNT_99_9_BE') IS NULL
    ALTER TABLE irb_calc.VasicekRiskAnalytics ADD UL_AMOUNT_99_9_BE decimal(28,4) NULL;
GO

IF COL_LENGTH(N'irb_calc.VasicekRiskAnalytics', N'UL_AMOUNT_99_9_DT') IS NULL
    ALTER TABLE irb_calc.VasicekRiskAnalytics ADD UL_AMOUNT_99_9_DT decimal(28,4) NULL;
GO

IF NOT EXISTS
(
    SELECT 1
    FROM sys.check_constraints
    WHERE parent_object_id = OBJECT_ID(N'irb_calc.VasicekRiskAnalytics')
      AND name = N'CK_VasicekRiskAnalytics_Amounts'
)
BEGIN
    ALTER TABLE irb_calc.VasicekRiskAnalytics
    ADD CONSTRAINT CK_VasicekRiskAnalytics_Amounts CHECK
    (
        (EAD_TOTAL IS NULL OR EAD_TOTAL >= 0)
        AND (EL_AMOUNT_BE IS NULL OR EL_AMOUNT_BE >= 0)
        AND (EL_AMOUNT_DT IS NULL OR EL_AMOUNT_DT >= 0)
        AND (VAR_AMOUNT_99_9_BE IS NULL OR VAR_AMOUNT_99_9_BE >= 0)
        AND (VAR_AMOUNT_99_9_DT IS NULL OR VAR_AMOUNT_99_9_DT >= 0)
        AND (UL_AMOUNT_99_9_BE IS NULL OR UL_AMOUNT_99_9_BE >= 0)
        AND (UL_AMOUNT_99_9_DT IS NULL OR UL_AMOUNT_99_9_DT >= 0)
    );
END;
GO
