IF OBJECT_ID(N'irb_stage.OffBalanceInput', N'U') IS NULL
    THROW 52731, 'OffBalanceInput staging table is missing.', 1;
GO

IF COL_LENGTH(N'irb_stage.OffBalanceInput', N'PRODUCT_CODE') IS NULL
    ALTER TABLE irb_stage.OffBalanceInput ADD PRODUCT_CODE varchar(20) NULL;
GO

IF COL_LENGTH(N'irb_stage.OffBalanceInput', N'ERA_CONTRACT_TYPE') IS NOT NULL
BEGIN
    UPDATE irb_stage.OffBalanceInput
    SET PRODUCT_CODE =
        CASE
            WHEN LEFT(LTRIM(RTRIM(ERA_CONTRACT_TYPE)), 3) = 'LC_'
                THEN SUBSTRING(LTRIM(RTRIM(ERA_CONTRACT_TYPE)), 4, 20)
            ELSE LTRIM(RTRIM(ERA_CONTRACT_TYPE))
        END
    WHERE PRODUCT_CODE IS NULL;
END;
GO

IF EXISTS
(
    SELECT 1
    FROM irb_stage.OffBalanceInput
    WHERE NULLIF(LTRIM(RTRIM(PRODUCT_CODE)), '') IS NULL
)
    THROW 52732, 'Existing OffBalanceInput rows need a verified PRODUCT_CODE before migration can continue.', 1;
GO

IF EXISTS
(
    SELECT 1
    FROM sys.indexes
    WHERE object_id = OBJECT_ID(N'irb_stage.OffBalanceInput')
      AND name = N'IX_OffBalanceInput_Account'
)
    DROP INDEX IX_OffBalanceInput_Account ON irb_stage.OffBalanceInput;
GO

IF COL_LENGTH(N'irb_stage.OffBalanceInput', N'ERA_CONTRACT_TYPE') IS NOT NULL
    ALTER TABLE irb_stage.OffBalanceInput DROP COLUMN ERA_CONTRACT_TYPE;
GO

ALTER TABLE irb_stage.OffBalanceInput
    ALTER COLUMN PRODUCT_CODE varchar(20) NOT NULL;
GO

CREATE INDEX IX_OffBalanceInput_Account
    ON irb_stage.OffBalanceInput (RUN_ID, ACCOUNT_ID)
    INCLUDE (CUSTOMER_ID, PRODUCT_TYPE, PRODUCT_CODE, NOMINAL_AMOUNT, CCF, CREDIT_EQUIVALENT_AMOUNT, CURRENCY_CODE);
GO

IF OBJECT_ID(N'irb_param.CCFMapping', N'U') IS NULL
    THROW 52733, 'CCFMapping parameter table is missing.', 1;
GO

IF COL_LENGTH(N'irb_param.CCFMapping', N'PRODUCT_CODE') IS NULL
    ALTER TABLE irb_param.CCFMapping ADD PRODUCT_CODE varchar(20) NULL;
GO

IF COL_LENGTH(N'irb_param.CCFMapping', N'ERA_CONTRACT_TYPE') IS NOT NULL
BEGIN
    UPDATE irb_param.CCFMapping
    SET PRODUCT_CODE =
        CASE
            WHEN LEFT(LTRIM(RTRIM(ERA_CONTRACT_TYPE)), 3) = 'LC_'
                THEN SUBSTRING(LTRIM(RTRIM(ERA_CONTRACT_TYPE)), 4, 20)
            ELSE LTRIM(RTRIM(ERA_CONTRACT_TYPE))
        END
    WHERE PRODUCT_CODE IS NULL;
END;
GO

IF EXISTS
(
    SELECT 1
    FROM irb_param.CCFMapping
    WHERE NULLIF(LTRIM(RTRIM(PRODUCT_CODE)), '') IS NULL
)
    THROW 52734, 'Existing CCFMapping rows need a verified PRODUCT_CODE before migration can continue.', 1;
GO

IF EXISTS
(
    SELECT 1
    FROM sys.key_constraints
    WHERE parent_object_id = OBJECT_ID(N'irb_param.CCFMapping')
      AND name = N'PK_CCFMapping'
)
    ALTER TABLE irb_param.CCFMapping DROP CONSTRAINT PK_CCFMapping;
GO

IF COL_LENGTH(N'irb_param.CCFMapping', N'ERA_CONTRACT_TYPE') IS NOT NULL
    ALTER TABLE irb_param.CCFMapping DROP COLUMN ERA_CONTRACT_TYPE;
GO

ALTER TABLE irb_param.CCFMapping
    ALTER COLUMN PRODUCT_CODE varchar(20) NOT NULL;
GO

ALTER TABLE irb_param.CCFMapping
    ADD CONSTRAINT PK_CCFMapping
        PRIMARY KEY (PARAMETER_VERSION, PRODUCT_TYPE, PRODUCT_CODE);
GO