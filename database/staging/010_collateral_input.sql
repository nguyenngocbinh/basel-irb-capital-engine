IF OBJECT_ID(N'irb_stage.CollateralInput', N'U') IS NULL
BEGIN
    CREATE TABLE irb_stage.CollateralInput
    (
        RUN_ID                 bigint NOT NULL,
        PROCESS_DATE           date NOT NULL,
        COLLATERAL_ID          varchar(100) NOT NULL,
        SOURCE_RECORD_ID       varchar(150) NOT NULL,
        COLLATERAL_TYPE        varchar(50) NOT NULL,
        COLLATERAL_SUBTYPE     varchar(100) NULL,
        VALUATION_DATE         date NOT NULL,
        GROSS_MARKET_VALUE     decimal(19,4) NOT NULL,
        CURRENCY_CODE          char(3) NOT NULL,
        VALUATION_REFERENCE    nvarchar(500) NULL,
        SOURCE_SYSTEM          varchar(50) NOT NULL,
        LOAD_AT                datetime2(0) NOT NULL
            CONSTRAINT DF_CollateralInput_LoadAt DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT PK_CollateralInput
            PRIMARY KEY (RUN_ID, COLLATERAL_ID),
        CONSTRAINT UQ_CollateralInput_SourceRecord
            UNIQUE (RUN_ID, SOURCE_SYSTEM, SOURCE_RECORD_ID),
        CONSTRAINT FK_CollateralInput_EngineRun
            FOREIGN KEY (RUN_ID) REFERENCES irb_control.EngineRun(RUN_ID),
        CONSTRAINT CK_CollateralInput_MarketValue
            CHECK (GROSS_MARKET_VALUE >= 0)
    );
END;
GO

IF NOT EXISTS
(
    SELECT 1
    FROM sys.indexes
    WHERE object_id = OBJECT_ID(N'irb_stage.CollateralInput')
      AND name = N'IX_CollateralInput_Valuation'
)
BEGIN
    CREATE INDEX IX_CollateralInput_Valuation
        ON irb_stage.CollateralInput (RUN_ID, VALUATION_DATE, COLLATERAL_TYPE)
        INCLUDE (GROSS_MARKET_VALUE, CURRENCY_CODE);
END;
GO