SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE irb_stage.usp_ValidateRegulatoryLGDInputs
    @RUN_ID bigint
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE
        @PROCESS_DATE date,
        @PARAMETER_VERSION varchar(30),
        @EXPOSURE_COUNT bigint,
        @LGD_COUNT bigint,
        @COLLATERAL_COUNT bigint,
        @ALLOCATION_COUNT bigint,
        @MANIFEST_LGD_COUNT bigint,
        @MANIFEST_COLLATERAL_COUNT bigint,
        @MANIFEST_ALLOCATION_COUNT bigint,
        @MANIFEST_LGD_PARAMETER_COUNT int,
        @LGD_PARAMETER_COUNT int;

    IF @RUN_ID IS NULL
        THROW 52901, 'RUN_ID is required.', 1;

    SELECT
        @PROCESS_DATE = PROCESS_DATE,
        @PARAMETER_VERSION = PARAMETER_VERSION
    FROM irb_control.EngineRun
    WHERE RUN_ID = @RUN_ID;

    IF @PROCESS_DATE IS NULL
        THROW 52902, 'RUN_ID does not exist or has no PROCESS_DATE.', 1;

    IF NULLIF(LTRIM(RTRIM(@PARAMETER_VERSION)), '') IS NULL
        THROW 52903, 'EngineRun must contain PARAMETER_VERSION.', 1;

    IF OBJECT_ID(N'irb_stage.Exposure', N'U') IS NULL
       OR OBJECT_ID(N'irb_stage.RegulatoryLGDInput', N'U') IS NULL
       OR OBJECT_ID(N'irb_stage.CollateralInput', N'U') IS NULL
       OR OBJECT_ID(N'irb_stage.CollateralAllocationInput', N'U') IS NULL
       OR OBJECT_ID(N'irb_param.LGDCalibration', N'U') IS NULL
       OR OBJECT_ID(N'irb_control.RunInputManifest', N'U') IS NULL
       OR OBJECT_ID(N'irb_control.RunParameterManifest', N'U') IS NULL
        THROW 52904, 'One or more regulatory LGD or collateral objects are missing.', 1;

    IF NOT EXISTS
    (
        SELECT 1
        FROM irb_control.RunInputManifest
        WHERE RUN_ID = @RUN_ID
          AND INPUT_NAME = 'REGULATORY_LGD_INPUT'
    )
       OR NOT EXISTS
    (
        SELECT 1
        FROM irb_control.RunInputManifest
        WHERE RUN_ID = @RUN_ID
          AND INPUT_NAME = 'COLLATERAL_INPUT'
    )
       OR NOT EXISTS
    (
        SELECT 1
        FROM irb_control.RunInputManifest
        WHERE RUN_ID = @RUN_ID
          AND INPUT_NAME = 'COLLATERAL_ALLOCATION_INPUT'
    )
        THROW 52905, 'Regulatory LGD, collateral and collateral allocation manifests are required, including zero-row populations.', 1;

    SELECT @EXPOSURE_COUNT = COUNT_BIG(*)
    FROM irb_stage.Exposure
    WHERE RUN_ID = @RUN_ID;

    SELECT @LGD_COUNT = COUNT_BIG(*)
    FROM irb_stage.RegulatoryLGDInput
    WHERE RUN_ID = @RUN_ID;

    SELECT @COLLATERAL_COUNT = COUNT_BIG(*)
    FROM irb_stage.CollateralInput
    WHERE RUN_ID = @RUN_ID;

    SELECT @ALLOCATION_COUNT = COUNT_BIG(*)
    FROM irb_stage.CollateralAllocationInput
    WHERE RUN_ID = @RUN_ID;

    SELECT @MANIFEST_LGD_COUNT = ROW_COUNT
    FROM irb_control.RunInputManifest
    WHERE RUN_ID = @RUN_ID
      AND INPUT_NAME = 'REGULATORY_LGD_INPUT';

    SELECT @MANIFEST_COLLATERAL_COUNT = ROW_COUNT
    FROM irb_control.RunInputManifest
    WHERE RUN_ID = @RUN_ID
      AND INPUT_NAME = 'COLLATERAL_INPUT';

    SELECT @MANIFEST_ALLOCATION_COUNT = ROW_COUNT
    FROM irb_control.RunInputManifest
    WHERE RUN_ID = @RUN_ID
      AND INPUT_NAME = 'COLLATERAL_ALLOCATION_INPUT';

    IF @EXPOSURE_COUNT = 0
        THROW 52906, 'No staged exposures exist for the supplied RUN_ID.', 1;

    IF @LGD_COUNT <> @EXPOSURE_COUNT
        THROW 52907, 'RegulatoryLGDInput must contain exactly one row per staged exposure.', 1;

    IF @MANIFEST_LGD_COUNT IS NULL OR @MANIFEST_LGD_COUNT <> @LGD_COUNT
       OR @MANIFEST_COLLATERAL_COUNT IS NULL OR @MANIFEST_COLLATERAL_COUNT <> @COLLATERAL_COUNT
       OR @MANIFEST_ALLOCATION_COUNT IS NULL OR @MANIFEST_ALLOCATION_COUNT <> @ALLOCATION_COUNT
        THROW 52908, 'Regulatory LGD or collateral input counts do not reconcile to run manifests.', 1;

    IF EXISTS
    (
        SELECT 1
        FROM irb_control.RunInputManifest
        WHERE RUN_ID = @RUN_ID
          AND INPUT_NAME = 'REGULATORY_LGD_INPUT'
          AND
          (
              DISTINCT_EXPOSURE_COUNT IS NULL
              OR DISTINCT_EXPOSURE_COUNT <> @EXPOSURE_COUNT
          )
    )
        THROW 52909, 'Regulatory LGD manifest distinct exposure count does not reconcile.', 1;

    IF EXISTS
    (
        SELECT 1
        FROM irb_control.RunInputManifest
        WHERE RUN_ID = @RUN_ID
          AND INPUT_NAME = 'COLLATERAL_ALLOCATION_INPUT'
          AND DISTINCT_EXPOSURE_COUNT IS NOT NULL
          AND DISTINCT_EXPOSURE_COUNT <>
              (
                  SELECT COUNT_BIG(DISTINCT EXPOSURE_ID)
                  FROM irb_stage.CollateralAllocationInput
                  WHERE RUN_ID = @RUN_ID
              )
    )
        THROW 52910, 'Collateral allocation manifest distinct exposure count does not reconcile.', 1;

    SELECT @MANIFEST_LGD_PARAMETER_COUNT = PARAMETER_COUNT
    FROM irb_control.RunParameterManifest
    WHERE RUN_ID = @RUN_ID
      AND PARAMETER_TYPE = 'LGD_REGULATORY'
      AND PARAMETER_VERSION = @PARAMETER_VERSION
      AND APPROVAL_STATUS = 'APPROVED'
      AND EFFECTIVE_DATE <= @PROCESS_DATE;

    SELECT @LGD_PARAMETER_COUNT = COUNT(*)
    FROM irb_param.LGDCalibration
    WHERE PARAMETER_VERSION = @PARAMETER_VERSION
      AND EFFECTIVE_FROM <= @PROCESS_DATE
      AND (EFFECTIVE_TO IS NULL OR EFFECTIVE_TO >= @PROCESS_DATE)
      AND APPROVAL_STATUS = 'APPROVED'
      AND LGD_REGULATORY IS NOT NULL;

    IF @MANIFEST_LGD_PARAMETER_COUNT IS NULL
       OR @MANIFEST_LGD_PARAMETER_COUNT <= 0
       OR @LGD_PARAMETER_COUNT <> @MANIFEST_LGD_PARAMETER_COUNT
        THROW 52911, 'Approved LGD_REGULATORY parameters do not reconcile to the run parameter manifest.', 1;

    IF EXISTS
    (
        SELECT 1
        FROM irb_stage.RegulatoryLGDInput AS l
        INNER JOIN irb_stage.Exposure AS e
            ON e.RUN_ID = l.RUN_ID
           AND e.EXPOSURE_ID = l.EXPOSURE_ID
        WHERE l.RUN_ID = @RUN_ID
          AND
          (
              l.PROCESS_DATE <> @PROCESS_DATE
              OR l.PARAMETER_VERSION <> @PARAMETER_VERSION
              OR l.ACCOUNT_ID <> e.ACCOUNT_ID
              OR l.EXPOSURE_CLASS <> e.EXPOSURE_CLASS
              OR NULLIF(LTRIM(RTRIM(l.ASSIGNMENT_LEVEL)), '') IS NULL
              OR NULLIF(LTRIM(RTRIM(l.ASSIGNMENT_KEY)), '') IS NULL
              OR NULLIF(LTRIM(RTRIM(l.COLLATERAL_TREATMENT)), '') IS NULL
              OR NULLIF(LTRIM(RTRIM(l.RULE_REFERENCE)), '') IS NULL
              OR NULLIF(LTRIM(RTRIM(l.EVIDENCE_REFERENCE)), '') IS NULL
              OR NULLIF(LTRIM(RTRIM(l.SOURCE_SYSTEM)), '') IS NULL
              OR NULLIF(LTRIM(RTRIM(l.SOURCE_RECORD_ID)), '') IS NULL
          )
    )
        THROW 52912, 'Regulatory LGD input contains inconsistent exposure keys, dates, versions or missing provenance.', 1;

    IF EXISTS
    (
        SELECT l.EXPOSURE_ID
        FROM irb_stage.RegulatoryLGDInput AS l
        INNER JOIN irb_param.LGDCalibration AS p
            ON p.PARAMETER_VERSION = l.PARAMETER_VERSION
           AND p.EXPOSURE_CLASS = l.EXPOSURE_CLASS
           AND p.ASSIGNMENT_LEVEL = l.ASSIGNMENT_LEVEL
           AND p.ASSIGNMENT_KEY = l.ASSIGNMENT_KEY
           AND p.EFFECTIVE_FROM <= @PROCESS_DATE
           AND (p.EFFECTIVE_TO IS NULL OR p.EFFECTIVE_TO >= @PROCESS_DATE)
           AND p.APPROVAL_STATUS = 'APPROVED'
           AND p.LGD_REGULATORY IS NOT NULL
        WHERE l.RUN_ID = @RUN_ID
        GROUP BY l.EXPOSURE_ID
        HAVING COUNT_BIG(*) > 1
    )
        THROW 52917, 'Regulatory LGD assignment has multiple active approved parameter rows.', 1;

    IF EXISTS
    (
        SELECT 1
        FROM irb_stage.RegulatoryLGDInput AS l
        LEFT JOIN irb_param.LGDCalibration AS p
            ON p.PARAMETER_VERSION = l.PARAMETER_VERSION
           AND p.EXPOSURE_CLASS = l.EXPOSURE_CLASS
           AND p.ASSIGNMENT_LEVEL = l.ASSIGNMENT_LEVEL
           AND p.ASSIGNMENT_KEY = l.ASSIGNMENT_KEY
           AND p.EFFECTIVE_FROM <= @PROCESS_DATE
           AND (p.EFFECTIVE_TO IS NULL OR p.EFFECTIVE_TO >= @PROCESS_DATE)
           AND p.APPROVAL_STATUS = 'APPROVED'
           AND p.LGD_REGULATORY IS NOT NULL
           AND p.LGD_REGULATORY = l.LGD_REGULATORY
           AND p.COLLATERAL_TREATMENT = l.COLLATERAL_TREATMENT
           AND p.EVIDENCE_REFERENCE = l.EVIDENCE_REFERENCE
        WHERE l.RUN_ID = @RUN_ID
          AND p.PARAMETER_VERSION IS NULL
    )
        THROW 52913, 'Regulatory LGD input does not match an active approved LGDCalibration assignment.', 1;

    IF EXISTS
    (
        SELECT 1
        FROM irb_stage.CollateralInput AS c
        WHERE c.RUN_ID = @RUN_ID
          AND
          (
              c.PROCESS_DATE <> @PROCESS_DATE
              OR c.VALUATION_DATE > @PROCESS_DATE
              OR NULLIF(LTRIM(RTRIM(c.COLLATERAL_TYPE)), '') IS NULL
              OR c.GROSS_MARKET_VALUE < 0
              OR NULLIF(LTRIM(RTRIM(c.CURRENCY_CODE)), '') IS NULL
              OR LEN(LTRIM(RTRIM(c.CURRENCY_CODE))) <> 3
              OR NULLIF(LTRIM(RTRIM(c.SOURCE_SYSTEM)), '') IS NULL
          )
    )
        THROW 52914, 'Collateral input contains an invalid valuation date, amount, currency or source.', 1;

    IF EXISTS
    (
        SELECT 1
        FROM irb_stage.CollateralAllocationInput AS a
        INNER JOIN irb_stage.CollateralInput AS c
            ON c.RUN_ID = a.RUN_ID
           AND c.COLLATERAL_ID = a.COLLATERAL_ID
        WHERE a.RUN_ID = @RUN_ID
          AND
          (
              a.CURRENCY_CODE <> c.CURRENCY_CODE
              OR NULLIF(LTRIM(RTRIM(a.CURRENCY_CODE)), '') IS NULL
              OR LEN(LTRIM(RTRIM(a.CURRENCY_CODE))) <> 3
              OR a.ALLOCATED_AMOUNT < 0
              OR NULLIF(LTRIM(RTRIM(a.SOURCE_SYSTEM)), '') IS NULL
          )
    )
        THROW 52915, 'Collateral allocation contains an invalid amount, currency or source.', 1;

    IF EXISTS
    (
        SELECT 1
        FROM irb_stage.CollateralAllocationInput AS a
        INNER JOIN irb_stage.CollateralInput AS c
            ON c.RUN_ID = a.RUN_ID
           AND c.COLLATERAL_ID = a.COLLATERAL_ID
        WHERE a.RUN_ID = @RUN_ID
        GROUP BY a.COLLATERAL_ID, c.GROSS_MARKET_VALUE
        HAVING SUM(a.ALLOCATED_AMOUNT) > c.GROSS_MARKET_VALUE
    )
        THROW 52916, 'Total allocated amount exceeds the gross market value of a collateral item.', 1;

    SELECT
        @RUN_ID AS RUN_ID,
        @PROCESS_DATE AS PROCESS_DATE,
        @EXPOSURE_COUNT AS EXPOSURE_COUNT,
        @LGD_COUNT AS REGULATORY_LGD_COUNT,
        @COLLATERAL_COUNT AS COLLATERAL_COUNT,
        @ALLOCATION_COUNT AS COLLATERAL_ALLOCATION_COUNT,
        @LGD_PARAMETER_COUNT AS APPROVED_LGD_REGULATORY_PARAMETER_COUNT,
        CAST('VALIDATED' AS varchar(20)) AS VALIDATION_STATUS;
END;
GO