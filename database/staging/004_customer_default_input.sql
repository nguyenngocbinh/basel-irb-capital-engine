IF OBJECT_ID(N'irb_stage.CustomerDefault', N'U') IS NULL
BEGIN
    CREATE TABLE irb_stage.CustomerDefault
    (
        RUN_ID                 bigint NOT NULL,
        PROCESS_DATE           date NOT NULL,
        CUSTOMER_ID            varchar(100) NOT NULL,
        DEFAULT_FLAG_CURR      bit NOT NULL,
        DEFAULT_FLAG_12M       bit NOT NULL,
        SOURCE_SYSTEM          varchar(50) NOT NULL,
        SOURCE_OBJECT          nvarchar(256) NOT NULL,
        LOAD_AT                datetime2(0) NOT NULL
            CONSTRAINT DF_CustomerDefault_LoadAt DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT PK_CustomerDefault
            PRIMARY KEY (RUN_ID, CUSTOMER_ID),
        CONSTRAINT FK_CustomerDefault_EngineRun
            FOREIGN KEY (RUN_ID) REFERENCES irb_control.EngineRun(RUN_ID)
    );
END;
GO

IF NOT EXISTS
(
    SELECT 1
    FROM sys.indexes
    WHERE object_id = OBJECT_ID(N'irb_stage.CustomerDefault')
      AND name = N'IX_CustomerDefault_ProcessDate'
)
BEGIN
    CREATE INDEX IX_CustomerDefault_ProcessDate
        ON irb_stage.CustomerDefault (PROCESS_DATE, CUSTOMER_ID)
        INCLUDE (RUN_ID, DEFAULT_FLAG_CURR, DEFAULT_FLAG_12M);
END;
GO
