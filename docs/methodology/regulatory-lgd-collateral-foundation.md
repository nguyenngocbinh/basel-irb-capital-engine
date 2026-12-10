# Nền tảng Regulatory LGD và Collateral

## Giới hạn giá trị LGD

Các trường `LGD_BE`, `LGD_DT` và `LGD_REGULATORY` trong `irb_param.LGDCalibration`, cùng `irb_stage.RegulatoryLGDInput.LGD_REGULATORY`, chấp nhận miền dữ liệu từ 0 đến 1.05. Giá trị 1.05 được giữ nguyên theo calibration/input; không tự động cap về 1.00.

Giới hạn 1.05 là data contract của Engine, không phải kết luận rằng mọi phương pháp hoặc quy định Basel/NHNN đều cho phép Regulatory LGD lớn hơn 1.00. Việc sử dụng giá trị thực tế phải có cơ sở phương pháp luận, quy định áp dụng, approval và evidence tương ứng. Không tự động nâng giá trị hoặc cap dữ liệu để vượt qua validation.

## 1. Mục tiêu

Bổ sung data contract để tiếp nhận và kiểm soát:

- Giá trị tài sản bảo đảm theo từng kỳ chạy.
- Phân bổ tài sản bảo đảm đến từng `EXPOSURE_ID`.
- Regulatory LGD đã được xác định theo một `LGDCalibration` được phê duyệt.

Giai đoạn này không tự tính collateral recognition, regulatory haircut hoặc Regulatory LGD. Không được suy diễn các quy tắc này từ `LGD_BE`, `LGD_DT` hay giá trị tài sản bảo đảm danh nghĩa.

## 2. Data model

| Object | Grain | Vai trò |
|---|---|---|
| `irb_stage.CollateralInput` | RUN_ID + COLLATERAL_ID | Snapshot tài sản, loại tài sản, ngày định giá, gross market value và currency |
| `irb_stage.CollateralAllocationInput` | RUN_ID + EXPOSURE_ID + COLLATERAL_ID | Phân bổ một tài sản cho một hoặc nhiều exposure |
| `irb_stage.RegulatoryLGDInput` | RUN_ID + EXPOSURE_ID | Regulatory LGD snapshot, assignment, collateral treatment và provenance |

Một `COLLATERAL_ID` có thể được phân bổ cho nhiều `EXPOSURE_ID`, nhưng tổng `ALLOCATED_AMOUNT` trong cùng run không được vượt `GROSS_MARKET_VALUE`. Allocation amount đang được lưu theo currency của collateral; chưa có FX conversion.

## 3. Regulatory LGD governance

`irb_stage.RegulatoryLGDInput` không thay thế `irb_stage.LGDInput`.

- `LGDInput.LGD_BE` và `LGDInput.LGD_DT` tiếp tục phục vụ phân tích Vasicek/EL hiện tại.
- `RegulatoryLGDInput.LGD_REGULATORY` là snapshot riêng, phải match đúng một assignment active và approved trong `irb_param.LGDCalibration`.
- Match theo `PARAMETER_VERSION + EXPOSURE_CLASS + ASSIGNMENT_LEVEL + ASSIGNMENT_KEY`, cùng effective date, LGD value và `COLLATERAL_TREATMENT`.
- Run phải có `RunParameterManifest.PARAMETER_TYPE = 'LGD_REGULATORY'`, trạng thái `APPROVED`, cùng parameter version và effective date phù hợp.
- Mỗi regulatory LGD record phải lưu `RULE_REFERENCE`, `SOURCE_SYSTEM` và `SOURCE_RECORD_ID`.

Không được tự động chuyển LGD BE/DT sang Regulatory LGD. Chưa có phép tính regulatory haircut, collateral eligibility, secured/unsecured floor, guarantee substitution hoặc workout cost trong giai đoạn này.

## 4. Validation

Procedure `irb_stage.usp_ValidateRegulatoryLGDInputs @RUN_ID` kiểm tra:

1. Có đủ ba input manifests: `REGULATORY_LGD_INPUT`, `COLLATERAL_INPUT`, `COLLATERAL_ALLOCATION_INPUT`, kể cả khi population bằng 0.
2. Regulatory LGD có đúng một dòng cho mỗi exposure trong run.
3. Input keys, account, exposure class, process date và parameter version nhất quán.
4. Regulatory LGD khớp active approved assignment trong `LGDCalibration`.
5. Collateral valuation date không sau process date; market value và currency hợp lệ.
6. Allocation phải tham chiếu collateral và exposure tồn tại; currency phải khớp currency collateral.
7. Tổng allocated amount của một collateral không vượt gross market value.
8. Row count và distinct exposure count đối chiếu với run manifests.

Validator chỉ xác nhận data contract và lineage. Kết quả `VALIDATED` không đồng nghĩa collateral đã đủ điều kiện ghi nhận theo Basel/NHNN.

## 5. Các nội dung chưa triển khai

Các nội dung sau cần methodology và nguồn dữ liệu được xác nhận trước khi viết calculation:

- Danh mục collateral eligibility theo exposure class và IRB approach.
- Valuation basis, valuation frequency, independent valuation và revaluation triggers.
- Regulatory haircut, FX haircut và maturity mismatch adjustment.
- Lien priority, prior claims, enforceability, insurance và legal perfection.
- Guarantee/credit derivative eligibility và substitution treatment.
- Collateral cap, allocation priority và cách xử lý một tài sản bảo đảm cho nhiều facility.
- Workout cost, recovery timing, discount rate và treatment của defaulted exposures.
- Regulatory LGD floor hoặc các treatment riêng cho từng loại exposure.

Do đó, các bảng trong giai đoạn này là staging/validation foundation, chưa phải collateral recognition engine hoặc regulatory LGD calculation engine.

## 6. Thứ tự triển khai

1. `database/reference/001_schema.sql`
2. `database/controls/005_run_manifest_and_result.sql`
3. `database/staging/002_input_contract.sql`
4. `database/parameters/003_parameter_contract.sql`
5. `database/staging/010_collateral_input.sql`
6. `database/staging/011_collateral_allocation_input.sql`
7. `database/staging/012_regulatory_lgd_input.sql`
8. `database/validation/usp_ValidateRegulatoryLGDInputs.sql`
9. `tests/sql/lgd/01_test_regulatory_lgd_collateral_contract.sql`

Trước khi gọi validator, cần nạp ba input snapshots và ghi đủ input manifests; đồng thời ghi parameter manifest `LGD_REGULATORY` theo version, effective date, approval status và số lượng active approved `LGDCalibration` rows có Regulatory LGD.

Ví dụ:

```sql
EXEC irb_stage.usp_ValidateRegulatoryLGDInputs
    @RUN_ID = 1;
```

Validator không sinh Regulatory LGD. Nó chỉ xác nhận input snapshot khớp parameter assignment đã phê duyệt và collateral allocation không vượt gross market value.
