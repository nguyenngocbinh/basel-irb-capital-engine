SET NOCOUNT ON;

DECLARE @TABLE_ID int = OBJECT_ID(N'irb_param.LGDCalibration', N'U');

IF @TABLE_ID IS NULL
    THROW 52651, 'LGDCalibration table is missing.', 1;

IF NOT EXISTS
(
    SELECT 1
    FROM sys.check_constraints
    WHERE parent_object_id = @TABLE_ID
      AND name = N'CK_LGDCalibration_BE'
      AND definition LIKE N'%1.05%'
)
    THROW 52652, 'LGD_BE constraint must allow values up to 1.05.', 1;

IF NOT EXISTS
(
    SELECT 1
    FROM sys.check_constraints
    WHERE parent_object_id = @TABLE_ID
      AND name = N'CK_LGDCalibration_DT'
      AND definition LIKE N'%1.05%'
)
    THROW 52653, 'LGD_DT constraint must allow values up to 1.05.', 1;

IF NOT EXISTS
(
    SELECT 1
    FROM sys.check_constraints
    WHERE parent_object_id = @TABLE_ID
      AND name = N'CK_LGDCalibration_Regulatory'
      AND definition LIKE N'%1.05%'
)
    THROW 52654, 'LGD_REGULATORY constraint must allow values up to 1.05.', 1;

PRINT 'PASS: LGDCalibration constraints allow LGD values up to 1.05.';
