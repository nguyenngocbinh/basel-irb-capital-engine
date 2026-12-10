IF OBJECT_ID(N'irb_stage.OffBalanceInput', N'U') IS NULL
    THROW 52701, 'OffBalanceInput staging table is missing.', 1;
GO

IF COL_LENGTH(N'irb_stage.OffBalanceInput', N'CURRENCY_CODE') IS NULL
BEGIN
    ALTER TABLE irb_stage.OffBalanceInput
        ADD CURRENCY_CODE char(3) NULL;
END;
GO
