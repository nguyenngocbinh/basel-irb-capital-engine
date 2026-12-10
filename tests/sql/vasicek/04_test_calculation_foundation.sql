SET NOCOUNT ON;
SET XACT_ABORT ON;

IF OBJECT_ID(N'irb_control.EngineRun', N'U') IS NULL
    THROW 52101, 'EngineRun table is missing.', 1;

IF OBJECT_ID(N'irb_control.RunInputManifest', N'U') IS NULL
    THROW 52102, 'RunInputManifest table is missing.', 1;

IF OBJECT_ID(N'irb_control.RunParameterManifest', N'U') IS NULL
    THROW 52103, 'RunParameterManifest table is missing.', 1;

IF OBJECT_ID(N'irb_param.PDFloor', N'U') IS NULL
    THROW 52104, 'PDFloor parameter table is missing.', 1;

IF OBJECT_ID(N'irb_calc.VasicekRiskAnalytics', N'U') IS NULL
    THROW 52105, 'VasicekRiskAnalytics result table is missing.', 1;

IF NOT EXISTS
(
    SELECT 1
    FROM sys.check_constraints
    WHERE parent_object_id = OBJECT_ID(N'irb_param.PDFloor')
      AND name = N'CK_PDFloor_Approval'
)
    THROW 52106, 'PDFloor approval constraint is missing.', 1;

IF NOT EXISTS
(
    SELECT 1
    FROM sys.foreign_keys
    WHERE parent_object_id = OBJECT_ID(N'irb_calc.VasicekRiskAnalytics')
      AND referenced_object_id = OBJECT_ID(N'irb_control.EngineRun')
)
    THROW 52107, 'Calculation result must reference EngineRun.', 1;

PRINT 'PASS: calculation foundation objects and constraints are available.';
