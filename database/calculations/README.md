# Calculation layer

Calculation procedures will be added only after the regulatory mapping and internal methodology have been signed off.

The initial contract separates:

- Exposure class and approach eligibility.
- Parameter assignment.
- Performing exposures.
- Defaulted exposures.
- EL and capital rate.
- EAD and RWA, deferred to a later phase.

Every procedure must accept an explicit `RUN_ID`, use one immutable input snapshot, and write outputs that can be reproduced using the stored methodology and parameter versions.