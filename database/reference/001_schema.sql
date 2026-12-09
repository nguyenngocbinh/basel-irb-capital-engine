IF SCHEMA_ID(N'irb_ref') IS NULL EXEC(N'CREATE SCHEMA irb_ref');
IF SCHEMA_ID(N'irb_stage') IS NULL EXEC(N'CREATE SCHEMA irb_stage');
IF SCHEMA_ID(N'irb_param') IS NULL EXEC(N'CREATE SCHEMA irb_param');
IF SCHEMA_ID(N'irb_calc') IS NULL EXEC(N'CREATE SCHEMA irb_calc');
IF SCHEMA_ID(N'irb_control') IS NULL EXEC(N'CREATE SCHEMA irb_control');
GO

CREATE TABLE irb_control.EngineRun
(
    RUN_ID                 bigint IDENTITY(1,1) NOT NULL
        CONSTRAINT PK_EngineRun PRIMARY KEY,
    PROCESS_DATE           date NOT NULL,
    METHODOLOGY_VERSION    varchar(30) NOT NULL,
    PARAMETER_VERSION      varchar(30) NULL,
    RUN_STATUS             varchar(20) NOT NULL
        CONSTRAINT DF_EngineRun_Status DEFAULT ('CREATED'),
    CREATED_AT             datetime2(0) NOT NULL
        CONSTRAINT DF_EngineRun_CreatedAt DEFAULT (SYSUTCDATETIME()),
    COMPLETED_AT           datetime2(0) NULL,
    CONSTRAINT CK_EngineRun_Status
        CHECK (RUN_STATUS IN ('CREATED', 'VALIDATING', 'VALIDATED', 'CALCULATING', 'SUCCEEDED', 'FAILED'))
);
GO