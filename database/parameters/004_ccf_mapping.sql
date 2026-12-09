IF OBJECT_ID(N'irb_param.CCFMapping', N'U') IS NULL
BEGIN
    CREATE TABLE irb_param.CCFMapping
    (
        PARAMETER_VERSION      varchar(30) NOT NULL,
        PRODUCT_TYPE           varchar(50) NOT NULL,
        ERA_CONTRACT_TYPE      varchar(20) NOT NULL,
        CCF                    decimal(9,8) NOT NULL,
        APPROVAL_STATUS        varchar(20) NOT NULL
            CONSTRAINT DF_CCFMapping_ApprovalStatus DEFAULT ('PENDING_VALIDATION'),
        SOURCE_REFERENCE       nvarchar(500) NULL,
        CREATED_AT             datetime2(0) NOT NULL
            CONSTRAINT DF_CCFMapping_CreatedAt DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT PK_CCFMapping
            PRIMARY KEY (PARAMETER_VERSION, PRODUCT_TYPE, ERA_CONTRACT_TYPE),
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
        ERA_CONTRACT_TYPE,
        CCF,
        APPROVAL_STATUS,
        SOURCE_REFERENCE
    )
    SELECT
        'INITIAL',
        v.PRODUCT_TYPE,
        v.ERA_CONTRACT_TYPE,
        v.CCF,
        'PENDING_VALIDATION',
        N'User-provided off-balance CCF mapping'
    FROM
    (
        VALUES
    ('ISSUANCE_LC_LADING', 'LC_AIPC', 0.2),
    ('ISSUANCE_LC_LADING', 'LC_ILC0', 0.2),
    ('ISSUANCE_LC_LADING', 'LC_ILC1', 0.2),
    ('ISSUANCE_LC_LADING', 'LC_ILC5', 0.2),
    ('SIGNED_LC_ACCEPTANCE', 'LC_IB02', 1.0),
    ('SIGNED_LC_ACCEPTANCE', 'LC_TF012', 1.0),
    ('GUARANTEE_50%', 'LC_SG00', 0.5),
    ('GUARANTEE_50%', 'LC_BLBD', 0.5),
    ('GUARANTEE_50%', 'LC_BLBH', 0.5),
    ('GUARANTEE_50%', 'LC_BLDD', 0.5),
    ('GUARANTEE_50%', 'LC_BLDT', 0.5),
    ('GUARANTEE_50%', 'LC_BLDU', 0.5),
    ('GUARANTEE_50%', 'LC_BLHD', 0.5),
    ('GUARANTEE_50%', 'LC_BLKD', 0.5),
    ('GUARANTEE_50%', 'LC_BLKH', 0.5),
    ('GUARANTEE_50%', 'LC_BLRE', 0.5),
    ('GUARANTEE_50%', 'LC_BLTH', 0.5),
    ('GUARANTEE_50%', 'LC_BLTU', 0.5),
    ('GUARANTEE_50%', 'LC_BLUD', 0.5),
    ('GUARANTEE_50%', 'LC_B902', 0.5),
    ('GUARANTEE_100%', 'LC_BLTD', 1.0),
    ('GUARANTEE_100%', 'LC_BLTT', 1.0),
    ('GUARANTEE_100%', 'LC_BLVD', 1.0),
    ('GUARANTEE_100%', 'LC_BLVV', 1.0),
    ('GUARANTEE_100%', 'LC_LCUT', 1.0),
    ('GUARANTEE_50%', 'LC_B8ZB', 0.5),
    ('SIGNED_LC_ACCEPTANCE', 'LC_ILC6', 1.0),
    ('SIGNED_LC_ACCEPTANCE', 'LC_IB06', 1.0),
    ('SIGNED_LC_ACCEPTANCE', 'LC_IB07', 1.0),
    ('SIGNED_LC_ACCEPTANCE', 'LC_GL08', 1.0),
    ('GUARANTEE_100%', 'LC_B410', 1.0)
    ) AS v(PRODUCT_TYPE, ERA_CONTRACT_TYPE, CCF);
END;
GO
