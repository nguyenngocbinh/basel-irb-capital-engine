SET NOCOUNT ON;

IF OBJECT_ID(N'irb_param.CCFMapping', N'U') IS NULL
    THROW 51940, 'CCF mapping table does not exist.', 1;

IF EXISTS
(
    SELECT 1
    FROM irb_param.CCFMapping
    WHERE CCF < 0 OR CCF > 1 OR CCF IS NULL
)
    THROW 51941, 'CCF mapping contains an invalid CCF value.', 1;

IF EXISTS
(
    SELECT 1
    FROM irb_param.CCFMapping
    GROUP BY PARAMETER_VERSION, PRODUCT_TYPE, ERA_CONTRACT_TYPE
    HAVING COUNT_BIG(*) > 1
)
    THROW 51942, 'CCF mapping contains duplicate parameter, product, and contract type keys.', 1;

IF (SELECT COUNT_BIG(*) FROM irb_param.CCFMapping WHERE PARAMETER_VERSION = 'INITIAL') <> 31
    THROW 51944, 'Initial CCF mapping must contain all 31 supplied contract types.', 1;

IF EXISTS
(
    SELECT 1
    FROM irb_param.CCFMapping
    WHERE PARAMETER_VERSION = 'INITIAL'
      AND APPROVAL_STATUS <> 'PENDING_VALIDATION'
)
    THROW 51943, 'Initial user-provided CCF rows must remain pending validation.', 1;

SELECT
    PARAMETER_VERSION,
    PRODUCT_TYPE,
    ERA_CONTRACT_TYPE,
    CCF,
    APPROVAL_STATUS
FROM irb_param.CCFMapping
WHERE PARAMETER_VERSION = 'INITIAL'
ORDER BY PRODUCT_TYPE, ERA_CONTRACT_TYPE;
GO
