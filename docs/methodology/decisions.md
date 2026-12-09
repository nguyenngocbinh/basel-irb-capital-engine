# Methodology decision log

| Topic | Current position | Status | Open evidence / decision |
|---|---|---|---|
| Engine boundary | Independent from IFRS 9 ECL | CONFIRMED_INTERNAL | Reuse of source parameters requires compatibility evidence |
| Regulatory baseline | Circular 14/2025/TT-NHNN | PROPOSED | Verify effective official text and amendments |
| Approach | Retail AIRB and Corporate IRB handled separately | CONFIRMED_INTERNAL | Confirm exposure-class eligibility and approach eligibility |
| PD source | Internal PD BASE IFRS 9, described as TTC / long-run average | PROPOSED | Confirm assignment grain, history, calibration, MoC and validation |
| PD assignment | Corporate by grade; Retail by pool is the working regulatory design | PROPOSED | Confirm actual source data contract and pool construction |
| PD floors | Corporate 0.05%; QRRE 0.10%; Other Retail 0.05%; Home Mortgage 0.05% were proposed | PROPOSED | Verify exact regulatory scope and application |
| LGD source | `LGD_BE` = long-run average; `LGD_DT` = downturn calibrated | CONFIRMED_INTERNAL | Verify economic loss definition, discounting, workout data, MoC and source grain |
| Collateral | No confirmed account-level collateral data | CONFIRMED_INTERNAL | Home mortgage and collateral-dependent LGD treatment unresolved |
| EAD | Deferred | DEFERRED | Define data contract and CCF/EAD methodology in later phase |
| Maturity | Follow applicable Circular 14 treatment | PROPOSED | Verify corporate and retail formulas and required fields |
| Default | Separate defaulted-exposure path required | PROPOSED | Confirm default flag/definition and ELBE approach |
| K / RWA | Excluded from production implementation until inputs and formulas are approved | DEFERRED | Complete regulatory mapping and tests |
