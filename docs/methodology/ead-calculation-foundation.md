# Nền tảng tính toán Exposure at Default (EAD)

## 1. Phạm vi

Giai đoạn này triển khai EAD foundation ở grain `RUN_ID + EXPOSURE_ID`. Calculation chỉ kết hợp:

- On-balance exposure từ `irb_stage.Exposure.OUTSTANDING_BALANCE`.
- Off-balance nominal amount và credit equivalent từ `irb_stage.OffBalanceInput`.
- CCF đã được phê duyệt và quản lý theo `PARAMETER_VERSION`.

Đây là bước tổng hợp EAD component ở cấp exposure. Chưa kết luận rằng toàn bộ điều chỉnh EAD theo regulatory đã hoàn tất.

## 2. Công thức đang triển khai

Tại exposure:

`EAD = OnBalanceEAD + OffBalanceCreditEquivalent`

Trong đó:

`OffBalanceCreditEquivalent = NOMINAL_AMOUNT × CCF`

Các off-balance contract được tổng hợp theo `RUN_ID + ACCOUNT_ID`, sau đó mapping vào exposure. Procedure hiện yêu cầu một `ACCOUNT_ID` tương ứng đúng một `EXPOSURE_ID` trong mỗi run. Nếu có quan hệ một-nhiều, calculation dừng; không phân bổ EAD bằng cách nhân bản.

## 3. CCF governance

Mỗi off-balance record phải thỏa mãn:

- `PARAMETER_VERSION` bằng `EngineRun.PARAMETER_VERSION`.
- Tra cứu đúng mapping theo `PARAMETER_VERSION + PRODUCT_TYPE + PRODUCT_CODE`.
- Mapping ở trạng thái `APPROVED`.
- `OffBalanceInput.CCF` phải bằng CCF đã được phê duyệt.
- `CREDIT_EQUIVALENT_AMOUNT` phải bằng `ROUND(NOMINAL_AMOUNT × CCF, 4)`.
- Calculation join trực tiếp `irb_param.CCFMapping` theo `PRODUCT_TYPE + PRODUCT_CODE` và dùng CCF đã phê duyệt để tính lại credit equivalent; không dùng CCF staging làm nguồn tính toán.

Nếu run có off-balance records, cần có `RunParameterManifest.PARAMETER_TYPE = 'CCF_MAPPING'`, cùng parameter version, trạng thái `APPROVED` và số lượng mapping khớp với `irb_param.CCFMapping`.

Các dòng CCF seed ban đầu trong repository ở trạng thái `PENDING_VALIDATION`; không thể dùng để tính EAD cho đến khi được phê duyệt theo governance.

## 4. Currency và reconciliation

`OffBalanceInput.CURRENCY_CODE` phải khớp với `Exposure.CURRENCY_CODE`. Nguồn off-balance cần cung cấp currency code thực tế; không tự suy diễn currency từ account hoặc process date.

Mỗi run phải có `RunInputManifest.INPUT_NAME = 'OFF_BALANCE_INPUT'`, kể cả khi không có off-balance record. `ROW_COUNT` phải khớp số dòng staging; trường hợp không có record, manifest ghi nhận 0.

Output `irb_calc.EADResult` lưu riêng:

- `ON_BALANCE_EAD`
- `OFF_BALANCE_NOMINAL_AMOUNT`
- `OFF_BALANCE_CREDIT_EQUIVALENT`
- `TOTAL_EAD`
- `OFF_BALANCE_CONTRACT_COUNT`

Bắt buộc reconciliation:

`TOTAL_EAD = ON_BALANCE_EAD + OFF_BALANCE_CREDIT_EQUIVALENT`

## 5. Thực thi

Triển khai theo thứ tự:

1. `database/staging/003_off_balance_input.sql`
2. `database/staging/008_off_balance_currency.sql`
3. `database/parameters/004_ccf_mapping.sql`
4. `database/staging/009_off_balance_product_code.sql` (chỉ áp dụng khi nâng cấp database cũ đang dùng `ERA_CONTRACT_TYPE`)
5. `database/controls/007_ead_result.sql`
6. `database/calculations/ead/usp_CalculateEAD.sql`
7. `tests/sql/ead/01_test_ead_contract.sql`

Ví dụ:

```sql
EXEC irb_calc.usp_CalculateEAD
    @RUN_ID = 1;
```

Trước khi chạy, cần load `Exposure`, `OffBalanceInput`, ghi `OFF_BALANCE_INPUT` manifest và phê duyệt CCF mapping tương ứng.

## 6. Giới hạn và phần chưa triển khai

- Chưa có source loader cho `OffBalanceInput`; cần tích hợp từ hệ thống nguồn và xác minh data grain.
- Chưa có facility-level allocation khi một account có nhiều exposure.
- Chưa xử lý netting, credit risk mitigation, collateral, provisions, accrued interest, undrawn commitments hoặc các điều chỉnh EAD khác nếu regulatory methodology yêu cầu.
- Chưa tính defaulted exposure EAD theo phương pháp riêng nếu cần.
- Chưa tính PD/LGD/EL, maturity adjustment, capital requirement `K` hoặc `RWA`.
- Không sử dụng EAD này làm regulatory EAD chính thức trước khi hoàn thiện regulatory mapping, source reconciliation, methodology approval và independent validation.

Do đó, `EADResult` hiện là kết quả EAD foundation để tiếp tục kiểm thử và phát triển, không phải xác nhận tuân thủ Basel IRB.
