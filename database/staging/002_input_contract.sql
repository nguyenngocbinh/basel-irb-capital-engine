CREATE TABLE irb_stage.Exposure
(
    RUN_ID                 bigint NOT NULL,
    PROCESS_DATE           date NOT NULL,
    EXPOSURE_ID            varchar(100) NOT NULL,
    CUSTOMER_ID            varchar(100) NULL,
    EXPOSURE_CLASS         varchar(30) NOT NULL,
    POOL_NAME              varchar(100) NULL,
    RATING_GRADE           varchar(50) NULL,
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
            ('CORPORATE', 'HOME_MORTGAGE', 'QRRE', 'OTHER_RETAIL', 'UNCLASSIFIED'))
);
GO

CREATE TABLE irb_stage.PDInput
(
    RUN_ID                 bigint NOT NULL,
    PROCESS_DATE           date NOT NULL,
    EXPOSURE_ID            varchar(100) NOT NULL,
    PD_BASE_TTC            decimal(19,12) NULL,
    PD_ASSIGNMENT_LEVEL    varchar(20) NULL,
    PD_POOL_OR_GRADE       varchar(100) NULL,
    SOURCE_SYSTEM          varchar(50) NOT NULL,
    SOURCE_RECORD_ID       varchar(150) NULL,
    CONSTRAINT PK_IRBPDInput PRIMARY KEY (RUN_ID, EXPOSURE_ID),
    CONSTRAINT CK_IRBPDInput_PD
        CHECK (PD_BASE_TTC IS NULL OR (PD_BASE_TTC >= 0 AND PD_BASE_TTC <= 1))
);
GO

CREATE TABLE irb_stage.LGDInput
(
    RUN_ID                 bigint NOT NULL,
    PROCESS_DATE           date NOT NULL,
    EXPOSURE_ID            varchar(100) NOT NULL,
    LGD_BE                 decimal(19,12) NULL,
    LGD_DT                 decimal(19,12) NULL,
    SOURCE_SYSTEM          varchar(50) NOT NULL,
    SOURCE_RECORD_ID       varchar(150) NULL,
    CONSTRAINT PK_IRBLGDInput PRIMARY KEY (RUN_ID, EXPOSURE_ID),
    CONSTRAINT CK_IRBLGDInput_BE
        CHECK (LGD_BE IS NULL OR (LGD_BE >= 0 AND LGD_BE <= 1)),
    CONSTRAINT CK_IRBLGDInput_DT
        CHECK (LGD_DT IS NULL OR (LGD_DT >= 0 AND LGD_DT <= 1))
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