SET NOCOUNT ON;
DECLARE @Failures int = 0;

IF OBJECT_ID(N'irb_stage.Exposure', N'U') IS NULL
    SET @Failures += 1;
IF OBJECT_ID(N'irb_stage.PDInput', N'U') IS NULL
    SET @Failures += 1;
IF OBJECT_ID(N'irb_stage.LGDInput', N'U') IS NULL
    SET @Failures += 1;
IF OBJECT_ID(N'irb_control.EngineRun', N'U') IS NULL
    SET @Failures += 1;
IF OBJECT_ID(N'irb_control.ValidationIssue', N'U') IS NULL
    SET @Failures += 1;

IF @Failures > 0
    THROW 51000, 'IRB input contract objects are missing.', 1;

PRINT 'IRB input contract object checks passed.';
