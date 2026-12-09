# Data contracts

Every input contract must specify:

- Business definition and regulatory purpose.
- Source system, schema, table, and field.
- Grain and business key.
- Effective date / process date semantics.
- Data type, unit, currency, range, nullability, and valid values.
- Transformation and assignment logic.
- Reconciliation and completeness controls.
- Lineage and source snapshot identifier.

Minimum common keys to assess are `PROCESS_DATE`, exposure identifier, customer/obligor identifier, pool or grade, and methodology / parameter version. The final key contract must be based on verified source metadata rather than assumed names.
