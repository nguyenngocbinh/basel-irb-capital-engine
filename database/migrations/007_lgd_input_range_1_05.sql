IF OBJECT_ID(N'irb_stage.LGDInput', N'U') IS NULL
    THROW 52430, 'LGDInput staging table is missing.', 1;
GO

IF EXISTS
(
    SELECT 1
    FROM sys.check_constraints
    WHERE parent_object_id = OBJECT_ID(N'irb_stage.LGDInput')
      AND name = N'CK_IRBLGDInput_BE'
)
    ALTER TABLE irb_stage.LGDInput DROP CONSTRAINT CK_IRBLGDInput_BE;
GO

IF EXISTS
(
    SELECT 1
    FROM sys.check_constraints
    WHERE parent_object_id = OBJECT_ID(N'irb_stage.LGDInput')
      AND name = N'CK_IRBLGDInput_DT'
)
    ALTER TABLE irb_stage.LGDInput DROP CONSTRAINT CK_IRBLGDInput_DT;
GO

ALTER TABLE irb_stage.LGDInput
    ADD CONSTRAINT CK_IRBLGDInput_BE
        CHECK (LGD_BE IS NULL OR (LGD_BE >= 0 AND LGD_BE <= 1.05));
GO

ALTER TABLE irb_stage.LGDInput
    ADD CONSTRAINT CK_IRBLGDInput_DT
        CHECK (LGD_DT IS NULL OR (LGD_DT >= 0 AND LGD_DT <= 1.05));
GO
