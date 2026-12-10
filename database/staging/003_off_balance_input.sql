IF OBJECT_ID(N'irb_stage.OffBalanceInput', N'U') IS NULL
BEGIN
    CREATE TABLE irb_stage.OffBalanceInput
    (
        RUN_ID                    bigint NOT NULL,
        PROCESS_DATE              date NOT NULL,
        SOURCE_RECORD_ID          varchar(150) NOT NULL,
        ACCOUNT_ID                varchar(100) NOT NULL,
        CUSTOMER_ID               varchar(100) NULL,
        PRODUCT_TYPE              varchar(50) NOT NULL,
        ERA_CONTRACT_TYPE         varchar(20) NOT NULL,
        NOMINAL_AMOUNT            decimal(19,4) NOT NULL,
        CCF                      decimal(9,8) NOT NULL,
        CREDIT_EQUIVALENT_AMOUNT  decimal(19,4) NOT NULL,
        CURRENCY_CODE             char(3) NOT NULL,
        PARAMETER_VERSION         varchar(30) NOT NULL,
        SOURCE_SYSTEM             varchar(50) NOT NULL,
        LOAD_AT                   datetime2(0) NOT NULL
            CONSTRAINT DF_OffBalanceInput_LoadAt DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT PK_OffBalanceInput
            PRIMARY KEY (RUN_ID, SOURCE_RECORD_ID),
        CONSTRAINT CK_OffBalanceInput_NominalAmount
            CHECK (NOMINAL_AMOUNT >= 0),
        CONSTRAINT CK_OffBalanceInput_CCF
            CHECK (CCF >= 0 AND CCF <= 1),
        CONSTRAINT CK_OffBalanceInput_CreditEquivalent
            CHECK (CREDIT_EQUIVALENT_AMOUNT >= 0)
    );
END;
GO

IF NOT EXISTS
(
    SELECT 1
    FROM sys.indexes
    WHERE object_id = OBJECT_ID(N'irb_stage.OffBalanceInput')
      AND name = N'IX_OffBalanceInput_Account'
)
BEGIN
    CREATE INDEX IX_OffBalanceInput_Account
        ON irb_stage.OffBalanceInput (RUN_ID, ACCOUNT_ID)
        INCLUDE (CUSTOMER_ID, PRODUCT_TYPE, ERA_CONTRACT_TYPE, NOMINAL_AMOUNT, CCF, CREDIT_EQUIVALENT_AMOUNT, CURRENCY_CODE);
END;
GO
