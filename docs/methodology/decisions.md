# Methodology decision log

| Topic | Current position | Status | Open evidence / decision |
|---|---|---|---|
| Engine boundary | Independent from IFRS 9 ECL | CONFIRMED_INTERNAL | Reuse of source parameters requires compatibility evidence |
| Regulatory baseline | Circular 14/2025/TT-NHNN, effective 15 September 2025 | REGULATORY_VERIFIED | Confirm future amendments before each release |
| Approach | Retail and Corporate use separate IRB calculation paths | CONFIRMED_INTERNAL | Confirm asset-class eligibility and whether each portfolio is approved for AIRB/FIRB |
| PD source | Internal PD BASE IFRS 9, described as TTC / long-run average | PROPOSED | Confirm assignment grain, observed default-rate history, calibration, MoC and validation evidence |
| PD assignment | Corporate by obligor grade; Retail by pool | REGULATORY_VERIFIED | Confirm actual source data and documented pool construction |
| Corporate PD floor | Not recorded as a fixed value pending full review of Article 42 and instrument-specific requirements | PROPOSED | Verify exact floor and application |
| Retail PD floor | QRRE 0.10%; other Retail 0.05% | REGULATORY_VERIFIED | Map QRRE qualification under Article 38 and Article 50 |
| LGD source | `LGD_BE` = long-run average; `LGD_DT` = downturn calibrated | CONFIRMED_INTERNAL | Verify economic loss definition, discounting, workout/recovery data, MoC and source grain |
| Retail LGD floor | Higher of estimated LGD and the applicable floor; floor varies with eligible collateral treatment | REGULATORY_VERIFIED | Complete Article 51 mapping against collateral evidence and exposure subtype |
| Collateral | No confirmed account-level collateral data | CONFIRMED_INTERNAL | Home mortgage and collateral-dependent LGD treatment unresolved; do not assume the secured floor |
| EAD | Deferred from the current design phase | DEFERRED | Define data contract and applicable CCF/EAD methodology in later phase |
| Corporate maturity | M = 2.5 years under Article 48 | REGULATORY_VERIFIED | Check special product treatments and scope before applying |
| Retail maturity | Retail-specific calculation provisions; do not apply Corporate M=2.5 mechanically | REGULATORY_VERIFIED | Complete article-specific mapping for each Retail subtype |
| Default | Separate defaulted-exposure path required | PROPOSED | Confirm source default flag, regulatory definition, cure rules and ELBE treatment |
| K / RWA | Formula mapping must be separate by Retail subtype and Corporate | PROPOSED | Complete formula transcription, independent numerical benchmark and input requirements before coding |
