# Danh mục schema, view và dữ liệu đầu vào

## 1. Mục đích và phạm vi

Tài liệu này mô tả hai lớp thông tin cần được phân biệt trong Basel IRB Capital Engine:

1. **data contract của IRB Engine**: schema và bảng staging/parameter đã được định nghĩa trong repository.
2. **luồng tích hợp dữ liệu nguồn Portfolio EL**: các nguồn PD/LGD và view phục vụ phép tính Expected Loss toàn danh mục (Portfolio EL) được cung cấp trong SQL nghiệp vụ đính kèm.

Portfolio EL hiện là một luồng phân tích EL dựa trên PD BASE (TTC) và LGD BE/DT. Đây không phải là bằng chứng rằng các bảng nguồn nằm trong repository hoặc đã được triển khai đồng nhất trên mọi môi trường. Cần xác nhận metadata thực tế tại database đích trước khi triển khai.

## 2. Database và schema

### 2.1 Schema trong IRB Engine

Script `database/reference/001_schema.sql` khởi tạo các schema sau:

| Schema | Vai trò | Nhóm object hiện có |
|---|---|---|
| `irb_ref` | Regulatory/reference data | Schema đã tạo; chưa có reference table trong script hiện tại |
| `irb_stage` | Tiếp nhận và chuẩn hóa input snapshot | `Exposure`, `PDInput`, `LGDInput`, `CustomerDefault`, `OffBalanceInput`, `CollateralInput`, `CollateralAllocationInput`, `RegulatoryLGDInput` |
| `irb_param` | Parameter và mapping có version | `PDCalibration`, `LGDCalibration`, `CCFMapping` |
| `irb_calc` | Calculation outputs | Schema đã tạo; calculation objects được bổ sung theo từng module |
| `irb_control` | Run control và data quality | `EngineRun`, `ValidationIssue` |

Các schema này thuộc database cài đặt Basel IRB Engine. Tên database vật lý phụ thuộc môi trường triển khai.

### 2.2 Schema nguồn Portfolio EL

SQL nghiệp vụ được cung cấp tham chiếu các database/schema nguồn sau:

| Database | Schema | Object | Vai trò |
|---|---|---|---|
| `IRB_MHRR` | `pd` | `TBL_MAN_FACILITY_RATING_ECL` | PD ở assignment ở cấp facility/account |
| `IFRS9_ECL` | `basel_irb` | `TBL_MAN_CUST_RATING_ECL_ACCOUNT` | PD ở rating ở cấp customer/account |
| `IRB_MHRR` | `lgd` | `irb_tt14_nhnn_lgd_upload` | LGD Retail và các model được lọc |
| `IFRS9_PROVISIONAL` | `dbo` | `irb_lgd_upload` | LGD Corporate secured/unsecured |
| `DEFAULT` | `dbo` | `ODR_CONTRACT_LEVEL_ECL` | Dư nợ dùng để bổ sung OS_AMOUNT ở bảng tổng hợp |

Đây là tham chiếu đến nguồn dữ liệu theo SQL được cung cấp. Chưa có DDL hoặc metadata đầy đủ để xác nhận kiểu dữ liệu, khả năng nhận giá trị NULL, index và quyền sở hữu vật lý của các bảng nguồn.

## 3. Lớp View phục vụ Portfolio EL

Các view dưới đây được định nghĩa trong schema `basel` của database chạy Portfolio EL SQL.

### 3.1 View đầu vào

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

Nguồn thứ nhất là facility rating trong `IRB_MHRR.pd.TBL_MAN_FACILITY_RATING_ECL`; nguồn thứ hai là customer rating trong `IFRS9_ECL.basel_irb.TBL_MAN_CUST_RATING_ECL_ACCOUNT`.

**Điểm kiểm soát:** do sử dụng `UNION ALL`, hai nguồn phải không tạo bản ghi trùng `ACCOUNT_ID` trong cùng `REPORTING_DATE`. Nếu một account xuất hiện ở cả hai nguồn, cần xác định thứ tự ưu tiên/quyền sở hữu dữ liệu ở hệ thống nguồn; không tự động loại trùng tại view.

#### `basel.vw_PortfolioEL_IRB_LGD`

Hợp nhất hai nguồn LGD:

- `IRB_MHRR.lgd.irb_tt14_nhnn_lgd_upload`: lọc các `MODEL_NAME` gồm Autoloan, Consumer lending - secured/unsecured, Creditcard, Mortgage, Others và Overdraft. `calibration_lgd` được alias thành `LGD_BE`; `downturn_lgd` thành `LGD_DT`.
- `IFRS9_PROVISIONAL.dbo.irb_lgd_upload`: lọc `MODEL_NAME` = Corp - secured hoặc Corp - unsecured. `calibration_lgd` được alias thành `LGD_BE`; `LGD` được alias thành `LGD_DT`.

View giữ thêm `MODEL_NAME`, `MODUL`, `PREBIN`, `REBIN` để truy vết phân nhóm/mô hình LGD.

**Điểm kiểm soát:** cần bảo đảm tính duy nhất theo `REPORTING_DATE + ACCOUNT_ID` cho các account liên quan. Không được mặc định `LGD_DT` trong hai nguồn dữ liệu có cùng định nghĩa nếu chưa xác nhận methodology/nguồn dữ liệu mapping.

### 3.2 View đầu ra và phân tích

| View | Grain | Nội dung |
|---|---|---|
| `basel.PortfolioEL_Summary` | PROCESS_DATE + POOL_NAME | Account count và arithmetic average PD/LGD/EL |
| `basel.vw_PortfolioEL_Account_ExclDefault` | Account | Account-level output loại rating Default |
| `basel.vw_PortfolioEL_Summary_ExclDefault` | PROCESS_DATE + POOL_NAME | Summary loại Default, kèm OS_AMOUNT |
| `basel.vw_PortfolioEL_Summary_InclDefault` | PROCESS_DATE + POOL_NAME | Summary bao gồm Default, kèm OS_AMOUNT |
| `basel.vw_PortfolioEL_Summary_ByRating` | PROCESS_DATE + POOL_NAME + RATING | Summary theo rating |
| `basel.vw_PortfolioEL_Summary_ByPoolBucketRating` | PROCESS_DATE + POOL_NAME + BUCKET + RATING | Summary theo pool/bucket/rating |
| `basel.vw_PortfolioEL_Summary_ByPoolBucketRating_OS` | PROCESS_DATE + POOL_NAME + BUCKET + RATING | Summary theo pool/bucket/rating, kèm OS_AMOUNT |
| `basel.vw_PortfolioEL_Default_Summary` | PROCESS_DATE + POOL_NAME | Riêng account có rating Default |
| `basel.vw_PortfolioEL_Summary_LGD_Sensitivity` | PROCESS_DATE + POOL_NAME | Chênh lệch và tỷ lệ EL_DT so với EL_BE |

### 3.3 Bảng đầu ra

#### `basel.PortfolioEL_Account`

Grain: một bản ghi cho mỗi `PROCESS_DATE + ACCOUNT_ID`.

Nhóm cột:

- Thông tin định danh: `PROCESS_DATE`, `ACCOUNT_ID`, `CUSTOMER_ID`.
- Thông tin phân khúc: `RATING`, `MODEL_TYPE`, `POOL_ID`, `POOL_NAME`, `BUCKET`, `BUCKET_DESC`.
- Thông số rủi ro: `PD_TTC`, `LGD_BE`, `LGD_DT`.
- Kết quả EL: `EL_BE`, `EL_DT`.
- Truy vết LGD: `LGD_MODEL_NAME`, `LGD_MODUL`, `LGD_PREBIN`, `LGD_REBIN`.
- Thông tin kiểm toán: `CALCULATED_AT`.

Các ràng buộc kiểm tra trong SQL hiện tại: PD từ 0 đến 1; LGD_BE và LGD_DT từ 0 đến 1.05; EL không âm. Mức trần LGD 1.05 phản ánh quy tắc trong script được cung cấp, không thay thế việc xác nhận quy tắc regulatory hoặc approval của model.

## 4. Dữ liệu đầu vào và grain

### 4.1 Dữ liệu đầu vào PD

| Thuộc tính | Quy ước theo SQL hiện tại |
|---|---|
| Nguồn dữ liệu | Hai bảng PD ở mục 2.2 |
| Khóa ngày | `REPORTING_DATE` |
| Khóa account | `ACCOUNT_ID` |
| Khóa customer | `CUSTOMER_ID` |
| Thuộc tính assignment | `RATING`, `MODEL_TYPE`, `POOL_ID`, `POOL_NAME`, `BUCKET`, `BUCKET_DESC` |
| Trường PD | `PD`, alias thành `PD_TTC` |
| Khoảng giá trị kỳ vọng | 0 đến 1 |
| Grain của assignment | Có thể là facility hoặc customer/account theo từng nguồn; cần xác nhận không overlap |

PD được dùng trong luồng này với tên `PD_TTC`, theo mô tả của SQL là Basel IRB PD BASE (TTC). Việc tái sử dụng PD BASE IFRS 9 như regulatory IRB PD cần được quản trị như một internal methodology decision, không suy ra chỉ từ tên cột.

### 4.2 Dữ liệu đầu vào LGD

| Thuộc tính | Các model Retail/có bảo đảm/không có bảo đảm | Các model Corporate |
|---|---|---|
| Nguồn dữ liệu table | `IRB_MHRR.lgd.irb_tt14_nhnn_lgd_upload` | `IFRS9_PROVISIONAL.dbo.irb_lgd_upload` |
| Điều kiện lọc model | Autoloan, Consumer lending - secured/unsecured, Creditcard, Mortgage, Others, Overdraft | Corp - secured, Corp - unsecured |
| Khóa | REPORTING_DATE + ACCOUNT_ID | REPORTING_DATE + ACCOUNT_ID |
| Trường BE | `calibration_lgd` | `calibration_lgd` |
| Trường DT | `downturn_lgd` | `LGD` |
| Các trường truy vết | MODEL_NAME, MODUL, PREBIN, REBIN | MODEL_NAME, MODUL, PREBIN, REBIN |

Khoảng giá trị được procedure Portfolio EL kiểm tra là 0 đến 1.05 cho cả BE và DT. Dữ liệu bị thiếu hoặc không hợp lệ bị chặn trước khi insert output.

### 4.3 Dư nợ

Nguồn: `[DEFAULT].dbo.ODR_CONTRACT_LEVEL_ECL`.

| Trường | Vai trò |
|---|---|
| `PROCESS_DATE` | Kết nối với output process date |
| `CONTRACT_ID` | Kết nối với `PortfolioEL_Account.ACCOUNT_ID` |
| `OS_AMOUNT` | Cộng gộp outstanding balance trong các bảng tổng hợp có OS |

SQL dùng `LEFT JOIN`, do đó không có bản ghi tương ứng trong nguồn thì account vẫn nằm trong bảng tổng hợp nhưng `OS_AMOUNT` có thể không được đóng góp. Cần kiểm soát tính duy nhất của `PROCESS_DATE + CONTRACT_ID`; nếu nguồn có nhiều dòng cho một contract, phép join có thể nhân bản account và làm sai `COUNT_BIG` cũng như các phép tính AVG.

## 5. Công thức và quy trình xử lý

Tại grain account:

`EL_BE = PD_TTC * LGD_BE`

`EL_DT = PD_TTC * LGD_DT`

Summary hiện tại sử dụng `AVG()` trung bình số học không trọng số giữa các account cho PD, LGD và EL. Đây không phải tỷ lệ EL bình quân gia quyền theo danh mục. `OS_AMOUNT` được tổng hợp riêng từ bảng ODR; SQL hiện tại không sử dụng OS_AMOUNT làm weight trong AVG hoặc nhân vào EL account.

Procedure điều phối: `basel.usp_CalculatePortfolioEL @PROCESS_DATE`.

Procedure thực hiện kiểm tra:

1. PROCESS_DATE bắt buộc và phải có PD nguồn dữ liệu.
2. PD nguồn dữ liệu không được có NULL/bản ghi trùng ACCOUNT_ID trong ngày.
3. LGD nguồn dữ liệu không được bản ghi trùng cho account PD tương ứng.
4. PD account phải có key, POOL_NAME và PD hợp lệ.
5. LGD matched phải có BE/DT hợp lệ trong range 0–1.05.
6. Mọi PD account phải match LGD cùng REPORTING_DATE và ACCOUNT_ID.
7. Xóa output của process date rồi insert lại trong transaction; lỗi thì rollback.

## 6. Mapping với IRB Engine contract của staging

Portfolio EL view/table ở trên là integration flow hiện có trong SQL nghiệp vụ. Các bảng `irb_stage.*` trong repository là contract tổng quát của IRB Engine; chúng chưa được chứng minh là đã load trực tiếp từ các nguồn dữ liệu table Portfolio EL.

| Portfolio EL trường dữ liệu | IRB Engine contract đề xuất mapping | Lưu ý |
|---|---|---|
| REPORTING_DATE | PROCESS_DATE | Cần thống nhất ý nghĩa nghiệp vụ của ngày và quy tắc chuẩn hóa về cuối tháng |
| ACCOUNT_ID | ACCOUNT_ID / EXPOSURE_ID | Xác nhận một account tương ứng một exposure hay có nhiều facilities |
| CUSTOMER_ID | CUSTOMER_ID | Có thể là obligor key tùy exposure class |
| RATING | RATING_GRADE | Chuẩn hóa mapping miền giá trị |
| MODEL_TYPE | MODEL_TYPE | Xác nhận hệ thống phân loại |
| POOL_ID / POOL_NAME | POOL_ID / POOL_NAME | Retail pool assignment |
| BUCKET / BUCKET_DESC | BUCKET / BUCKET_DESC | Kiểm tra chiều dài và domain |
| PD_TTC | PD_TTC | Phải ghi rõ nguồn dữ liệu, calibration basis, approval và parameter version |
| LGD_MODEL_NAME | MODEL_NAME | Cần mapping tên model và exposure class |
| LGD_BE / LGD_DT | LGD_BE / LGD_DT | Cần quyết định lưu ở staging hay snapshot parameter |
| OS_AMOUNT | OUTSTANDING_BALANCE | Xác nhận balance definition, currency và accounting basis |

Không nên copy trực tiếp dữ liệu vào các bảng `irb_param.PDCalibration` hoặc `irb_param.LGDCalibration` chỉ vì cùng tên chỉ tiêu. Parameter tables yêu cầu thêm khoảng thời gian hiệu lực, exposure class, khóa assignment, trạng thái phê duyệt và tham chiếu bằng chứng. Nguồn dữ liệu snapshot theo account/date nên đi vào staging trước; parameter governance và account assignment cần được phân tách.


### 6.1 Luồng staging theo RUN_ID

| Object | Grain | Vai trò |
|---|---|---|
| `irb_stage.Exposure` | RUN_ID + EXPOSURE_ID | Exposure snapshot, phân loại exposure và trạng thái default hiện tại |
| `irb_stage.CustomerDefault` | RUN_ID + CUSTOMER_ID | Lưu `CURRENT_GB` và `DEFAULT_FLAG` 12 tháng từ nguồn DEFAULT |
| `irb_stage.PDInput` | RUN_ID + EXPOSURE_ID | PD BASE/TTC và thuộc tính assignment từ Portfolio EL |
| `irb_stage.LGDInput` | RUN_ID + EXPOSURE_ID | LGD BE/DT và metadata model từ Portfolio EL |

Các loader tương ứng:

- `irb_stage.usp_LoadCustomerDefault @RUN_ID`: nạp customer-level default snapshot và cập nhật `Exposure.DEFAULT_FLAG`.
- `irb_stage.usp_LoadPortfolioELInputs @RUN_ID`: nạp PD/LGD từ `basel.vw_PortfolioEL_IRB_PD` và `basel.vw_PortfolioEL_IRB_LGD`.
- `basel_irb.usp_CalculateVasicekRiskAnalytics @RUN_ID`: tính toán từ staging snapshot và ghi kết quả vào `irb_calc.VasicekRiskAnalytics`.

Adapter Portfolio EL hiện kiểm soát quan hệ một-một giữa `ACCOUNT_ID` và `EXPOSURE_ID` trong cùng run. Nếu source account có nhiều exposure, cần bổ sung contract mapping ở grain facility trước khi sử dụng loader này.

### 6.2 LGD input range

Staging `irb_stage.LGDInput` cho phép `LGD_BE` và `LGD_DT` trong khoảng [0, 1.05], đồng bộ với range được chấp nhận ở Portfolio EL source. Giá trị này chỉ mô tả contract của source measure; không đồng nghĩa LGD vượt 1.00 đã được phê duyệt là Regulatory LGD.

### 6.3 EAD staging và output

| Object | Grain | Vai trò |
|---|---|---|
| `irb_stage.OffBalanceInput` | RUN_ID + SOURCE_RECORD_ID | Off-balance contract, PRODUCT_TYPE, PRODUCT_CODE, nominal amount, CCF, credit equivalent và currency |
| `irb_calc.EADResult` | RUN_ID + EXPOSURE_ID | On-balance EAD, off-balance nominal, off-balance credit equivalent và total EAD |

`irb_calc.usp_CalculateEAD @RUN_ID` tổng hợp `Exposure.OUTSTANDING_BALANCE` với tổng `OffBalanceInput.CREDIT_EQUIVALENT_AMOUNT` theo account. Mỗi run phải có `RunInputManifest.INPUT_NAME = 'OFF_BALANCE_INPUT'`, kể cả khi số dòng bằng 0.

Off-balance CCF được tra cứu theo `PRODUCT_TYPE + PRODUCT_CODE` và đối chiếu với `irb_param.CCFMapping` đã phê duyệt và `RunParameterManifest.PARAMETER_TYPE = 'CCF_MAPPING'`. Currency của từng off-balance record phải khớp currency của exposure. Nếu source không cung cấp currency, không được tự gán currency mặc định.

EAD output hiện là foundation calculation; chưa bao gồm đầy đủ các điều chỉnh regulatory như CRM, collateral, netting, accrued interest hoặc default-specific treatment.

## 7. Các kiểm soát chất lượng dữ liệu và đối soát cần bổ sung

Trước khi dùng dữ liệu trong calculation run, cần có các kiểm soát tối thiểu:

- Nguồn dữ liệu row count và số lượng account duy nhất theo reporting date, nguồn dữ liệu table, tên model.
- Kiểm tra bản ghi trùng trên `REPORTING_DATE + ACCOUNT_ID` ở từng nguồn và sau khi union.
- Mức độ bao phủ PD: số account có PD, bị thiếu PD, PD ngoài range, distribution theo pool/rating.
- Mức độ bao phủ LGD: số account có LGD, bị thiếu BE/DT, không hợp lệ range, distribution theo MODEL_NAME/MODUL/PREBIN/REBIN.
- Cross-nguồn dữ liệu overlap: account trùng giữa facility PD và customer PD; account trùng giữa hai LGD nguồn dữ liệus.
- OS coverage và tính duy nhất: distinct `PROCESS_DATE + CONTRACT_ID`, unmatched contracts, bản ghi trùng join đề xuất mappings.
- Đối soát giữa PD population, LGD population, account output và bảng tổng hợp.
- Lưu nguồn dữ liệu extract ID, thời điểm nạp dữ liệu, methodology version và parameter version để tái lập kết quả.

## 8. Các điểm cần xác nhận từ đơn vị quản trị database

SQL hiện có không cung cấp đủ thông tin để kết luận các nội dung sau:

1. Database triển khai thực tế và schema owner của từng nguồn dữ liệu object.
2. Kiểu dữ liệu, khả năng nhận giá trị NULL, primary key/index và row-level grain thực tế của các nguồn dữ liệu tables.
3. `PD` ở hai nguồn dữ liệu đã cùng ý nghĩa nghiệp vụ, cùng kỳ calibration và cùng approval chưa.
4. Thứ tự ưu tiên khi một account xuất hiện đồng thời trong hai PD nguồn dữ liệus.
5. Corporate `LGD` trường dữ liệu từ `irb_lgd_upload` có cùng định nghĩa với Retail downturn LGD hay không.
6. OS_AMOUNT là balance nào, currency nào, và có đúng một record trên contract/date hay không.
7. Quy tắc xử lý account default và rating NULL. Hai view ExclDefault trong SQL hiện có điều kiện lọc khác nhau: view ở cấp account không giữ NULL rating, bảng tổng hợp view giữ NULL rating.
8. Summary arithmetic mean có đúng mục tiêu phân tích hay cần thêm chỉ tiêu bình quân gia quyền theo exposure.

## 9. Script tham chiếu

- IRB Engine schemas: `database/reference/001_schema.sql`
- Exposure/PD/LGD contract của staging: `database/staging/002_input_contract.sql`
- Off-balance input: `database/staging/003_off_balance_input.sql`, `010_collateral_input.sql`, `011_collateral_allocation_input.sql`, `012_regulatory_lgd_input.sql`
- PD/LGD parameter contracts: `database/parameters/003_parameter_contract.sql`
- CCF mapping: `database/parameters/004_ccf_mapping.sql`
- Portfolio EL nguồn dữ liệu SQL: SQL do project owner cung cấp trong phiên làm việc; cần lưu script triển khai chính thức vào repository khi được xác nhận.



### 6.4 Regulatory LGD và Collateral

| Object | Grain | Vai trò |
|---|---|---|
| `irb_stage.CollateralInput` | RUN_ID + COLLATERAL_ID | Giá trị tài sản bảo đảm, loại tài sản, ngày định giá, currency và nguồn |
| `irb_stage.CollateralAllocationInput` | RUN_ID + EXPOSURE_ID + COLLATERAL_ID | Phân bổ collateral đến từng exposure; hỗ trợ một collateral phân bổ cho nhiều exposure |
| `irb_stage.RegulatoryLGDInput` | RUN_ID + EXPOSURE_ID | Snapshot Regulatory LGD, assignment, collateral treatment, parameter version và rule provenance |

`irb_stage.RegulatoryLGDInput` là contract riêng, không thay thế `irb_stage.LGDInput.LGD_BE/LGD_DT`. Regulatory LGD phải match assignment đang hiệu lực và được phê duyệt trong `irb_param.LGDCalibration`, theo `PARAMETER_VERSION + EXPOSURE_CLASS + ASSIGNMENT_LEVEL + ASSIGNMENT_KEY`.

Procedure `irb_stage.usp_ValidateRegulatoryLGDInputs @RUN_ID` đối chiếu ba input manifests, exposure coverage, approved LGD calibration, valuation date, currency và tổng phân bổ collateral. Allocation amount được lưu theo currency của collateral; chưa có FX conversion hoặc regulatory haircut.

Các bảng này chưa xác định collateral eligibility, haircut, lien priority, guarantee substitution hoặc secured/unsecured LGD floor. Chúng là staging và validation contracts, không phải calculation engine.
