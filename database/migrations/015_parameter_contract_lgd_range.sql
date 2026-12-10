IF OBJECT_ID(N'irb_param.PDCalibration', N'U') IS NULL
    THROW 52660, 'PDCalibration table is missing.', 1;
GO

IF COL_LENGTH(N'irb_param.PDCalibration', N'PD_FLOOR') IS NOT NULL
BEGIN
    IF EXISTS
    (
        SELECT 1
        FROM irb_param.PDCalibration
        WHERE PD_FLOOR IS NOT NULL
    )
        THROW 52661, 'PDCalibration.PD_FLOOR contains values. Export and reconcile them before removing the duplicate column.', 1;

    IF EXISTS
    (
        SELECT 1
        FROM sys.check_constraints
        WHERE parent_object_id = OBJECT_ID(N'irb_param.PDCalibration')
          AND name = N'CK_PDCalibration_Floor'
    )
        ALTER TABLE irb_param.PDCalibration
            DROP CONSTRAINT CK_PDCalibration_Floor;

    ALTER TABLE irb_param.PDCalibration
        DROP COLUMN PD_FLOOR;
END;
GO

IF OBJECT_ID(N'irb_stage.RegulatoryLGDInput', N'U') IS NULL
    THROW 52662, 'RegulatoryLGDInput table is missing.', 1;
GO

IF EXISTS
(
    SELECT 1
    FROM sys.check_constraints
    WHERE parent_object_id = OBJECT_ID(N'irb_stage.RegulatoryLGDInput')
      AND name = N'CK_RegulatoryLGDInput_LGD'
      AND definition NOT LIKE N'%1.05%'
)
    ALTER TABLE irb_stage.RegulatoryLGDInput
        DROP CONSTRAINT CK_RegulatoryLGDInput_LGD;
GO

IF NOT EXISTS
(
    SELECT 1
    FROM sys.check_constraints
    WHERE parent_object_id = OBJECT_ID(N'irb_stage.RegulatoryLGDInput')
      AND name = N'CK_RegulatoryLGDInput_LGD'
)
BEGIN
    ALTER TABLE irb_stage.RegulatoryLGDInput
        WITH CHECK ADD CONSTRAINT CK_RegulatoryLGDInput_LGD
        CHECK (LGD_REGULATORY >= 0 AND LGD_REGULATORY <= 1.05);

    ALTER TABLE irb_stage.RegulatoryLGDInput
        CHECK CONSTRAINT CK_RegulatoryLGDInput_LGD;
END;
GO
