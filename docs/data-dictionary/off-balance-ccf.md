# Off-balance exposure and CCF input contract

## Source mapping

The initial mapping is loaded into `irb_param.CCFMapping` under parameter version `INITIAL`. All supplied rows are marked `PENDING_VALIDATION`; they must not be used for a regulatory capital run until the mapping has been reviewed and approved against the applicable NHNN/Basel requirements and internal policy.

The mapping key is `PARAMETER_VERSION + ERA_CONTRACT_TYPE`. `PRODUCT_TYPE` is retained as a consistency attribute and must match the source contract classification.

## Staging grain

`irb_stage.OffBalanceInput` is stored at source-record level, not only account level. One account can have multiple off-balance commitments, guarantees, or letters of credit. The primary key is therefore `RUN_ID + SOURCE_RECORD_ID`.

## Calculation

For each eligible off-balance record:

```text
CREDIT_EQUIVALENT_AMOUNT = NOMINAL_AMOUNT * CCF
```

The applied `CCF` and `PARAMETER_VERSION` are persisted in staging so a run can be reproduced. Account-level EAD aggregation should combine eligible on-balance exposure and credit-equivalent off-balance amounts only after source reconciliation and product eligibility checks.

## Required controls

- Reject unmapped `ERA_CONTRACT_TYPE` values.
- Reject mismatches between `PRODUCT_TYPE` and the configured mapping.
- Reject missing or duplicate source-record identifiers within a run.
- Validate nominal amounts and CCF values are non-negative and within the range [0, 1].
- Keep the supplied mapping in `PENDING_VALIDATION` until the regulatory basis, source-system meaning, and effective date are confirmed.
- Do not assume that the supplied CCF mapping is automatically valid for both FIRB and AIRB.
