IF OBJECT_ID(N'irb_param.CCFMapping', N'U') IS NULL
BEGIN
    CREATE TABLE irb_param.CCFMapping
    (
        PARAMETER_VERSION      varchar(30) NOT NULL,
        PRODUCT_TYPE           varchar(50) NOT NULL,
        PRODUCT_CODE           varchar(20) NOT NULL,
        CCF                    decimal(9,8) NOT NULL,
        APPROVAL_STATUS        varchar(20) NOT NULL
            CONSTRAINT DF_CCFMapping_ApprovalStatus DEFAULT ('PENDING_VALIDATION'),
        SOURCE_REFERENCE       nvarchar(500) NULL,
        CREATED_AT             datetime2(0) NOT NULL
            CONSTRAINT DF_CCFMapping_CreatedAt DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT PK_CCFMapping
            PRIMARY KEY (PARAMETER_VERSION, PRODUCT_TYPE, PRODUCT_CODE),
        CONSTRAINT CK_CCFMapping_CCF
            CHECK (CCF >= 0 AND CCF <= 1),
        CONSTRAINT CK_CCFMapping_ApprovalStatus
            CHECK (APPROVAL_STATUS IN ('PENDING_VALIDATION', 'APPROVED', 'REJECTED'))
    );
END;
GO

IF NOT EXISTS
(
    SELECT 1
    FROM irb_param.CCFMapping
    WHERE PARAMETER_VERSION = 'INITIAL'
)
BEGIN
    INSERT INTO irb_param.CCFMapping
    (
        PARAMETER_VERSION,
        PRODUCT_TYPE,
        PRODUCT_CODE,
        CCF,
        APPROVAL_STATUS,
        SOURCE_REFERENCE
    )
    SELECT
        'INITIAL',
        v.PRODUCT_TYPE,
        v.PRODUCT_CODE,
        v.CCF,
        'PENDING_VALIDATION',
        N'User-provided PRODUCT_TYPE + PRODUCT_CODE CCF mapping; pending regulatory validation'
    FROM
    (
        VALUES
        ('ISSUANCE_LC_LADING', 'AIPC', 0.2),
        ('ISSUANCE_LC_LADING', 'ILC0', 0.2),
        ('ISSUANCE_LC_LADING', 'ILC1', 0.2),
        ('ISSUANCE_LC_LADING', 'ILC5', 0.2),
        ('SIGNED_LC_ACCEPTANCE', 'IB02', 1.0),
        ('SIGNED_LC_ACCEPTANCE', 'TF012', 1.0),
        ('GUARANTEE_50%', 'SG00', 0.5),
        ('GUARANTEE_50%', 'BLBD', 0.5),
        ('GUARANTEE_50%', 'BLBH', 0.5),
        ('GUARANTEE_50%', 'BLDD', 0.5),
        ('GUARANTEE_50%', 'BLDT', 0.5),
        ('GUARANTEE_50%', 'BLDU', 0.5),
        ('GUARANTEE_50%', 'BLHD', 0.5),
        ('GUARANTEE_50%', 'BLKD', 0.5),
        ('GUARANTEE_50%', 'BLKH', 0.5),
        ('GUARANTEE_50%', 'BLRE', 0.5),
        ('GUARANTEE_50%', 'BLTH', 0.5),
        ('GUARANTEE_50%', 'BLTU', 0.5),
        ('GUARANTEE_50%', 'BLUD', 0.5),
        ('GUARANTEE_50%', 'B902', 0.5),
        ('GUARANTEE_100%', 'BLTD', 1.0),
        ('GUARANTEE_100%', 'BLTT', 1.0),
        ('GUARANTEE_100%', 'BLVD', 1.0),
        ('GUARANTEE_100%', 'BLVV', 1.0),
        ('GUARANTEE_100%', 'LCUT', 1.0),
        ('GUARANTEE_50%', 'B8ZB', 0.5),
        ('SIGNED_LC_ACCEPTANCE', 'ILC6', 1.0),
        ('SIGNED_LC_ACCEPTANCE', 'IB06', 1.0),
        ('SIGNED_LC_ACCEPTANCE', 'IB07', 1.0),
        ('SIGNED_LC_ACCEPTANCE', 'GL08', 1.0),
        ('GUARANTEE_100%', 'B410', 1.0)
    ) AS v(PRODUCT_TYPE, PRODUCT_CODE, CCF);
END;
GO