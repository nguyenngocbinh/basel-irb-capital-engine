IF OBJECT_ID(N'irb_stage.CustomerDefault', N'U') IS NOT NULL
BEGIN
    IF EXISTS
    (
        SELECT 1
        FROM sys.indexes
        WHERE object_id = OBJECT_ID(N'irb_stage.CustomerDefault')
          AND name = N'IX_CustomerDefault_ProcessDate'
    )
        DROP INDEX IX_CustomerDefault_ProcessDate
            ON irb_stage.CustomerDefault;

    IF COL_LENGTH(N'irb_stage.CustomerDefault', N'DEFAULT_FLAG_12M') IS NOT NULL
        ALTER TABLE irb_stage.CustomerDefault
            DROP COLUMN DEFAULT_FLAG_12M;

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
            INCLUDE (RUN_ID, DEFAULT_FLAG_CURR);
    END;
END;
GO
