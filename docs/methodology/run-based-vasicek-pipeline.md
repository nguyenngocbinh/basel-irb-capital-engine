# Luồng dữ liệu và tính toán Vasicek theo RUN_ID

## 1. Mục tiêu

Luồng tính toán sử dụng input snapshot được quản lý theo `RUN_ID`. `PROCESS_DATE` chỉ là thuộc tính của run, không phải khóa thay thế cho `RUN_ID`.

## 2. Thứ tự nạp dữ liệu

1. Tạo bản ghi `irb_control.EngineRun` với `PROCESS_DATE`, `METHODOLOGY_VERSION` và `PARAMETER_VERSION`.
2. Cài đặt `irb_stage.vw_CustomerDefaultSource` và chạy `irb_stage.usp_LoadCustomerDefault @RUN_ID` để nạp snapshot default độc lập với Exposure. Loader kiểm tra ngày dữ liệu, định danh khách hàng, trùng `PROCESS_DATE + CUSTOMER_ID` và miền giá trị default flag `{0, 1}`. Nếu Exposure của run chưa được nạp, manifest `CUSTOMER_DEFAULT` được tạo với `DISTINCT_EXPOSURE_COUNT = 0`; số lượng được cập nhật theo Exposure sau khi loader Exposure hoàn tất. Khi chạy lại trên run đã có Exposure, CustomerDefault loader vẫn đối soát và đồng bộ số lượng hiện có.
3. Chạy `irb_stage.usp_LoadExposure @RUN_ID` để tạo Exposure từ PD-derived population qua `irb_stage.vw_ExposureSource`. PD là master population; Exposure không được tạo bằng cách INNER JOIN làm giảm tập PD. Loader bắt buộc mỗi Exposure khớp đúng một CustomerDefault record của cùng run và process date, lấy `DEFAULT_FLAG_CURR` làm `Exposure.DEFAULT_FLAG`, sau đó cập nhật `CUSTOMER_DEFAULT.DISTINCT_EXPOSURE_COUNT` theo số Exposure thực tế.
4. Chạy `irb_stage.usp_LoadPDInput @RUN_ID` để nạp PD vào `irb_stage.PDInput`; loader yêu cầu Exposure đã tồn tại và đối soát tập `ACCOUNT_ID` hai chiều.
5. Chạy `irb_stage.usp_LoadLGDInput @RUN_ID` để nạp riêng LGD vào `irb_stage.LGDInput`. Loader chỉ lấy LGD có `ACCOUNT_ID` thuộc population `PDInput` của cùng run; LGD account ngoài PD được loại khỏi staging. Các account PD không có LGD vẫn được giữ lại trong PD population để validator phát hiện thiếu LGD.
6. Chạy `irb_stage.usp_ValidatePortfolioELInputs @RUN_ID` để đối soát population PD, Exposure và LGD theo `EXPOSURE_ID`.
7. Nạp và phê duyệt các dòng `irb_param.PDFloor` cho parameter version của run; CCF mapping tương ứng cũng phải được phê duyệt nếu có off-balance records.
8. Chạy `irb_stage.usp_LoadOffBalanceInput @RUN_ID` sau khi Exposure đã được nạp. Procedure lấy `MODUL = 'lc_bl'`, nạp `OffBalanceInput` và tạo manifest, kể cả khi population bằng 0. Các dòng phải khớp Exposure và CCF mapping đã APPROVED.
9. Chạy `irb_control.usp_RegisterRunParameterManifests @RUN_ID` sau khi các input manifests đã sẵn sàng; procedure đăng ký `PD_FLOOR` và đăng ký `CCF_MAPPING` khi run có off-balance records.
10. Chạy `irb_calc.usp_CalculateEAD @RUN_ID` để tạo `irb_calc.EADResult`.
11. Hoàn tất các validation/đối soát bổ sung của run.
12. Chạy `basel_irb.usp_CalculateVasicekRiskAnalytics @RUN_ID` để kết hợp PD, LGD và EAD.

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

PD là master population. `Exposure` được load từ PD-derived `vw_ExposureSource`, không INNER JOIN với PD lần thứ hai. Adapter hiện yêu cầu quan hệ một-một giữa `ACCOUNT_ID` và `EXPOSURE_ID` trong một run. Nếu một account có nhiều exposure, loader dừng thay vì tự chọn hoặc nhân bản dữ liệu. Khi source grain được xác nhận là một-nhiều, cần thiết kế mapping facility/exposure riêng.

LGD source được lọc theo `PDInput.RUN_ID + ACCOUNT_ID` trước khi nạp. Account chỉ xuất hiện trong nguồn LGD nhưng không thuộc PD population không được đưa vào `LGDInput`. Sau khi lọc, loader kiểm tra duplicate account và LGD trong khoảng `[0, 1.05]` theo contract hiện hành của Portfolio EL. Đây là source-data range, không phải kết luận rằng mọi giá trị LGD trên 1.00 đều là Regulatory LGD hợp lệ.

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

Sau khi `PDFloor` đã được phê duyệt và `OFF_BALANCE_INPUT` manifest đã được ghi nhận, đăng ký parameter manifest bằng một lệnh:

```sql
EXEC irb_control.usp_RegisterRunParameterManifests
    @RUN_ID = 1;
```

Procedure tự resolve `PROCESS_DATE` và `PARAMETER_VERSION` từ `EngineRun`. `PD_FLOOR` luôn được đăng ký; `CCF_MAPPING` chỉ được đăng ký nếu run có off-balance records. Khi population off-balance bằng 0, `OFF_BALANCE_INPUT` manifest vẫn bắt buộc nhưng CCF manifest không cần thiết.

`EFFECTIVE_DATE` trong manifest là `PROCESS_DATE` của run. Ngày hiệu lực thực tế của PD Floor được xác định bằng `EFFECTIVE_FROM` và `EFFECTIVE_TO` trong `irb_param.PDFloor`. `PARAMETER_COUNT` là số dòng parameter đã được phê duyệt và có hiệu lực, không phải số exposure.

Procedure có tính idempotent: chạy lại cùng run với các trường manifest không đổi thì không tạo bản ghi trùng. Procedure đồng thời bắt buộc `DISTINCT_EXPOSURE_COUNT` phải có giá trị và khớp số account phân biệt trong `OffBalanceInput`; từng dòng off-balance phải có `PROCESS_DATE` và `PARAMETER_VERSION` trùng với `EngineRun`. Nếu version, approval status, effective date hoặc parameter count khác manifest đã ghi nhận, procedure dừng thay vì cập nhật. Manifest hiện lưu version, ngày hiệu lực và số lượng; nội dung parameter rows vẫn phải được bảo vệ bằng governance và quyền truy cập. Calculation tiếp tục kiểm tra coverage chính xác ở cấp exposure/record.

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
EXEC irb_stage.usp_LoadExposure @RUN_ID = 1;
EXEC irb_stage.usp_LoadPDInput @RUN_ID = 1;
EXEC irb_stage.usp_LoadLGDInput @RUN_ID = 1;
EXEC irb_stage.usp_ValidatePortfolioELInputs @RUN_ID = 1;
EXEC irb_stage.usp_LoadOffBalanceInput @RUN_ID = 1;

EXEC irb_control.usp_RegisterRunParameterManifests @RUN_ID = 1;
EXEC irb_calc.usp_CalculateEAD @RUN_ID = 1;
EXEC basel_irb.usp_CalculateVasicekRiskAnalytics @RUN_ID = 1;
```

Trình tự trên thể hiện dependency giữa các loader: CustomerDefault phải được nạp trước Exposure vì Exposure lấy default flag từ snapshot này; Exposure phải có trước PDInput; PDInput phải có trước LGDInput; OffBalanceInput phải có sau Exposure. `usp_LoadCustomerDefault` có thể chạy lại sau khi Exposure đã tồn tại để đồng bộ default flag, nhưng không phải bước bắt buộc trong luồng chuẩn. Parameter manifests chỉ đăng ký sau khi `OFF_BALANCE_INPUT` manifest đã được tạo và trước EAD.


## 9. Off-balance từ LC_BL

Nguồn `irb_stage.vw_ExposureSource` được dùng cho Exposure/PD population đầy đủ. Với `MODUL = 'lc_bl'`, Exposure vẫn được giữ để có PD/LGD và khóa liên kết nhưng `OUTSTANDING_BALANCE` được đặt bằng 0; `OS_AMOUNT` gốc được nạp riêng vào `irb_stage.OffBalanceInput` làm nominal amount trước CCF theo xác nhận nghiệp vụ. Như vậy EAD chỉ cộng phần credit equivalent, không cộng nominal amount vào on-balance.

Chạy `irb_stage.usp_LoadOffBalanceInput @RUN_ID` sau khi Exposure đã được nạp. Procedure loại `PRODUCT_CODE` `B400` và `BAZZ` khỏi phạm vi Off-balance EAD trước bước kiểm tra dữ liệu, mapping CCF và ghi manifest. Các mã bị loại trừ không được nạp vào `OffBalanceInput` và không đóng góp credit equivalent vào EAD. Các mã này vẫn có thể tồn tại trong Exposure/PD/LGD population; việc loại trừ khỏi Off-balance EAD không đồng nghĩa CCF = 0. Với các mã còn lại, procedure resolve CCF bằng `PRODUCT_CODE` và parameter version của run, chỉ chấp nhận mapping đã APPROVED và chỉ tiếp tục khi mỗi source record khớp đúng một mapping. Currency được đặt VND theo contract hiện tại của Exposure. LC_BL account phải ghép được với một Exposure cùng RUN_ID; không tự tạo Exposure độc lập cho LC_BL. Nếu nguồn có nhiều hợp đồng LC_BL trên một account, cần bổ sung contract-level source key trước khi mở rộng loader.

