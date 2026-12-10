# Basel IRB Capital Engine

An independent SQL Server-based engine for credit-risk regulatory capital calculations under the Basel IRB framework and applicable State Bank of Vietnam regulations.

> **Status:** Methodology and architecture foundation. This repository is not yet a regulatory production calculator. Parameter definitions, exposure classification, eligibility, floors, default treatment, and formulas must be approved and validated before production use.

## Scope

The engine is designed to separate regulatory IRB calculations from IFRS 9 expected credit loss (ECL) calculations.

Planned capabilities:

- Exposure classification and IRB approach eligibility.
- Probability of default (PD) estimation, calibration, floors, and validation.
- Loss given default (LGD), including long-run and downturn estimates.
- Exposure at default (EAD) and credit conversion factors (CCF).
- Retail and corporate regulatory calculation paths.
- Expected loss (EL), capital requirement (K), and risk-weighted assets (RWA).
- Data quality controls, parameter governance, reproducible runs, and audit lineage.

## Methodology principles

1. Regulatory calculations must follow the applicable regulation and approved internal methodology.
2. Retail and corporate exposure classes must use separate calculation paths where required.
3. IFRS 9 PD/LGD/EAD outputs are not automatically regulatory IRB parameters. Reuse requires documented evidence of compatibility and regulatory requirements.
4. Parameter floors, margins of conservatism (MoC), downturn adjustments, maturity treatment, default treatment, and eligibility rules must be explicit and versioned.
5. No calculation should silently substitute a missing regulatory input with a proxy.
6. Every run should preserve process date, methodology version, input snapshot identifiers, parameter version, validation results, and calculation status.

## Repository layout

```text
docs/
  methodology/       Methodology decisions and calculation specifications
  regulatory/        Regulatory mapping and interpretation register
  data-dictionary/   Input/output contracts and definitions
database/
  reference/         Regulatory classifications and controlled reference data
  staging/           Input landing and normalization
  parameters/        PD, LGD, EAD and related parameter objects
  calculations/      Retail, corporate, EL and capital calculations
  controls/          Data quality and reconciliation procedures
config/              Environment-independent configuration examples
```

## Data architecture

- Engine schemas and table contracts: [Schema, view and input data catalogue](docs/data-dictionary/schema-view-inputs.md).
- Engine staging schemas: `irb_ref`, `irb_stage`, `irb_param`, `irb_calc`, `irb_control`.
- Portfolio EL input integration currently references external source databases. These source objects are documented separately from repository-owned objects; see the catalogue for source-to-target lineage and outstanding metadata checks.

## Initial implementation boundaries

The initial foundation intentionally does not implement production formulas for K, RWA, EAD, or defaulted exposures. Those calculations depend on methodology decisions and verified regulatory mappings.

## Development workflow

- Work on feature branches.
- Open pull requests for review.
- Do not commit directly to `main`.
- Keep comments in code focused on explaining non-obvious logic, not narrating changes.
- Use Segoe UI as the default font in documents and presentation assets.

## Technology

- Database: Microsoft SQL Server / T-SQL.
- Documentation: Markdown.
- Tests: SQL-based checks, with CI validation to be added as the SQL implementation matures.

## Regulatory baseline

The initial regulatory mapping is intended to cover Circular 14/2025/TT-NHNN and its applicable amendments or replacement instruments. The exact article-level mapping and interpretation must be reviewed against the official, effective legal text before any regulatory result is labelled compliant.

## Disclaimer

This repository is an engineering implementation project. It does not itself establish regulatory approval, model validation, or permission to use the IRB approach.
