# IRB parameter framework

## PD

Separate the regulatory PD assignment and calibration design by exposure class. Corporate PD is to be mapped to the applicable obligor grade structure; Retail PD must follow the applicable pool-based requirements. The actual source grain and assignment rules remain to be verified.

The existing internal PD BASE IFRS 9 parameter has been described as TTC / long-run calibrated. This is useful source evidence but does not, by itself, establish IRB compliance. The engine must separately evidence the required historical default observations, representativeness, calibration, MoC, validation, and applicable minimum PD.

## LGD

The current source field semantics supplied for design are:

- `LGD_BE`: long-run average LGD (source field name retained).
- `LGD_DT`: downturn LGD calibrated using downturn-period loss data (source field name retained).

Canonical engine names should distinguish economic meaning from legacy source naming, for example `LGD_LONG_RUN` and `LGD_DOWNTURN`. Regulatory LGD is a derived parameter after applicable regulatory floors, collateral recognition, adjustments, and other requirements. Do not assume these source fields already satisfy every regulatory requirement.

Account-level collateral data is not currently confirmed. Any collateral-dependent treatment, particularly for home mortgage exposures, must remain unresolved until eligibility and data evidence are established.

## EAD

EAD is deferred to a later implementation phase. No EAD or RWA amount should be inferred from PD and LGD alone.

## Defaulted exposures

Defaulted exposures require a separate treatment and a distinct determination of the applicable defaulted-exposure parameters. Do not derive ELBE by simply relabelling a performing-exposure LGD or reusing an IFRS 9 in-default curve without validation.

## Capital

The engine may later expose a capital rate (K) as a parameter-level output, but it must be distinguished from capital amount and RWA. Do not label an analytical calculation as regulatory capital until all applicable inputs, eligibility, formulas, and controls have been approved.
