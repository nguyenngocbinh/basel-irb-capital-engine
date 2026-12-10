SET NOCOUNT ON;
SET XACT_ABORT ON;

IF OBJECT_ID(N'irb_control.usp_RegisterRunParameterManifests', N'P') IS NULL
    THROW 52901, 'Run parameter manifest registration procedure is missing.', 1;

IF NOT EXISTS
(
    SELECT 1
    FROM sys.parameters AS p
    WHERE p.object_id = OBJECT_ID(N'irb_control.usp_RegisterRunParameterManifests')
      AND p.name = N'@RUN_ID'
      AND TYPE_NAME(p.user_type_id) = N'bigint'
)
    THROW 52902, 'Manifest registration procedure must accept @RUN_ID bigint.', 1;

IF EXISTS
(
    SELECT 1
    FROM sys.parameters AS p
    WHERE p.object_id = OBJECT_ID(N'irb_control.usp_RegisterRunParameterManifests')
      AND p.parameter_id > 0
      AND p.name <> N'@RUN_ID'
)
    THROW 52903, 'Manifest registration procedure must resolve run metadata internally.', 1;

DECLARE @DEFINITION nvarchar(max) =
    OBJECT_DEFINITION(OBJECT_ID(N'irb_control.usp_RegisterRunParameterManifests'));

IF @DEFINITION IS NULL
   OR @DEFINITION NOT LIKE '%irb_param.PDFloor%'
   OR @DEFINITION NOT LIKE '%irb_param.CCFMapping%'
   OR @DEFINITION NOT LIKE '%irb_control.RunParameterManifest%'
   OR @DEFINITION NOT LIKE '%irb_control.RunInputManifest%'
   OR @DEFINITION NOT LIKE '%APPROVED%'
   OR @DEFINITION NOT LIKE '%HOLDLOCK%'
   OR @DEFINITION NOT LIKE '%52812%'
   OR @DEFINITION NOT LIKE '%52813%'
   OR @DEFINITION NOT LIKE '%52814%'
   OR @DEFINITION NOT LIKE '%52815%'
   OR @DEFINITION NOT LIKE '%PROCESS_DATE <> @PROCESS_DATE%'
   OR @DEFINITION NOT LIKE '%PARAMETER_VERSION <> @PARAMETER_VERSION%'
   OR @DEFINITION NOT LIKE '%@MANIFEST_OFF_BALANCE_DISTINCT_ACCOUNT_COUNT IS NULL%'
    THROW 52904, 'Manifest registration procedure is missing required parameter, approval, locking or immutability controls.', 1;

PRINT 'PASS: run parameter manifest registration contract is available.';
