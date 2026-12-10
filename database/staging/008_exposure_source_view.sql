SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER VIEW irb_stage.vw_ExposureSource
AS
SELECT
    b.PROCESS_DATE,
    b.CUSTOMER_ID,
    b.CONTRACT_ID,
    CASE
        WHEN UPPER(LTRIM(RTRIM(CONVERT(varchar(20), b.MODUL)))) <> 'CC'
            THEN CONVERT(varchar(100), b.CONTRACT_ID)
        ELSE REPLACE(CONVERT(varchar(100), v.ACCOUNT_NUMBER), 'A', '')
    END AS ACCOUNT_ID,
    CASE
        WHEN UPPER(LTRIM(RTRIM(CONVERT(varchar(20), b.MODUL)))) <> 'CC'
            THEN CONVERT(varchar(100), b.CONTRACT_ID)
        ELSE REPLACE(CONVERT(varchar(100), v.ACCOUNT_NUMBER), 'A', '')
    END AS EXPOSURE_ID,
    b.OPENING_DATE,
    b.EXPIRY_DATE,
    b.MOB,
    b.CUS_SEGMENT,
    b.MODUL,
    COALESCE(b.OS_AMOUNT, 0) AS OS_AMOUNT,
    b.SEGMENT_LV1,
    b.SEGMENT_LV2,
    b.DPD_CONTRACT,
    b.NHOM_NO_CONTRACT,
    b.CURRENT_GB,
    b.DEFAULT_FLAG,
    b.TAG_SBV,
    b.SEGMENT_LV3,
    CASE
        WHEN UPPER(LTRIM(RTRIM(CONVERT(varchar(20), b.MODUL)))) IN ('CL', 'LC')
            THEN SUBSTRING(CONVERT(varchar(100), b.CONTRACT_ID), 4, 4)
        ELSE NULL
    END AS PRODUCT_CODE
FROM [DEFAULT].[dbo].[ODR_CONTRACT_LEVEL_ECL] AS b
LEFT JOIN DMT.dbo.VISA028_CLEAN AS v
    ON b.PROCESS_DATE = v.PROCESS_DATE
   AND b.CONTRACT_ID = v.CARD_NUMBER
   AND b.CUSTOMER_ID = v.CUSTOMER_ID
WHERE b.SEGMENT_LV1 IN (
        'bigcorp 1',
        'bigcorp 2',
        'upper 1',
        'upper 2',
        'medium 1',
        'medium 2',
        'micro',
        'small',
        'micro sme'
    )
  AND b.MODUL IN ('cl', 'lc_bl', 'cc')
  AND b.SEGMENT_LV2 <> 'Shopee'
  AND NOT (
        SUBSTRING(b.CONTRACT_ID, 4, 4) IN (
            'ODIP', 'ODIF', 'NOIV', 'NOIU', 'NOIP', 'B680',
            'OBS1', 'OBS2', 'L12S', 'L11M', 'L11S', 'L12M',
            'L10M', 'L10S'
        )
        OR (LEFT(b.CONTRACT_ID, 3) = '555' AND b.MODUL = 'CL')
    )
  AND (
        ISNULL(b.MODUL, '') <> 'lc_bl'
        OR EXISTS (
            SELECT 1
            FROM DMT..IFRS9_CTR_LC AS c
            WHERE c.PROCESS_DATE = b.PROCESS_DATE
              AND c.CONTRACT_ID = b.CONTRACT_ID
              AND c.GL_CODE < 999999998
              AND c.OS_AMOUNT > 0
              AND c.ACCOUNT_STATUS NOT IN ('S', 'C')
        )
    );
GO
