SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE irb_stage.usp_ValidatePortfolioELInputs
    @RUN_ID bigint
AS
BEGIN
    SET NOCOUNT ON;

    IF @RUN_ID IS NULL
        THROW 52441, 'RUN_ID is required.', 1;

    IF NOT EXISTS (SELECT 1 FROM irb_control.EngineRun WHERE RUN_ID=@RUN_ID)
        THROW 52442, 'RUN_ID does not exist.', 1;

    DECLARE
        @PD_COUNT bigint,
        @EXPOSURE_COUNT bigint,
        @LGD_COUNT bigint,
        @MISSING_LGD bigint,
        @EXTRA_LGD bigint,
        @MISSING_EXPOSURE bigint,
        @EXTRA_EXPOSURE bigint;

    SELECT @PD_COUNT=COUNT_BIG(*) FROM irb_stage.PDInput WHERE RUN_ID=@RUN_ID;
    SELECT @EXPOSURE_COUNT=COUNT_BIG(*) FROM irb_stage.Exposure WHERE RUN_ID=@RUN_ID;
    SELECT @LGD_COUNT=COUNT_BIG(*) FROM irb_stage.LGDInput WHERE RUN_ID=@RUN_ID;

    SELECT @MISSING_LGD=COUNT_BIG(*)
    FROM irb_stage.PDInput p
    LEFT JOIN irb_stage.LGDInput l
      ON l.RUN_ID=p.RUN_ID AND l.EXPOSURE_ID=p.EXPOSURE_ID
    WHERE p.RUN_ID=@RUN_ID AND l.EXPOSURE_ID IS NULL;

    SELECT @MISSING_EXPOSURE=COUNT_BIG(*)
    FROM irb_stage.PDInput p
    LEFT JOIN irb_stage.Exposure e
      ON e.RUN_ID=p.RUN_ID AND e.EXPOSURE_ID=p.EXPOSURE_ID
    WHERE p.RUN_ID=@RUN_ID AND e.EXPOSURE_ID IS NULL;

    SELECT @EXTRA_EXPOSURE=COUNT_BIG(*)
    FROM irb_stage.Exposure e
    LEFT JOIN irb_stage.PDInput p
      ON p.RUN_ID=e.RUN_ID AND p.EXPOSURE_ID=e.EXPOSURE_ID
    WHERE e.RUN_ID=@RUN_ID AND p.EXPOSURE_ID IS NULL;

    SELECT @EXTRA_LGD=COUNT_BIG(*)
    FROM irb_stage.LGDInput l
    LEFT JOIN irb_stage.PDInput p
      ON p.RUN_ID=l.RUN_ID AND p.EXPOSURE_ID=l.EXPOSURE_ID
    WHERE l.RUN_ID=@RUN_ID AND p.EXPOSURE_ID IS NULL;

    SELECT
        @RUN_ID AS RUN_ID,
        @PD_COUNT AS PD_COUNT,
        @EXPOSURE_COUNT AS EXPOSURE_COUNT,
        @LGD_COUNT AS LGD_COUNT,
        @MISSING_LGD AS MISSING_LGD_COUNT,
        @EXTRA_LGD AS EXTRA_LGD_COUNT,
        @MISSING_EXPOSURE AS MISSING_EXPOSURE_COUNT,
        @EXTRA_EXPOSURE AS EXTRA_EXPOSURE_COUNT;

    IF @PD_COUNT=0
        THROW 52443, 'PDInput is empty.', 1;

    IF @PD_COUNT<>@EXPOSURE_COUNT OR @MISSING_EXPOSURE>0 OR @EXTRA_EXPOSURE>0
        THROW 52444, 'Exposure account population does not reconcile one-to-one to PDInput population.', 1;

    IF @MISSING_LGD>0 OR @EXTRA_LGD>0 OR @LGD_COUNT<>@PD_COUNT
        THROW 52445, 'LGDInput does not reconcile one-to-one to the PDInput population.', 1;

    IF EXISTS
    (
        SELECT 1
        FROM irb_stage.PDInput p
        JOIN irb_stage.LGDInput l
          ON l.RUN_ID=p.RUN_ID AND l.EXPOSURE_ID=p.EXPOSURE_ID
        WHERE p.RUN_ID=@RUN_ID
          AND (p.ACCOUNT_ID<>l.ACCOUNT_ID OR p.CUSTOMER_ID<>l.CUSTOMER_ID)
    )
        THROW 52446, 'LGDInput account/customer mapping does not match PDInput.', 1;
END;
GO
