# Methodology decision log

| Topic | Current position | Status | Open evidence / decision |
|---|---|---|---|
| Engine boundary | Independent from IFRS 9 ECL | CONFIRMED_INTERNAL | Reuse of source parameters requires compatibility evidence |
| Regulatory baseline | Circular 14/2025/TT-NHNN, effective 15 September 2025 | REGULATORY_VERIFIED | Confirm amendments before each release |
| Approach | Retail AIRB and Corporate IRB use separate calculation paths | CONFIRMED_INTERNAL | Confirm portfolio-level and asset-class eligibility, including required approval |
| PD source | Internal PD BASE IFRS 9, described as TTC / long-run average | PROPOSED | Confirm assignment grain, historical observed default rates, calibration, MoC and validation |
| PD assignment | Corporate by obligor grade; Retail by pool | REGULATORY_VERIFIED | Verify actual source assignment and documented pool construction |
| Retail PD floor | QRRE qualifying revolving retail exposures: 0.10%; other Retail exposures: 0.05% | REGULATORY_VERIFIED | Verify QRRE qualification and retail subtype classification |
| Corporate PD floor | Not fixed in this decision log | PROPOSED | Confirm Article 42 provisions and any applicable minimum before implementation |
| LGD source | `LGD_BE` = long-run average; `LGD_DT` = downturn calibrated | CONFIRMED_INTERNAL | Verify economic loss, default-weighting, discounting, workout/recovery data, MoC and source grain |
| Retail LGD floor | Depends on exposure subtype and eligible collateral status/value; unsecured qualifying QRRE floor 50%, other unsecured Retail floor 30% | REGULATORY_VERIFIED | Implement Article 51 full/partial collateral formulas only after collateral data contract is confirmed |
| Collateral | No confirmed account-level collateral data | CONFIRMED_INTERNAL | Mortgage secured floor cannot be applied without evidence of eligible collateral and qualifying conditions |
| Corporate LGD | Article 43 prescribed values and Article 44 collateral treatment require a separate path | PROPOSED | Complete all Corporate subtype and eligible CRM mappings before implementation |
| EAD | Deferred from the current design phase | DEFERRED | Define contract and applicable CCF/EAD methodology in later phase |
| Corporate maturity | M = 2.5 years under Article 48 | REGULATORY_VERIFIED | Check specific scope and exceptions before applying |
| Retail maturity | Do not apply Corporate M=2.5 mechanically | REGULATORY_VERIFIED | Retail formula mapping is distinct under Article 49 |
| Default | Separate defaulted-exposure path required | PROPOSED | Confirm default flag, regulatory definition, cure, and ELBE treatment |
| K / RWA | Separate formula paths by Retail subtype and Corporate exposure | PROPOSED | Complete formula transcription and numerical benchmark before SQL coding |
