IF OBJECT_ID(N'irb_stage.CollateralAllocationInput', N'U') IS NULL
BEGIN
    CREATE TABLE irb_stage.CollateralAllocationInput
    (
        RUN_ID                 bigint NOT NULL,
        EXPOSURE_ID            varchar(100) NOT NULL,
        COLLATERAL_ID          varchar(100) NOT NULL,
        SOURCE_RECORD_ID       varchar(150) NOT NULL,
        ALLOCATED_AMOUNT       decimal(19,4) NOT NULL,
        CURRENCY_CODE          char(3) NOT NULL,
        SOURCE_SYSTEM          varchar(50) NOT NULL,
        LOAD_AT                datetime2(0) NOT NULL
            CONSTRAINT DF_CollateralAllocationInput_LoadAt DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT PK_CollateralAllocationInput
            PRIMARY KEY (RUN_ID, EXPOSURE_ID, COLLATERAL_ID),
        CONSTRAINT UQ_CollateralAllocationInput_SourceRecord
            UNIQUE (RUN_ID, SOURCE_SYSTEM, SOURCE_RECORD_ID),
        CONSTRAINT FK_CollateralAllocationInput_Exposure
            FOREIGN KEY (RUN_ID, EXPOSURE_ID)
            REFERENCES irb_stage.Exposure(RUN_ID, EXPOSURE_ID),
        CONSTRAINT FK_CollateralAllocationInput_Collateral
            FOREIGN KEY (RUN_ID, COLLATERAL_ID)
            REFERENCES irb_stage.CollateralInput(RUN_ID, COLLATERAL_ID),
        CONSTRAINT CK_CollateralAllocationInput_Amount
            CHECK (ALLOCATED_AMOUNT > 0)
    );
END;
GO

IF NOT EXISTS
(
    SELECT 1
    FROM sys.indexes
    WHERE object_id = OBJECT_ID(N'irb_stage.CollateralAllocationInput')
      AND name = N'IX_CollateralAllocationInput_Collateral'
)
BEGIN
    CREATE INDEX IX_CollateralAllocationInput_Collateral
        ON irb_stage.CollateralAllocationInput (RUN_ID, COLLATERAL_ID)
        INCLUDE (EXPOSURE_ID, ALLOCATED_AMOUNT, CURRENCY_CODE);
END;
GO