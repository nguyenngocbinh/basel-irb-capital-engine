# Luồng dữ liệu và tính toán Vasicek theo RUN_ID

## 1. Mục tiêu

Luồng tính toán sử dụng input snapshot được quản lý theo `RUN_ID`. `PROCESS_DATE` chỉ là thuộc tính của run, không phải khóa thay thế cho `RUN_ID`.

## 2. Thứ tự nạp dữ liệu

1. Tạo bản ghi `irb_control.EngineRun` với `PROCESS_DATE`, `METHODOLOGY_VERSION` và `PARAMETER_VERSION`.
2. Nạp `irb_stage.Exposure`.
3. Chạy `irb_stage.usp_LoadCustomerDefault @RUN_ID` để lấy `CURRENT_GB` và `DEFAULT_FLAG` từ `[DEFAULT].[dbo].[ODR_CUSTOMER_LEVEL_ECL]`.
4. Chạy `irb_stage.usp_LoadPortfolioELInputs @RUN_ID` để nạp PD/LGD từ hai view Portfolio EL vào `irb_stage.PDInput` và `irb_stage.LGDInput`.
5. Nạp và phê duyệt các dòng `irb_param.PDFloor` cho parameter version của run; ghi nhận `irb_control.RunParameterManifest` với `PARAMETER_TYPE = 'PD_FLOOR'` và trạng thái `APPROVED`.
6. Nạp `irb_stage.OffBalanceInput` và ghi `OFF_BALANCE_INPUT` manifest, kể cả khi population bằng 0.
7. Bảo đảm CCF mapping đã được phê duyệt nếu run có off-balance records.
8. Chạy `irb_calc.usp_CalculateEAD @RUN_ID` để tạo `irb_calc.EADResult`.
9. Chạy validation của run.
10. Chạy `basel_irb.usp_CalculateVasicekRiskAnalytics @RUN_ID` để kết hợp PD, LGD và EAD.

## 3. Mapping PD/LGD

| Nguồn Portfolio EL | Staging |
|---|---|
| `REPORTING_DATE` | `PROCESS_DATE` |
| `ACCOUNT_ID` | `ACCOUNT_ID` |
| Exposure được ghép bằng `RUN_ID + ACCOUNT_ID` | `EXPOSURE_ID` |
| `CUSTOMER_ID` | `CUSTOMER_ID` |
| `RATING` | `RATING_GRADE` |
| `MODEL_TYPE` | `MODEL_TYPE` |
| `POOL_ID`, `POOL_NAME` | `POOL_ID`, `POOL_NAME` |
| `BUCKET`, `BUCKET_DESC` | `BUCKET`, `BUCKET_DESC` |
| `PD_TTC` | `PD_TTC` |
| `MODEL_NAME`, `PREBIN`, `REBIN` | Các trường cùng tên trong `LGDInput` |
| `LGD_BE`, `LGD_DT` | `LGD_BE`, `LGD_DT` |

Adapter hiện yêu cầu quan hệ một-một giữa `ACCOUNT_ID` và `EXPOSURE_ID` trong một run. Nếu một account có nhiều exposure, loader dừng thay vì tự chọn hoặc nhân bản dữ liệu. Khi source grain được xác nhận là một-nhiều, cần thiết kế mapping facility/exposure riêng.

LGD source được kiểm tra trong khoảng `[0, 1.05]` theo contract hiện hành của Portfolio EL. Đây là source-data range, không phải kết luận rằng mọi giá trị LGD trên 1.00 đều là Regulatory LGD hợp lệ.

## 4. Default classification

- `CURRENT_GB` được lưu thành `CustomerDefault.DEFAULT_FLAG_CURR` và ánh xạ vào `Exposure.DEFAULT_FLAG`.
- `DEFAULT_FLAG` nguồn được lưu riêng thành `CustomerDefault.DEFAULT_FLAG_12M`.
- Calculation dùng `Exposure.DEFAULT_FLAG` để tách defaulted exposure.
- Không suy luận default từ `PD_TTC = 1`.
- Nếu `DEFAULT_FLAG = 0` nhưng `PD_TTC = 1`, calculation dừng do mâu thuẫn input.
- Nếu `DEFAULT_FLAG = 1`, `PD_IRB` được đặt bằng 1; Vasicek UL và asset correlation để NULL vì exposure defaulted không đi qua nhánh performing Vasicek.

## 5. PD floor và parameter governance

PD floor được tra theo:

- `EngineRun.PARAMETER_VERSION`
- `Exposure.EXPOSURE_CLASS`
- `PDInput.POOL_NAME` (được dùng làm `EXPOSURE_SUBCLASS`)
- Khoảng hiệu lực chứa `EngineRun.PROCESS_DATE`
- `APPROVAL_STATUS = 'APPROVED'`

Mỗi performing exposure phải có đúng một floor đã được phê duyệt. Không tự seed giá trị floor và không tự gán floor theo tên sản phẩm. Parameter version phải được ghi trong `RunParameterManifest`.

Ví dụ ghi nhận parameter manifest sau khi đã hoàn tất quy trình phê duyệt:

```sql
DECLARE @RUN_ID bigint = 1;

INSERT INTO irb_control.RunParameterManifest
(
    RUN_ID, PARAMETER_TYPE, PARAMETER_VERSION, APPROVAL_STATUS,
    EFFECTIVE_DATE, PARAMETER_COUNT
)
SELECT
    r.RUN_ID,
    'PD_FLOOR',
    r.PARAMETER_VERSION,
    'APPROVED',
    r.PROCESS_DATE,
    COUNT(*)
FROM irb_control.EngineRun AS r
INNER JOIN irb_param.PDFloor AS f
    ON f.PARAMETER_VERSION = r.PARAMETER_VERSION
   AND f.EFFECTIVE_FROM <= r.PROCESS_DATE
   AND (f.EFFECTIVE_TO IS NULL OR f.EFFECTIVE_TO >= r.PROCESS_DATE)
   AND f.APPROVAL_STATUS = 'APPROVED'
WHERE r.RUN_ID = @RUN_ID
GROUP BY r.RUN_ID, r.PARAMETER_VERSION, r.PROCESS_DATE;
```

Không chạy đoạn lệnh này trước khi các floor đã được phê duyệt theo governance của ngân hàng. Manifest chỉ ghi nhận version và trạng thái phê duyệt; nó không thay thế hồ sơ phê duyệt parameter.

## 6. Phân loại correlation

Calculation dùng `Exposure.EXPOSURE_CLASS`, không suy ra exposure class từ chuỗi `POOL_NAME`:

- `CORPORATE`: corporate asset correlation function.
- `HOME_MORTGAGE`: correlation 15% theo công thức nền hiện tại.
- `QRRE`: correlation 4% theo công thức nền hiện tại.
- `OTHER_RETAIL`: retail asset correlation function.

Loader và calculation kiểm tra tính nhất quán giữa pool và `Exposure.EXPOSURE_CLASS`: Corporate pools phải là `CORPORATE`; Mortgage được phân loại `HOME_MORTGAGE` hoặc `OTHER_RETAIL` theo eligibility; Auto/Consumer/Other Retail phải là `OTHER_RETAIL`; Card/Overdraft có thể là `QRRE` hoặc `OTHER_RETAIL` tùy kết quả eligibility đã được phê duyệt. Calculation không tự suy ra QRRE từ tên sản phẩm.

Các giá trị/công thức này cần được đối chiếu với regulatory mapping và approval trước khi dùng làm regulatory capital.

## 7. Output

Kết quả được ghi tại `irb_calc.VasicekRiskAnalytics`, grain `RUN_ID + EXPOSURE_ID`. Output lưu PD source, floor, PD sau floor, source LGD, EAD, currency, correlation, conditional PD 99.9%, EL/VaR/UL rate và EL/VaR/UL amount.

- `EL_AMOUNT = EL_RATE × EAD_TOTAL`.
- `VAR_AMOUNT_99_9 = VAR_RATE_99_9 × EAD_TOTAL`.
- `UL_AMOUNT_99_9 = UL_RATE_99_9 × EAD_TOTAL`.
- Amount được làm tròn 4 chữ số thập phân và giữ nguyên currency của Exposure.
- Summary được nhóm theo `CURRENCY_CODE`; không cộng trực tiếp các amount khác currency.
- Defaulted exposure đi theo nhánh riêng: `PD_IRB = 1`; EL amount được tính theo LGD và EAD, còn VaR/UL rate và amount để NULL vì không áp dụng performing Vasicek VaR/UL cho nhánh này.

Procedure kiểm tra EADResult có đúng một dòng cho mỗi exposure và phải khớp process date, account, customer, exposure class, default flag, currency, methodology version và parameter version của run.

Các trường LGD được đặt tên là source measure; không đồng nhất với `LGD_REGULATORY`. UL amount là analytical Vasicek component, chưa phải capital requirement `K` hoặc RWA. EAD được dùng là kết quả EAD foundation hiện có; chưa bao gồm đầy đủ mọi điều chỉnh regulatory.

## 8. Lệnh thực thi

```sql
EXEC irb_stage.usp_LoadCustomerDefault @RUN_ID = 1;
EXEC irb_stage.usp_LoadPortfolioELInputs @RUN_ID = 1;

EXEC irb_calc.usp_CalculateEAD @RUN_ID = 1;
EXEC basel_irb.usp_CalculateVasicekRiskAnalytics @RUN_ID = 1;
```

Trước khi chạy calculation, cần bảo đảm Exposure, PDInput, LGDInput, CustomerDefault, PD floor và RunParameterManifest đã được nạp/kiểm soát đầy đủ.
