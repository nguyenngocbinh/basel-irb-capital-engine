# Database implementation

SQL objects will be separated by responsibility:

- `reference/`: controlled regulatory reference data and exposure classifications.
- `staging/`: source landing and normalization.
- `parameters/`: parameter snapshots and assignment.
- `calculations/`: calculation modules by exposure class and parameter.
- `controls/`: validation, reconciliation, and run controls.

Use schema-qualified object names, explicit data types and precision, deterministic run identifiers, and idempotent load patterns. Do not put external summary views inside calculation procedures unless the view is an intentional part of the procedure's contract.
