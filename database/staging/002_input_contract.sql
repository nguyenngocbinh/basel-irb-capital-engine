CREATE TABLE irb_stage.Exposure
(
    RUN_ID                 bigint NOT NULL,
    PROCESS_DATE           date NOT NULL,
    EXPOSURE_ID            varchar(100) NOT NULL,
    ACCOUNT_ID             varchar(100) NOT NULL,
    CUSTOMER_ID            varchar(100) NULL,
    EXPOSURE_CLASS         varchar(30) NOT NULL,
    IRB_APPROACH            varchar(10) NULL,
    POOL_ID                varchar(100) NULL,
    POOL_NAME              varchar(100) NULL,
    RATING_GRADE           varchar(50) NULL,
    OUTSTANDING_BALANCE    decimal(19,4) NULL,
    DEFAULT_FLAG           bit NULL,
    CURRENCY_CODE          char(3) NULL,
    SOURCE_SYSTEM          varchar(50) NOT NULL,
    SOURCE_RECORD_ID       varchar(150) NULL,
    LOAD_AT                datetime2(0) NOT NULL
        CONSTRAINT DF_IRBExposure_LoadAt DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT PK_IRBExposure
        PRIMARY KEY (RUN_ID, EXPOSURE_ID),
    CONSTRAINT CK_IRBExposure_Class
        CHECK (EXPOSURE_CLASS IN
            ('CORPORATE', 'HOME_MORTGAGE', 'QRRE', 'OTHER_RETAIL', 'UNCLASSIFIED')),
    CONSTRAINT CK_IRBExposure_Approach
        CHECK (IRB_APPROACH IS NULL OR IRB_APPROACH IN ('FIRB', 'AIRB')),
    CONSTRAINT CK_IRBExposure_OutstandingBalance
        CHECK (OUTSTANDING_BALANCE IS NULL OR OUTSTANDING_BALANCE >= 0)
);
GO

CREATE INDEX IX_IRBExposure_Account
    ON irb_stage.Exposure (RUN_ID, ACCOUNT_ID)
    INCLUDE (CUSTOMER_ID, EXPOSURE_CLASS, IRB_APPROACH, POOL_NAME, RATING_GRADE, OUTSTANDING_BALANCE, DEFAULT_FLAG);
GO

CREATE TABLE irb_stage.PDInput
(
    RUN_ID                 bigint NOT NULL,
    PROCESS_DATE           date NOT NULL,
    EXPOSURE_ID            varchar(100) NOT NULL,
    ACCOUNT_ID             varchar(100) NOT NULL,
    CUSTOMER_ID            varchar(100) NULL,
    RATING_GRADE           varchar(50) NULL,
    MODEL_TYPE             varchar(50) NULL,
    POOL_ID                varchar(100) NULL,
    POOL_NAME              varchar(100) NULL,
    BUCKET                 varchar(100) NULL,
    BUCKET_DESC            nvarchar(200) NULL,
    PD_TTC                 decimal(19,12) NULL,
    PD_ASSIGNMENT_LEVEL    varchar(20) NULL,
    SOURCE_SYSTEM          varchar(50) NOT NULL,
    SOURCE_RECORD_ID       varchar(150) NULL,
    CONSTRAINT PK_IRBPDInput PRIMARY KEY (RUN_ID, EXPOSURE_ID),
    CONSTRAINT CK_IRBPDInput_PD
        CHECK (PD_TTC IS NULL OR (PD_TTC >= 0 AND PD_TTC <= 1)),
    CONSTRAINT CK_IRBPDInput_AssignmentLevel
        CHECK (PD_ASSIGNMENT_LEVEL IS NULL OR PD_ASSIGNMENT_LEVEL IN ('ACCOUNT', 'OBLIGOR', 'POOL'))
);
GO

CREATE TABLE irb_stage.LGDInput
(
    RUN_ID                 bigint NOT NULL,
    PROCESS_DATE           date NOT NULL,
    EXPOSURE_ID            varchar(100) NOT NULL,
    ACCOUNT_ID             varchar(100) NOT NULL,
    CUSTOMER_ID            varchar(100) NULL,
    MODEL_NAME             varchar(100) NULL,
    PREBIN                 varchar(100) NULL,
    REBIN                  varchar(100) NULL,
    LGD_BE                 decimal(19,12) NULL,
    LGD_DT                 decimal(19,12) NULL,
    SOURCE_SYSTEM          varchar(50) NOT NULL,
    SOURCE_RECORD_ID       varchar(150) NULL,
    CONSTRAINT PK_IRBLGDInput PRIMARY KEY (RUN_ID, EXPOSURE_ID),
    CONSTRAINT CK_IRBLGDInput_BE
        CHECK (LGD_BE IS NULL OR (LGD_BE >= 0 AND LGD_BE <= 1.05)),
    CONSTRAINT CK_IRBLGDInput_DT
        CHECK (LGD_DT IS NULL OR (LGD_DT >= 0 AND LGD_DT <= 1.05))
);
GO

CREATE TABLE irb_control.ValidationIssue
(
    VALIDATION_ISSUE_ID    bigint IDENTITY(1,1) NOT NULL
        CONSTRAINT PK_IRBValidationIssue PRIMARY KEY,
    RUN_ID                 bigint NOT NULL,
    SEVERITY               varchar(10) NOT NULL,
    ISSUE_CODE             varchar(80) NOT NULL,
    EXPOSURE_ID            varchar(100) NULL,
    ISSUE_MESSAGE          nvarchar(1000) NOT NULL,
    CREATED_AT             datetime2(0) NOT NULL
        CONSTRAINT DF_IRBValidationIssue_CreatedAt DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT CK_IRBValidationIssue_Severity
        CHECK (SEVERITY IN ('INFO', 'WARNING', 'ERROR', 'FATAL'))
);
GO
