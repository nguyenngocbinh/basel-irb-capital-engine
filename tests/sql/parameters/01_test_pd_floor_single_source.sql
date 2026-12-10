SET NOCOUNT ON;

IF OBJECT_ID(N'irb_param.PDCalibration', N'U') IS NULL
    THROW 52670, 'PDCalibration table is missing.', 1;

IF OBJECT_ID(N'irb_param.PDFloor', N'U') IS NULL
    THROW 52671, 'PDFloor table is missing.', 1;

IF COL_LENGTH(N'irb_param.PDCalibration', N'PD_FLOOR') IS NOT NULL
    THROW 52672, 'PDCalibration must not duplicate the PD_FLOOR parameter.', 1;

IF NOT EXISTS
(
    SELECT 1
    FROM sys.columns
    WHERE object_id = OBJECT_ID(N'irb_param.PDFloor')
      AND name = N'PD_FLOOR'
)
    THROW 52673, 'PDFloor must own the PD_FLOOR value.', 1;

PRINT 'PASS: PDFloor is the single PD floor parameter source.';
