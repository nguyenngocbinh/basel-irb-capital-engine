IF OBJECT_ID(N'irb_stage.RegulatoryLGDInput', N'U') IS NULL
BEGIN
    CREATE TABLE irb_stage.RegulatoryLGDInput
    (
        RUN_ID                 bigint NOT NULL,
        PROCESS_DATE           date NOT NULL,
        EXPOSURE_ID            varchar(100) NOT NULL,
        ACCOUNT_ID             varchar(100) NOT NULL,
        EXPOSURE_CLASS         varchar(30) NOT NULL,
        ASSIGNMENT_LEVEL       varchar(20) NOT NULL,
        ASSIGNMENT_KEY          varchar(100) NOT NULL,
        LGD_REGULATORY         decimal(19,12) NOT NULL,
        COLLATERAL_TREATMENT   varchar(30) NOT NULL,
        PARAMETER_VERSION      varchar(30) NOT NULL,
        RULE_REFERENCE         nvarchar(500) NOT NULL,
        EVIDENCE_REFERENCE     nvarchar(500) NOT NULL,
        SOURCE_SYSTEM          varchar(50) NOT NULL,
        SOURCE_RECORD_ID       varchar(150) NOT NULL,
        LOAD_AT                datetime2(0) NOT NULL
            CONSTRAINT DF_RegulatoryLGDInput_LoadAt DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT PK_RegulatoryLGDInput
            PRIMARY KEY (RUN_ID, EXPOSURE_ID),
        CONSTRAINT FK_RegulatoryLGDInput_Exposure
            FOREIGN KEY (RUN_ID, EXPOSURE_ID)
            REFERENCES irb_stage.Exposure(RUN_ID, EXPOSURE_ID),
        CONSTRAINT FK_RegulatoryLGDInput_EngineRun
            FOREIGN KEY (RUN_ID) REFERENCES irb_control.EngineRun(RUN_ID),
        CONSTRAINT CK_RegulatoryLGDInput_LGD
            CHECK (LGD_REGULATORY >= 0 AND LGD_REGULATORY <= 1.05)
    );
END;
GO

IF NOT EXISTS
(
    SELECT 1
    FROM sys.indexes
    WHERE object_id = OBJECT_ID(N'irb_stage.RegulatoryLGDInput')
      AND name = N'IX_RegulatoryLGDInput_Assignment'
)
BEGIN
    CREATE INDEX IX_RegulatoryLGDInput_Assignment
        ON irb_stage.RegulatoryLGDInput
            (RUN_ID, PARAMETER_VERSION, EXPOSURE_CLASS, ASSIGNMENT_LEVEL, ASSIGNMENT_KEY)
        INCLUDE (LGD_REGULATORY, COLLATERAL_TREATMENT);
END;
GO