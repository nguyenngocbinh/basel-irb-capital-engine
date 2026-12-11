# Luồng Exposure đến Unexpected Loss (UL)

## 1. Mục tiêu và phạm vi

Chuẩn hóa luồng tính toán theo `RUN_ID`:

`Exposure → PD → LGD → EAD → Vasicek → UL`

Luồng sử dụng nguồn PD/LGD hiện tại của Portfolio EL và EAD foundation đã có trong repository. Collateral và Guarantee được đặt ngoài phạm vi calculation path hiện tại.

Đây là nền tảng risk analytics theo exposure, chưa phải kết quả xác nhận đủ điều kiện áp dụng IRB, capital requirement `K` hoặc Risk-Weighted Assets (RWA).

## 2. Input và grain

| Thành phần | Object | Grain | Nội dung |
|---|---|---|---|
| Exposure | `irb_stage.Exposure` | RUN_ID + EXPOSURE_ID | Account/customer, exposure class, pool, default flag, outstanding balance và currency |
| PD | `irb_stage.PDInput` | RUN_ID + EXPOSURE_ID | `PD_TTC`, rating và pool assignment |
| LGD | `irb_stage.LGDInput` | RUN_ID + EXPOSURE_ID | `LGD_BE`, `LGD_DT` và model metadata từ nguồn hiện tại |
| EAD | `irb_calc.EADResult` | RUN_ID + EXPOSURE_ID | On-balance EAD, off-balance credit equivalent, total EAD và currency |
| Vasicek/UL | `irb_calc.VasicekRiskAnalytics` | RUN_ID + EXPOSURE_ID | PD sau floor, LGD source, EAD, EL, VaR và UL rate/amount |

Mỗi input phải có lineage và manifest tương ứng theo thiết kế run control. Các input phải được đối soát theo `RUN_ID + EXPOSURE_ID`; không tự nhân bản record hoặc tự phân bổ khi grain nguồn không khớp.

## 3. Nguồn PD và LGD

### 3.1 PD

Nguồn PD được nạp qua `irb_stage.usp_LoadPDInput` vào `irb_stage.PDInput`.

- `PD_TTC` là nguồn PD hiện tại. Dữ liệu được nạp bằng `irb_stage.usp_LoadPDInput` sau khi Exposure đã được tạo.
- Với performing exposure, `PD_IRB = MAX(PD_TTC, PD_FLOOR)` theo floor đã được phê duyệt và có hiệu lực.
- Với defaulted exposure, `PD_IRB = 1` theo nhánh xử lý default riêng.
- Không suy luận default chỉ từ `PD_TTC = 1`; sử dụng `Exposure.DEFAULT_FLAG` đã được đối soát với `CustomerDefault`.

### 3.2 LGD

Tiếp tục sử dụng hai trường hiện có:

- `LGD_BE`: Best Estimate LGD.
- `LGD_DT`: Downturn LGD.

Nguồn dữ liệu tiếp tục theo mapping hiện tại của `basel.vw_PortfolioEL_IRB_LGD` và loader Portfolio EL. Không thay thế bằng `RegulatoryLGDInput`, không tự tính từ Collateral và không thay đổi quy tắc nguồn LGD trong phạm vi này.

Các giá trị trong staging được kiểm soát theo contract hiện tại `[0, 1.05]`. Đây là source measure range; không mặc nhiên kết luận là Regulatory LGD đã được phê duyệt.

## 4. EAD

EAD được tính bởi `irb_calc.usp_CalculateEAD` và lưu tại `irb_calc.EADResult`.

Công thức nền hiện tại:

`TOTAL_EAD = ON_BALANCE_EAD + OFF_BALANCE_CREDIT_EQUIVALENT`

`OFF_BALANCE_CREDIT_EQUIVALENT = NOMINAL_AMOUNT × APPROVED_CCF`

CCF được tra cứu theo `PARAMETER_VERSION + PRODUCT_TYPE + PRODUCT_CODE` và phải ở trạng thái `APPROVED`. Nếu run không có off-balance record, vẫn phải có `OFF_BALANCE_INPUT` manifest với `ROW_COUNT = 0`.

EAD hiện tại là EAD foundation. Chưa bao gồm đầy đủ các điều chỉnh regulatory có thể áp dụng như CRM, collateral, netting, accrued interest hoặc default-specific treatment. Không gắn nhãn kết quả này là regulatory EAD chính thức.

## 5. Vasicek, EL, VaR và UL

Với performing exposure:

`PD_IRB = MAX(PD_TTC, PD_FLOOR)`

`PD_99.9 = Φ((Φ⁻¹(PD_IRB) + √R × Φ⁻¹(0.999)) / √(1 − R))`

Trong đó `R` là asset correlation theo exposure class và công thức đang được triển khai trong `basel_irb.usp_CalculateVasicekRiskAnalytics`.

Với từng LGD basis (`BE`, `DT`):

`EL_RATE = PD_IRB × LGD`

`VAR_RATE_99_9 = PD_99.9 × LGD`

`UL_RATE_99_9 = VAR_RATE_99_9 − EL_RATE`

Quy đổi sang amount:

`EL_AMOUNT = ROUND(EL_RATE × EAD_TOTAL, 4)`

`VAR_AMOUNT_99_9 = ROUND(VAR_RATE_99_9 × EAD_TOTAL, 4)`

`UL_AMOUNT_99_9 = ROUND(UL_RATE_99_9 × EAD_TOTAL, 4)`

Các amount được lưu theo `CURRENCY_CODE` của Exposure. Không cộng gộp amount khác currency khi chưa có quy tắc quy đổi FX.

### 5.1 Defaulted exposure

Defaulted exposure đi theo nhánh riêng:

- `PD_IRB = 1`.
- `ASSET_CORRELATION` không áp dụng và để `NULL`.
- `EL_RATE` và `EL_AMOUNT` được tính với `PD_IRB = 1`.
- `VAR_RATE_99_9`, `VAR_AMOUNT_99_9`, `UL_RATE_99_9` và `UL_AMOUNT_99_9` để `NULL`; defaulted exposure không đi qua performing Vasicek VaR/UL.

Cách trình bày nhánh default phải được giữ tách biệt khi tổng hợp báo cáo.

## 6. Thứ tự thực thi

1. Tạo `irb_control.EngineRun`.
2. Chạy `irb_stage.usp_LoadCustomerDefault @RUN_ID` để nạp snapshot default và tạo input manifest độc lập với Exposure.
3. Chạy `irb_stage.usp_LoadExposure @RUN_ID`; loader ghép từng Exposure với đúng một CustomerDefault record, gán `DEFAULT_FLAG` và cập nhật số Exposure trong CustomerDefault manifest.
4. Chạy `irb_stage.usp_LoadPDInput @RUN_ID`; PD population phải khớp Exposure một-một.
5. Chạy `irb_stage.usp_LoadLGDInput @RUN_ID`; LGD được lọc theo PD population.
6. Chạy `irb_stage.usp_ValidatePortfolioELInputs @RUN_ID` để đối soát PD, Exposure và LGD.
7. Nạp `irb_stage.usp_LoadOffBalanceInput @RUN_ID` sau Exposure; bảo đảm CCF mapping đã APPROVED nếu có off-balance records.
8. Chạy `irb_control.usp_RegisterRunParameterManifests @RUN_ID` sau khi PD floor đã được phê duyệt và OffBalanceInput manifest đã sẵn sàng.
9. Chạy `irb_calc.usp_CalculateEAD @RUN_ID`.
10. Chạy `basel_irb.usp_CalculateVasicekRiskAnalytics @RUN_ID`.
11. Đối soát output count, EAD, EL, VaR và UL theo exposure, pool, exposure class và currency.

## 7. Kiểm soát bắt buộc

Procedure Vasicek kiểm tra EADResult có đúng một dòng cho mỗi Exposure và đối chiếu:

- `PROCESS_DATE`
- `ACCOUNT_ID`, `CUSTOMER_ID`
- `EXPOSURE_CLASS`, `DEFAULT_FLAG`
- `CURRENCY_CODE`
- `METHODOLOGY_VERSION`, `PARAMETER_VERSION`
- `TOTAL_EAD` không NULL và không âm

Các phép tính amount dùng `TRY_CONVERT(decimal(28,4), ...)`; nếu vượt precision cho phép, run phải dừng thay vì ghi kết quả thiếu hoặc overflow.

Các đối soát đầu ra:

- Số dòng Vasicek bằng số Exposure.
- Tổng EAD trong Vasicek bằng tổng `EADResult.TOTAL_EAD` theo cùng run.
- `EL_AMOUNT = ROUND(EL_RATE × EAD_TOTAL, 4)`.
- `VAR_AMOUNT = ROUND(VAR_RATE × EAD_TOTAL, 4)`.
- Với performing exposure: `UL_AMOUNT = ROUND(UL_RATE × EAD_TOTAL, 4)`.
- Defaulted exposure không có UL amount.

## 8. Giới hạn diễn giải

`UL_AMOUNT_99_9` là kết quả Vasicek analytical risk measure theo các công thức hiện có. Không đồng nhất kết quả này với capital requirement `K` hoặc RWA.

Trước khi sử dụng cho regulatory capital, cần hoàn tất regulatory mapping và approval cho exposure eligibility, PD, LGD, EAD, maturity, downturn/MoC, default treatment, correlation và các điều chỉnh liên quan. Việc hoàn thiện luồng kỹ thuật không tự động xác lập regulatory compliance.