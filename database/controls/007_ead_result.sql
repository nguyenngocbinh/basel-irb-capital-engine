IF OBJECT_ID(N'irb_calc.EADResult', N'U') IS NULL
BEGIN
    CREATE TABLE irb_calc.EADResult
    (
        RUN_ID                       bigint NOT NULL,
        PROCESS_DATE                 date NOT NULL,
        EXPOSURE_ID                  varchar(100) NOT NULL,
        ACCOUNT_ID                   varchar(100) NOT NULL,
        CUSTOMER_ID                  varchar(100) NULL,
        EXPOSURE_CLASS               varchar(30) NOT NULL,
        IRB_APPROACH                  varchar(10) NULL,
        DEFAULT_FLAG                 bit NULL,
        CURRENCY_CODE                char(3) NOT NULL,
        ON_BALANCE_EAD                decimal(28,4) NOT NULL,
        OFF_BALANCE_NOMINAL_AMOUNT    decimal(28,4) NOT NULL,
        OFF_BALANCE_CREDIT_EQUIVALENT decimal(28,4) NOT NULL,
        TOTAL_EAD                    decimal(28,4) NOT NULL,
        OFF_BALANCE_CONTRACT_COUNT    bigint NOT NULL,
        EAD_METHOD                   varchar(50) NOT NULL,
        METHODOLOGY_VERSION          varchar(30) NOT NULL,
        PARAMETER_VERSION            varchar(30) NOT NULL,
        CALCULATED_AT                datetime2(0) NOT NULL
            CONSTRAINT DF_EADResult_CalculatedAt DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT PK_EADResult PRIMARY KEY (RUN_ID, EXPOSURE_ID),
        CONSTRAINT FK_EADResult_EngineRun
            FOREIGN KEY (RUN_ID) REFERENCES irb_control.EngineRun(RUN_ID),
        CONSTRAINT CK_EADResult_Amounts
            CHECK
            (
                ON_BALANCE_EAD >= 0
                AND OFF_BALANCE_NOMINAL_AMOUNT >= 0
                AND OFF_BALANCE_CREDIT_EQUIVALENT >= 0
                AND TOTAL_EAD >= 0
                AND TOTAL_EAD = ON_BALANCE_EAD + OFF_BALANCE_CREDIT_EQUIVALENT
            ),
        CONSTRAINT CK_EADResult_Method
            CHECK (EAD_METHOD = 'ON_BALANCE_PLUS_CCF_OFF_BALANCE')
    );

    CREATE INDEX IX_EADResult_Portfolio
        ON irb_calc.EADResult (RUN_ID, EXPOSURE_CLASS, IRB_APPROACH)
        INCLUDE (CURRENCY_CODE, TOTAL_EAD, ON_BALANCE_EAD, OFF_BALANCE_CREDIT_EQUIVALENT, DEFAULT_FLAG);
END;
GO
