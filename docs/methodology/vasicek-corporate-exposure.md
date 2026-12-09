# Vasicek Risk Analytics — Corporate Exposure

## 1. Scope

This document specifies the temporary Corporate exposure treatment used by the Vasicek Risk Analytics calculation.

The following pool names are classified as Corporate:

- `CORP_LARGE_LOAN`
- `CORP_MEDIUM_LOAN`
- `CORP_SMALL_LOAN`

These pools must not be classified as `OTHER_RETAIL`. Retail and Corporate exposures use separate Asset Correlation functions.

This is an interim calculation specification. It is not a statement that the exposure pools are eligible for a particular IRB approach or that the implementation is approved for regulatory production use.

## 2. Corporate Asset Correlation

For all three Corporate pools, temporarily apply the Basel Corporate Asset Correlation function:

\[
R(PD)=0.12\times\frac{1-e^{-50PD}}{1-e^{-50}}
+0.24\times\left(1-\frac{1-e^{-50PD}}{1-e^{-50}}\right)
\]

Where:

- \(PD\) is the account-level regulatory PD after applying the applicable PD floor.
- \(R\) is the Asset Correlation.
- The result ranges between 12% and 24% as PD varies.

The current interim treatment does not apply the Corporate SME size adjustment. That adjustment requires a validated SME classification and the relevant annual sales/turnover input. Pool names containing `SMALL` or `MEDIUM` are not, by themselves, sufficient evidence that an exposure qualifies for the regulatory SME adjustment.

## 3. Pool Mapping

| POOL_NAME | EXPOSURE_CLASS | Asset Correlation |
|---|---|---|
| `CORP_LARGE_LOAN` | `CORPORATE` | Corporate function |
| `CORP_MEDIUM_LOAN` | `CORPORATE` | Corporate function |
| `CORP_SMALL_LOAN` | `CORPORATE` | Corporate function |

The mapping is an implementation classification for this calculation. It does not replace regulatory exposure-classification and eligibility assessment.

## 4. PD Floor

The Corporate PD floor must be an explicit, governed parameter and must not be inferred from the Retail floor.

Until the Corporate PD floor is confirmed in the approved methodology, the implementation must document the configured value as provisional. The PD floor is applied before calculating Asset Correlation and conditional PD.

Defaulted accounts (`PD = 1`) follow the separate default treatment and are excluded from the non-default Vasicek transformation.

## 5. Vasicek Conditional PD and Capital

For non-defaulted Corporate accounts, calculate the conditional PD at the 99.9% confidence level:

\[
PD_{99.9}=\Phi\left(
\frac{\Phi^{-1}(PD)+\sqrt{R}\,\Phi^{-1}(0.999)}
{\sqrt{1-R}}
\right)
\]

The 75% conditional PD is retained as a comparative risk metric:

\[
PD_{75}=\Phi\left(
\frac{\Phi^{-1}(PD)+\sqrt{R}\,\Phi^{-1}(0.75)}
{\sqrt{1-R}}
\right)
\]

The interim capital component is calculated as:

\[
K=LGD\times(PD_{99.9}-PD)
\]

Calculate the result separately for the selected LGD measures (for example, Best Estimate and Downturn) as defined by the procedure input contract.

This specification covers the Vasicek unexpected-loss component only. It does not, by itself, implement the complete regulatory risk-weight function, maturity adjustment, scaling factor, exposure amount, or RWA calculation.

## 6. Implementation and Validation Notes

1. Validate that each source `POOL_NAME` belongs to an explicitly supported pool mapping.
2. Validate PD and LGD values are not NULL and lie within the permitted range.
3. Apply the PD floor only to non-defaulted accounts; preserve `PD = 1` for defaulted accounts.
4. Route Corporate pools to the Corporate Asset Correlation function and Retail pools to their applicable Retail functions.
5. Keep defaulted exposures in a separate calculation branch.
6. Record the methodology version and the configured PD floor for each run.
7. Do not apply SME size adjustment until the SME qualification rule and turnover data have been confirmed and validated.

## 7. Open Methodology Decisions

- Confirm the Corporate PD floor and its regulatory/internal policy basis.
- Confirm whether `CORP_MEDIUM_LOAN` and `CORP_SMALL_LOAN` represent borrower size bands, facility-size bands, or another segmentation.
- Determine whether reliable annual sales/turnover data and a regulatory SME qualification rule are available for the SME size adjustment.
- Confirm the applicable IRB approach and any additional regulatory requirements before extending this interim calculation to production capital/RWA.
