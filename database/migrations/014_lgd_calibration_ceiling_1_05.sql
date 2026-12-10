IF OBJECT_ID(N'irb_param.LGDCalibration', N'U') IS NULL
    THROW 52650, 'LGDCalibration table is missing.', 1;
GO

IF EXISTS
(
    SELECT 1
    FROM sys.check_constraints
    WHERE parent_object_id = OBJECT_ID(N'irb_param.LGDCalibration')
      AND name = N'CK_LGDCalibration_BE'
)
    ALTER TABLE irb_param.LGDCalibration DROP CONSTRAINT CK_LGDCalibration_BE;
GO

IF EXISTS
(
    SELECT 1
    FROM sys.check_constraints
    WHERE parent_object_id = OBJECT_ID(N'irb_param.LGDCalibration')
      AND name = N'CK_LGDCalibration_DT'
)
    ALTER TABLE irb_param.LGDCalibration DROP CONSTRAINT CK_LGDCalibration_DT;
GO

IF EXISTS
(
    SELECT 1
    FROM sys.check_constraints
    WHERE parent_object_id = OBJECT_ID(N'irb_param.LGDCalibration')
      AND name = N'CK_LGDCalibration_Regulatory'
)
    ALTER TABLE irb_param.LGDCalibration DROP CONSTRAINT CK_LGDCalibration_Regulatory;
GO

ALTER TABLE irb_param.LGDCalibration
ADD CONSTRAINT CK_LGDCalibration_BE
    CHECK (LGD_BE >= 0 AND LGD_BE <= 1.05);
GO

ALTER TABLE irb_param.LGDCalibration
ADD CONSTRAINT CK_LGDCalibration_DT
    CHECK (LGD_DT >= 0 AND LGD_DT <= 1.05);
GO

ALTER TABLE irb_param.LGDCalibration
ADD CONSTRAINT CK_LGDCalibration_Regulatory
    CHECK (LGD_REGULATORY IS NULL OR (LGD_REGULATORY >= 0 AND LGD_REGULATORY <= 1.05));
GO
