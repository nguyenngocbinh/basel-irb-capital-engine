# Danh mục schema, view và dữ liệu đầu vào

## 1. Mục đích và phạm vi

Tài liệu này phân biệt ba lớp thông tin:

1. **Database metadata thực tế**: schema, table, procedure, function và view được xác nhận từ truy vấn catalog trên database triển khai.
2. **DDL trong repository**: object được định nghĩa bởi script cài đặt mới và migration.
3. **Luồng tích hợp Portfolio EL**: nguồn PD/LGD và view được mô tả trong SQL nghiệp vụ.

Metadata thực tế được đối chiếu theo kết quả catalog do project owner cung cấp ngày 10/12/2026. Đây là snapshot tại một database/môi trường cụ thể, không phải cam kết mọi môi trường đều có cùng trạng thái.

## 2. Schema triển khai thực tế

Truy vấn `sys.schemas` xác nhận sáu schema sau đang tồn tại:

| Schema | Vai trò |
|---|---|
| `irb_ref` | Regulatory/reference data |
| `irb_stage` | Tiếp nhận và chuẩn hóa input snapshot |
| `irb_param` | Parameter và mapping có version |
| `irb_calc` | Calculation outputs |
| `irb_control` | Run control, manifests và validation |
| `basel_irb` | Basel IRB Vasicek analytics |

### 2.1 Inventory object xác nhận từ `sys.objects`

Bảng dưới đây là inventory object thực tế theo kết quả truy vấn catalog được cung cấp; không phải danh sách suy ra từ DDL.

| Schema | Object | Loại |
|---|---|---|
| `basel_irb` | `fn_NormalCdf` | SQL_SCALAR_FUNCTION |
| `basel_irb` | `fn_NormalInverse` | SQL_SCALAR_FUNCTION |
| `basel_irb` | `SP_LOAD_CUST_RATING_ECL_ACCOUNT` | SQL_STORED_PROCEDURE |
| `basel_irb` | `usp_CalculateVasicekRiskAnalytics` | SQL_STORED_PROCEDURE |
| `basel_irb` | `PoolParameter` | USER_TABLE |
| `basel_irb` | `TBL_MAN_CUST_RATING_ECL_ACCOUNT` | USER_TABLE |
| `basel_irb` | `VasicekAccountResult` | USER_TABLE |
| `basel_irb` | `vw_VasicekAccountResult` | VIEW |
| `basel_irb` | `vw_VasicekPortfolioSummary` | VIEW |
| `irb_calc` | `usp_CalculateEAD` | SQL_STORED_PROCEDURE |
| `irb_calc` | `EADResult` | USER_TABLE |
| `irb_calc` | `VasicekRiskAnalytics` | USER_TABLE |
| `irb_control` | `EngineRun` | USER_TABLE |
| `irb_control` | `RunInputManifest` | USER_TABLE |
| `irb_control` | `RunParameterManifest` | USER_TABLE |
| `irb_control` | `ValidationIssue` | USER_TABLE |
| `irb_param` | `CCFMapping` | USER_TABLE |
| `irb_param` | `LGDCalibration` | USER_TABLE |
| `irb_param` | `PDCalibration` | USER_TABLE |
| `irb_param` | `PDFloor` | USER_TABLE |
| `irb_stage` | `usp_LoadCustomerDefault` | SQL_STORED_PROCEDURE |
| `irb_stage` | `usp_LoadPortfolioELInputs` | SQL_STORED_PROCEDURE |
| `irb_stage` | `CustomerDefault` | USER_TABLE |
| `irb_stage` | `Exposure` | USER_TABLE |
| `irb_stage` | `LGDInput` | USER_TABLE |
| `irb_stage` | `OffBalanceInput` | USER_TABLE |
| `irb_stage` | `PDInput` | USER_TABLE |

Tại snapshot này, query không trả về object thuộc `irb_ref`. Điều đó không có nghĩa schema chưa tồn tại; chỉ có nghĩa không có object thuộc các loại được lọc trong query được liệt kê ở kết quả cung cấp.

### 2.2 Đối chiếu object theo schema

| Schema | Object từ DDL/repository hoặc inventory dự kiến | Kết quả snapshot |
|---|---|---|
| `irb_ref` | Schema khởi tạo | Schema có; không có object trong kết quả lọc |
| `irb_stage` | Exposure, PDInput, LGDInput, CustomerDefault, OffBalanceInput, các loader | 5 table và 2 procedure được liệt kê |
| `irb_param` | PDCalibration, LGDCalibration, CCFMapping, PDFloor | Đủ 4 table được liệt kê |
| `irb_calc` | EADResult, VasicekRiskAnalytics, usp_CalculateEAD | Đủ 2 table và 1 procedure được liệt kê |
| `irb_control` | EngineRun, RunInputManifest, RunParameterManifest, ValidationIssue | Đủ 4 table được liệt kê |
| `basel_irb` | Vasicek functions, procedures, result tables và views | 2 functions, 2 procedures, 3 tables, 2 views được liệt kê |

**Collateral chưa được triển khai trong phạm vi database hiện tại.** Các object `CollateralInput`, `CollateralAllocationInput`, `RegulatoryLGDInput` và `usp_ValidateRegulatoryLGDInputs` mới là phần thiết kế/DDL trong repository, chưa phải chức năng runtime đã triển khai. Không đưa các object này vào danh sách chức năng đang vận hành và không giả định đã có collateral calculation, allocation hoặc CRM treatment. Khi triển khai cần có migration/DDL, loader, validation, calculation logic và integration tests riêng.

Tương tự, DDL khởi tạo tạo `basel_irb` objects trong các script/module riêng; schema này không được liệt kê trong `database/reference/001_schema.sql` tại phiên bản đã đối chiếu. Việc schema tồn tại trong database hiện tại đã được xác nhận độc lập bởi metadata.

## 3. Parameter contract và cách sử dụng thực tế

### 3.1 PD floor và PDCalibration

`irb_param.PDFloor` là nguồn PD floor runtime duy nhất. Procedure `basel_irb.usp_CalculateVasicekRiskAnalytics` đọc bảng này, kiểm tra hiệu lực, approval status và đối chiếu `RunParameterManifest` trước khi áp dụng floor.

`irb_param.PDCalibration` hiện là calibration registry, lưu thông tin theo assignment gồm `PD_RAW`, `PD_REGULATORY`, calibration basis và evidence. Theo code hiện tại được đối chiếu, chưa có loader hoặc calculation procedure sử dụng bảng này làm runtime input. Việc bảng tồn tại trong metadata không đồng nghĩa bảng đang tham gia calculation.

Không lưu hoặc duy trì một nguồn `PD_FLOOR` thứ hai trong `PDCalibration`. Migration 015 đã chuẩn hóa DDL mới theo nguyên tắc này. Nếu database hiện hữu có cột legacy `PD_FLOOR`, phải kiểm tra và đối soát dữ liệu trước khi chạy migration; migration chủ động dừng nếu cột còn giá trị khác NULL.

### 3.2 LGDCalibration và LGDInput

Hai bảng có vai trò khác nhau:

| Object | Vai trò | Consumer đã xác định |
|---|---|---|
| `irb_param.LGDCalibration` | Registry của approved LGD assignment, bao gồm Regulatory LGD, hiệu lực, collateral treatment và evidence | `irb_stage.usp_ValidateRegulatoryLGDInputs` |
| `irb_stage.LGDInput` | Snapshot LGD_BE và LGD_DT theo exposure/run, dùng cho Vasicek calculation | `basel_irb.usp_CalculateVasicekRiskAnalytics` |

Vasicek procedure hiện không đọc `LGDCalibration`; calculation sử dụng `LGDInput.LGD_BE` và `LGDInput.LGD_DT`.

Validator Regulatory LGD đối chiếu `RegulatoryLGDInput` với approved assignment trong `LGDCalibration`. Đây là validation contract, không phải procedure tự tính hoặc sinh Regulatory LGD từ LGD BE/DT.

### 3.3 CHECK constraints LGDCalibration

Theo DDL chuẩn và migration 014, ba constraint có miền dữ liệu:

| Constraint | Điều kiện |
|---|---|
| `CK_LGDCalibration_BE` | `LGD_BE >= 0 AND LGD_BE <= 1.05` |
| `CK_LGDCalibration_DT` | `LGD_DT >= 0 AND LGD_DT <= 1.05` |
| `CK_LGDCalibration_Regulatory` | NULL hoặc giá trị từ 0 đến 1.05 |

Kết quả truy vấn catalog ngày 10/12/2026 xác nhận cả ba constraint đang áp dụng đúng miền [0, 1.05]. Cả ba đều có `is_disabled = 0` và `is_not_trusted = 0`, nghĩa là constraint đang được bật và được SQL Server tin cậy.

Giới hạn 1.05 là data contract của model/input hiện tại, không tự động xác nhận mọi giá trị trên 1.00 là regulatory-eligible hoặc đã được phê duyệt.

## 4. Schema và object nguồn Portfolio EL

SQL nghiệp vụ được cung cấp tham chiếu các nguồn dữ liệu sau:

| Database | Schema | Object | Vai trò |
|---|---|---|---|
| `IRB_MHRR` | `pd` | `TBL_MAN_FACILITY_RATING_ECL` | PD ở assignment cấp facility/account |
| `IFRS9_ECL` | `basel_irb` | `TBL_MAN_CUST_RATING_ECL_ACCOUNT` | PD ở rating cấp customer/account |
| `IRB_MHRR` | `lgd` | `irb_tt14_nhnn_lgd_upload` | LGD Retail và các model được lọc |
| `IFRS9_PROVISIONAL` | `dbo` | `irb_lgd_upload` | LGD Corporate secured/unsecured |
| `DEFAULT` | `dbo` | `ODR_CONTRACT_LEVEL_ECL` | Dư nợ phục vụ tổng hợp |

Đây là tham chiếu theo SQL nghiệp vụ. Chưa có DDL/metadata đầy đủ để xác nhận kiểu dữ liệu, nullability, index và quyền sở hữu vật lý của các nguồn này.

## 5. View và đầu ra Portfolio EL

Các view dưới đây được định nghĩa trong schema `basel` của database chạy Portfolio EL SQL; chúng không nằm trong inventory schema IRB Engine ở mục 2, trừ khi được triển khai bổ sung độc lập.

### 5.1 View đầu vào

#### `basel.vw_PortfolioEL_IRB_PD`

Hợp nhất hai nguồn PD bằng `UNION ALL`.

| Cột đầu ra | Diễn giải |
|---|---|
| `REPORTING_DATE` | Ngày báo cáo |
| `ACCOUNT_ID` | Khóa account/facility dùng để ghép PD-LGD |
| `CUSTOMER_ID` | Khóa khách hàng |
| `RATING` | Rating grade |
| `MODEL_TYPE` | Loại model |
| `POOL_ID`, `POOL_NAME` | Pool assignment |
| `BUCKET`, `BUCKET_DESC` | Bucket thông tin |
| `PD_TTC` | PD nguồn, alias từ `PD` |

Do sử dụng `UNION ALL`, phải kiểm soát trùng `ACCOUNT_ID` trong cùng `REPORTING_DATE` giữa hai nguồn. Không tự động loại trùng tại view khi chưa có quy tắc ưu tiên nguồn.

#### `basel.vw_PortfolioEL_IRB_LGD`

Hợp nhất hai nguồn LGD:

- `IRB_MHRR.lgd.irb_tt14_nhnn_lgd_upload`: các model Retail được chọn; `calibration_lgd` thành `LGD_BE`, `downturn_lgd` thành `LGD_DT`.
- `IFRS9_PROVISIONAL.dbo.irb_lgd_upload`: `MODEL_NAME` Corp - secured hoặc Corp - unsecured; `calibration_lgd` thành `LGD_BE`, `LGD` thành `LGD_DT`.

View giữ `MODEL_NAME`, `MODUL`, `PREBIN`, `REBIN` để truy vết. Cần xác minh định nghĩa downturn LGD giữa hai nguồn trước khi so sánh hoặc gộp.

### 5.2 View đầu ra và phân tích

| View | Grain | Nội dung |
|---|---|---|
| `basel.PortfolioEL_Summary` | PROCESS_DATE + POOL_NAME | Account count và arithmetic average PD/LGD/EL |
| `basel.vw_PortfolioEL_Account_ExclDefault` | Account | Account-level output loại rating Default |
| `basel.vw_PortfolioEL_Summary_ExclDefault` | PROCESS_DATE + POOL_NAME | Summary loại Default, kèm OS_AMOUNT |
| `basel.vw_PortfolioEL_Summary_InclDefault` | PROCESS_DATE + POOL_NAME | Summary bao gồm Default, kèm OS_AMOUNT |
| `basel.vw_PortfolioEL_Summary_ByRating` | PROCESS_DATE + POOL_NAME + RATING | Summary theo rating |
| `basel.vw_PortfolioEL_Summary_ByPoolBucketRating` | PROCESS_DATE + POOL_NAME + BUCKET + RATING | Summary theo pool/bucket/rating |
| `basel.vw_PortfolioEL_Summary_ByPoolBucketRating_OS` | PROCESS_DATE + POOL_NAME + BUCKET + RATING | Summary theo pool/bucket/rating, kèm OS_AMOUNT |
| `basel.vw_PortfolioEL_Default_Summary` | PROCESS_DATE + POOL_NAME | Riêng account rating Default |
| `basel.vw_PortfolioEL_Summary_LGD_Sensitivity` | PROCESS_DATE + POOL_NAME | Chênh lệch EL_DT so với EL_BE |

### 5.3 Bảng đầu ra

#### `basel.PortfolioEL_Account`

Grain: một bản ghi cho mỗi `PROCESS_DATE + ACCOUNT_ID`.

Nhóm cột gồm định danh, phân khúc, PD/LGD, EL, metadata LGD và thời điểm calculation. Các ràng buộc trong SQL được cung cấp kiểm soát PD từ 0 đến 1, LGD từ 0 đến 1.05 và EL không âm.

## 6. Staging contract và loader

Các bảng `irb_stage.*` là snapshot đầu vào theo `RUN_ID`. Mapping chính:

| Object | Grain | Vai trò |
|---|---|---|
| `irb_stage.Exposure` | RUN_ID + EXPOSURE_ID | Exposure snapshot và phân loại |
| `irb_stage.CustomerDefault` | RUN_ID + CUSTOMER_ID | Customer default snapshot |
| `irb_stage.PDInput` | RUN_ID + EXPOSURE_ID | PD và assignment metadata |
| `irb_stage.LGDInput` | RUN_ID + EXPOSURE_ID | LGD BE/DT và metadata model |
| `irb_stage.OffBalanceInput` | RUN_ID + SOURCE_RECORD_ID | Off-balance contract và CCF |
| `irb_stage.CollateralInput` | RUN_ID + COLLATERAL_ID | Collateral snapshot |
| `irb_stage.CollateralAllocationInput` | RUN_ID + EXPOSURE_ID + COLLATERAL_ID | Allocation đến exposure |
| `irb_stage.RegulatoryLGDInput` | RUN_ID + EXPOSURE_ID | Regulatory LGD snapshot và provenance |

Các object collateral/Regulatory LGD ở trên có DDL trong repository, nhưng chưa xuất hiện trong inventory database snapshot do owner cung cấp. Cần triển khai hoặc xác minh lại trước khi vận hành validator liên quan.

Loader đã có trong inventory:

- `irb_stage.usp_LoadCustomerDefault @RUN_ID`: nạp customer-level default snapshot.
- `irb_stage.usp_LoadOffBalanceInput @RUN_ID`: nạp record `MODUL = 'lc_bl'` từ `irb_stage.vw_ExposureSource` vào `irb_stage.OffBalanceInput`, resolve approved CCF mapping và ghi input manifest. `PRODUCT_CODE` `B400` và `BAZZ` được loại khỏi Off-balance EAD trước khi mapping và không xuất hiện trong `OffBalanceInput`/manifest; việc loại trừ không đồng nghĩa CCF = 0.
- `irb_stage.usp_LoadPortfolioELInputs @RUN_ID`: nạp PD/LGD từ Portfolio EL views.
- `irb_calc.usp_CalculateEAD @RUN_ID`: tính EAD từ Exposure và OffBalanceInput.
- `basel_irb.usp_CalculateVasicekRiskAnalytics @RUN_ID`: tính Vasicek analytics từ staging và parameter runtime.

Các output theo inventory:

| Schema | Object | Grain/role |
|---|---|---|
| `irb_calc` | `EADResult` | RUN_ID + EXPOSURE_ID; EAD output |
| `irb_calc` | `VasicekRiskAnalytics` | RUN_ID + EXPOSURE_ID; Vasicek result |
| `basel_irb` | `VasicekAccountResult` | Account-level result |
| `basel_irb` | `vw_VasicekAccountResult` | Account-level result view |
| `basel_irb` | `vw_VasicekPortfolioSummary` | Portfolio summary |

Cần đối chiếu thêm định nghĩa view, key, column và row grain bằng `sys.columns`, `sys.indexes` và definition catalog khi lập data dictionary vật lý đầy đủ.

## 7. Công thức Portfolio EL

Ở grain account:

`EL_BE = PD_TTC * LGD_BE`

`EL_DT = PD_TTC * LGD_DT`

Summary hiện tại dùng `AVG()` trung bình số học không trọng số. Đây không phải tỷ lệ EL bình quân gia quyền theo danh mục. `OS_AMOUNT` được tổng hợp riêng và không mặc nhiên là weight trong các phép AVG.

Procedure điều phối được mô tả trong SQL nghiệp vụ: `basel.usp_CalculatePortfolioEL @PROCESS_DATE`.

## 8. Kiểm soát triển khai và các sai khác cần xác minh

1. Đối chiếu inventory object thực tế với DDL repository theo từng môi trường.
2. Collateral chưa triển khai; không coi các DDL/object collateral trong repository là runtime capability. Chỉ chuyển trạng thái khi hoàn tất triển khai và kiểm thử riêng.
3. Đã xác nhận ba `LGDCalibration` CHECK constraints đều giới hạn [0, 1.05], đang enabled và trusted.
4. Đã xác nhận `irb_param.PDCalibration` không có cột `PD_FLOOR`; không còn duplicate column ở database snapshot hiện tại.
5. Xác minh `PDCalibration` vẫn là registry chưa được runtime procedure sử dụng; không coi đây là calculation input.
6. Xác minh `LGDCalibration` chỉ được Regulatory LGD validator sử dụng; không thay thế `LGDInput` trong Vasicek.
7. Đối chiếu đủ source/view permissions, row grain, key uniqueness, nullability và index trước khi chạy loader.
8. Xác nhận tất cả parameter manifest khớp parameter version, effective date và approved records.
9. Thực hiện SQL integration tests trên database kiểm thử; static tests không chứng minh procedure đã chạy với dữ liệu thực.

## 9. Script tham chiếu

- Schema bootstrap: `database/reference/001_schema.sql`
- Staging input: `database/staging/002_input_contract.sql`
- Parameter contract: `database/parameters/003_parameter_contract.sql`
- CCF mapping: `database/parameters/004_ccf_mapping.sql`
- PD floor: `database/parameters/005_pd_floor.sql`
- Regulatory LGD staging: `database/staging/012_regulatory_lgd_input.sql`
- Regulatory LGD validation: `database/validation/usp_ValidateRegulatoryLGDInputs.sql`
- Vasicek calculation: `database/calculations/vasicek/usp_CalculateVasicekRiskAnalytics.sql`
- Migration LGD ceiling: `database/migrations/014_lgd_calibration_ceiling_1_05.sql`
- Parameter contract migration: `database/migrations/015_parameter_contract_lgd_range.sql`

Portfolio EL source SQL là SQL nghiệp vụ do project owner cung cấp; cần lưu script triển khai chính thức vào repository khi được xác nhận.


### 6.1 Nạp Exposure từ contract-level source

Nguồn: `[DEFAULT].[dbo].[ODR_CONTRACT_LEVEL_ECL]` (alias `b`), thông qua `irb_stage.vw_ExposureSource`. Với thẻ tín dụng (`MODUL = 'CC'`), view tra cứu account number tại `DMT.dbo.VISA028_CLEAN` (alias `v`) theo đồng thời `PROCESS_DATE`, `CARD_NUMBER = CONTRACT_ID` và `CUSTOMER_ID`.

| Exposure field | Mapping |
|---|---|
| `PROCESS_DATE` | `EngineRun.PROCESS_DATE`; lọc snapshot cùng ngày |
| `EXPOSURE_ID`, `ACCOUNT_ID` | Nếu `MODUL <> 'CC'`: `CONTRACT_ID`; nếu `MODUL = 'CC'`: `REPLACE(VISA028_CLEAN.ACCOUNT_NUMBER, 'A', '')` |
| `CUSTOMER_ID` | `CUSTOMER_ID` từ source |
| `OUTSTANDING_BALANCE` | `OS_AMOUNT`; source đã quy đổi VND, không nhân/chia tỷ giá |
| `POOL_ID`, `POOL_NAME` | `basel.vw_PortfolioEL_IRB_PD`, ghép theo ngày báo cáo và account |
| `RATING_GRADE` | `RATING` từ PD view |
| `CURRENCY_CODE` | `VND` |
| `SOURCE_SYSTEM`, `SOURCE_RECORD_ID` | `DEFAULT`, `CONTRACT_ID` |

`EXPOSURE_CLASS` được chuẩn hóa từ `POOL_NAME`: `RETAIL_LN_MORTGAGE` → `HOME_MORTGAGE`; `RETAIL_CARD` và `RETAIL_OVERDRAFT` → `QRRE`; các pool `CORP_*` → `CORPORATE`; các pool Retail còn lại → `OTHER_RETAIL`. `IRB_APPROACH` để NULL do nguồn PD view hiện không cung cấp approach.

Loader `irb_stage.usp_LoadExposure @RUN_ID` kiểm tra source snapshot, `ACCOUNT_ID` đã chuẩn hóa, `CONTRACT_ID` nguồn, `OS_AMOUNT`, tính duy nhất của account sau khi ghép VISA/PD và tính đầy đủ của pool mapping. PD mapping được ghép theo `REPORTING_DATE + ACCOUNT_ID`; `SOURCE_RECORD_ID` vẫn lưu `CONTRACT_ID` gốc để truy vết. Loader chạy theo transaction và có thể chạy lại cho cùng RUN_ID. `DEFAULT_FLAG` được để NULL ở bước này; cần chạy `irb_stage.usp_LoadCustomerDefault @RUN_ID` sau đó để cập nhật theo customer-level default snapshot.

Thứ tự nạp dữ liệu:

1. `irb_stage.usp_LoadExposure @RUN_ID`
2. `irb_stage.usp_LoadCustomerDefault @RUN_ID`
3. `irb_stage.usp_LoadPortfolioELInputs @RUN_ID`
4. Các bước EAD và Vasicek theo run control.
