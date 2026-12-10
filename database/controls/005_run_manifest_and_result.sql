IF SCHEMA_ID(N'irb_control') IS NULL EXEC(N'CREATE SCHEMA irb_control');
IF SCHEMA_ID(N'irb_calc') IS NULL EXEC(N'CREATE SCHEMA irb_calc');
IF SCHEMA_ID(N'irb_param') IS NULL EXEC(N'CREATE SCHEMA irb_param');
GO

IF OBJECT_ID(N'irb_control.RunInputManifest', N'U') IS NULL
BEGIN
    CREATE TABLE irb_control.RunInputManifest
    (
        RUN_ID bigint NOT NULL,
        INPUT_NAME varchar(50) NOT NULL,
        SOURCE_OBJECT nvarchar(256) NOT NULL,
        SOURCE_SYSTEM varchar(50) NULL,
        SOURCE_EXTRACT_ID varchar(150) NULL,
        ROW_COUNT bigint NOT NULL,
        DISTINCT_EXPOSURE_COUNT bigint NULL,
        CONTENT_HASH varbinary(32) NULL,
        CAPTURED_AT datetime2(0) NOT NULL CONSTRAINT DF_RunInputManifest_CapturedAt DEFAULT SYSUTCDATETIME(),
        CONSTRAINT PK_RunInputManifest PRIMARY KEY (RUN_ID, INPUT_NAME),
        CONSTRAINT FK_RunInputManifest_EngineRun FOREIGN KEY (RUN_ID) REFERENCES irb_control.EngineRun(RUN_ID),
        CONSTRAINT CK_RunInputManifest_RowCount CHECK (ROW_COUNT >= 0),
        CONSTRAINT CK_RunInputManifest_DistinctCount CHECK (DISTINCT_EXPOSURE_COUNT IS NULL OR DISTINCT_EXPOSURE_COUNT >= 0)
    );
END;
GO

IF OBJECT_ID(N'irb_control.RunParameterManifest', N'U') IS NULL
BEGIN
    CREATE TABLE irb_control.RunParameterManifest
    (
        RUN_ID bigint NOT NULL,
        PARAMETER_TYPE varchar(50) NOT NULL,
        PARAMETER_VERSION varchar(30) NOT NULL,
        APPROVAL_STATUS varchar(20) NOT NULL,
        EFFECTIVE_DATE date NOT NULL,
        PARAMETER_COUNT int NOT NULL,
        CAPTURED_AT datetime2(0) NOT NULL CONSTRAINT DF_RunParameterManifest_CapturedAt DEFAULT SYSUTCDATETIME(),
        CONSTRAINT PK_RunParameterManifest PRIMARY KEY (RUN_ID, PARAMETER_TYPE),
        CONSTRAINT FK_RunParameterManifest_EngineRun FOREIGN KEY (RUN_ID) REFERENCES irb_control.EngineRun(RUN_ID),
        CONSTRAINT CK_RunParameterManifest_Approval CHECK (APPROVAL_STATUS IN ('PENDING_VALIDATION', 'APPROVED', 'REJECTED')),
        CONSTRAINT CK_RunParameterManifest_Count CHECK (PARAMETER_COUNT >= 0)
    );
END;
GO

IF OBJECT_ID(N'irb_calc.VasicekRiskAnalytics', N'U') IS NULL
BEGIN
    CREATE TABLE irb_calc.VasicekRiskAnalytics
    (
        RUN_ID bigint NOT NULL,
        PROCESS_DATE date NOT NULL,
        EXPOSURE_ID varchar(100) NOT NULL,
        ACCOUNT_ID varchar(100) NOT NULL,
        CUSTOMER_ID varchar(100) NULL,
        POOL_NAME varchar(100) NOT NULL,
        EXPOSURE_CLASS varchar(30) NOT NULL,
        DEFAULT_FLAG bit NOT NULL,
        CURRENCY_CODE char(3) NOT NULL,
        EAD_TOTAL decimal(28,4) NOT NULL,
        PD_SOURCE decimal(19,12) NOT NULL,
        PD_FLOOR decimal(19,12) NULL,
        PD_IRB decimal(19,12) NOT NULL,
        LGD_BE_SOURCE decimal(19,12) NOT NULL,
        LGD_DT_SOURCE decimal(19,12) NOT NULL,
        ASSET_CORRELATION decimal(19,12) NULL,
        CONDITIONAL_PD_99_9 decimal(19,12) NULL,
        EL_RATE_BE decimal(19,12) NOT NULL,
        EL_RATE_DT decimal(19,12) NOT NULL,
        VAR_RATE_99_9_BE decimal(19,12) NOT NULL,
        VAR_RATE_99_9_DT decimal(19,12) NOT NULL,
        UL_RATE_99_9_BE decimal(19,12) NULL,
        UL_RATE_99_9_DT decimal(19,12) NULL,
        EL_AMOUNT_BE decimal(28,4) NOT NULL,
        EL_AMOUNT_DT decimal(28,4) NOT NULL,
        VAR_AMOUNT_99_9_BE decimal(28,4) NOT NULL,
        VAR_AMOUNT_99_9_DT decimal(28,4) NOT NULL,
        UL_AMOUNT_99_9_BE decimal(28,4) NULL,
        UL_AMOUNT_99_9_DT decimal(28,4) NULL,
        METHODOLOGY_VERSION varchar(30) NOT NULL,
        PARAMETER_VERSION varchar(30) NOT NULL,
        CALCULATED_AT datetime2(0) NOT NULL CONSTRAINT DF_VasicekRiskAnalytics_CalculatedAt DEFAULT SYSUTCDATETIME(),
        CONSTRAINT PK_VasicekRiskAnalytics PRIMARY KEY (RUN_ID, EXPOSURE_ID),
        CONSTRAINT FK_VasicekRiskAnalytics_EngineRun FOREIGN KEY (RUN_ID) REFERENCES irb_control.EngineRun(RUN_ID),
        CONSTRAINT CK_VasicekRiskAnalytics_PD CHECK (PD_SOURCE BETWEEN 0 AND 1 AND PD_IRB BETWEEN 0 AND 1),
        CONSTRAINT CK_VasicekRiskAnalytics_LGD_BE CHECK (LGD_BE_SOURCE BETWEEN 0 AND 1.05),
        CONSTRAINT CK_VasicekRiskAnalytics_LGD_DT CHECK (LGD_DT_SOURCE BETWEEN 0 AND 1.05),
        CONSTRAINT CK_VasicekRiskAnalytics_Correlation CHECK (ASSET_CORRELATION IS NULL OR ASSET_CORRELATION > 0 AND ASSET_CORRELATION < 1),
        CONSTRAINT CK_VasicekRiskAnalytics_Amounts CHECK
        (
            EAD_TOTAL >= 0
            AND EL_AMOUNT_BE >= 0
            AND EL_AMOUNT_DT >= 0
            AND VAR_AMOUNT_99_9_BE >= 0
            AND VAR_AMOUNT_99_9_DT >= 0
            AND (UL_AMOUNT_99_9_BE IS NULL OR UL_AMOUNT_99_9_BE >= 0)
            AND (UL_AMOUNT_99_9_DT IS NULL OR UL_AMOUNT_99_9_DT >= 0)
        )
    );

    CREATE INDEX IX_VasicekRiskAnalytics_Portfolio
        ON irb_calc.VasicekRiskAnalytics (RUN_ID, EXPOSURE_CLASS, POOL_NAME)
        INCLUDE (DEFAULT_FLAG, PD_IRB, EAD_TOTAL, EL_AMOUNT_BE, EL_AMOUNT_DT,
                 VAR_AMOUNT_99_9_BE, VAR_AMOUNT_99_9_DT,
                 UL_AMOUNT_99_9_BE, UL_AMOUNT_99_9_DT);
END;
GO
