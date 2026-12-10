# Danh mục schema, view và dữ liệu đầu vào

## 1. Mục đích và phạm vi

Tài liệu này mô tả hai lớp thông tin cần được phân biệt trong Basel IRB Capital Engine:

1. **IRB Engine data contract**: schema và bảng staging/parameter đã được định nghĩa trong repository.
2. **Portfolio EL source integration**: các nguồn PD/LGD và view phục vụ phép tính Portfolio Expected Loss được cung cấp trong SQL nghiệp vụ đính kèm.

Portfolio EL hiện là một luồng phân tích EL dựa trên PD BASE (TTC) và LGD BE/DT. Đây không phải là bằng chứng rằng các bảng nguồn nằm trong repository hoặc đã được triển khai đồng nhất trên mọi môi trường. Cần xác nhận metadata thực tế tại database đích trước khi triển khai.

## 2. Database và schema

### 2.1 Schema trong IRB Engine

Script `database/reference/001_schema.sql` khởi tạo các schema sau:

| Schema | Vai trò | Nhóm object hiện có |
|---|---|---|
| `irb_ref` | Regulatory/reference data | Schema đã tạo; chưa có reference table trong script hiện tại |
| `irb_stage` | Input landing và chuẩn hóa | `Exposure`, `PDInput`, `LGDInput`, `OffBalanceInput` |
| `irb_param` | Parameter và mapping có version | `PDCalibration`, `LGDCalibration`, `CCFMapping` |
| `irb_calc` | Calculation outputs | Schema đã tạo; calculation objects được bổ sung theo từng module |
| `irb_control` | Run control và data quality | `EngineRun`, `ValidationIssue` |

Các schema này thuộc database cài đặt Basel IRB Engine. Tên database vật lý phụ thuộc môi trường triển khai.

### 2.2 Schema nguồn Portfolio EL

SQL nghiệp vụ được cung cấp tham chiếu các database/schema nguồn sau:

| Database | Schema | Object | Vai trò |
|---|---|---|---|
| `IRB_MHRR` | `pd` | `TBL_MAN_FACILITY_RATING_ECL` | PD ở facility/account assignment |
| `IFRS9_ECL` | `basel_irb` | `TBL_MAN_CUST_RATING_ECL_ACCOUNT` | PD ở customer/account-level rating |
| `IRB_MHRR` | `lgd` | `irb_tt14_nhnn_lgd_upload` | LGD Retail và các model được lọc |
| `IFRS9_PROVISIONAL` | `dbo` | `irb_lgd_upload` | LGD Corporate secured/unsecured |
| `DEFAULT` | `dbo` | `ODR_CONTRACT_LEVEL_ECL` | Outstanding balance dùng để bổ sung OS_AMOUNT ở summary |

Đây là source references theo SQL được cung cấp. Chưa có DDL hoặc metadata đầy đủ để xác nhận kiểu dữ liệu, nullability, index và physical ownership của các bảng nguồn.

## 3. View layer cho Portfolio EL

Các view dưới đây được định nghĩa trong schema `basel` của database chạy Portfolio EL SQL.

### 3.1 Input views

#### `basel.vw_PortfolioEL_IRB_PD`

Hợp nhất hai nguồn PD bằng `UNION ALL`.

| Output column | Diễn giải |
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

**Điểm kiểm soát:** do sử dụng `UNION ALL`, hai nguồn phải không tạo duplicate `ACCOUNT_ID` trong cùng `REPORTING_DATE`. Nếu một account xuất hiện ở cả hai nguồn, cần xác định precedence/ownership ở upstream; không tự động loại trùng tại view.

#### `basel.vw_PortfolioEL_IRB_LGD`

Hợp nhất hai nguồn LGD:

- `IRB_MHRR.lgd.irb_tt14_nhnn_lgd_upload`: lọc các `MODEL_NAME` gồm Autoloan, Consumer lending - secured/unsecured, Creditcard, Mortgage, Others và Overdraft. `calibration_lgd` được alias thành `LGD_BE`; `downturn_lgd` thành `LGD_DT`.
- `IFRS9_PROVISIONAL.dbo.irb_lgd_upload`: lọc `MODEL_NAME` = Corp - secured hoặc Corp - unsecured. `calibration_lgd` được alias thành `LGD_BE`; `LGD` được alias thành `LGD_DT`.

View giữ thêm `MODEL_NAME`, `MODUL`, `PREBIN`, `REBIN` để truy vết phân nhóm/mô hình LGD.

**Điểm kiểm soát:** cần bảo đảm uniqueness theo `REPORTING_DATE + ACCOUNT_ID` cho các account liên quan. Không được mặc định `LGD_DT` trong hai source có cùng định nghĩa nếu chưa xác nhận methodology/source mapping.

### 3.2 Output và analytical views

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

### 3.3 Output table

#### `basel.PortfolioEL_Account`

Grain: một record cho mỗi `PROCESS_DATE + ACCOUNT_ID`.

Nhóm cột:

- Identification: `PROCESS_DATE`, `ACCOUNT_ID`, `CUSTOMER_ID`.
- Segmentation: `RATING`, `MODEL_TYPE`, `POOL_ID`, `POOL_NAME`, `BUCKET`, `BUCKET_DESC`.
- Risk parameters: `PD_TTC`, `LGD_BE`, `LGD_DT`.
- EL outputs: `EL_BE`, `EL_DT`.
- LGD lineage: `LGD_MODEL_NAME`, `LGD_MODUL`, `LGD_PREBIN`, `LGD_REBIN`.
- Audit: `CALCULATED_AT`.

Các check constraint trong SQL hiện tại: PD từ 0 đến 1; LGD_BE và LGD_DT từ 0 đến 1.05; EL không âm. Mức trần LGD 1.05 phản ánh rule trong script được cung cấp, không thay thế việc xác nhận quy tắc regulatory hoặc approval của model.

## 4. Dữ liệu đầu vào và grain

### 4.1 PD input

| Thuộc tính | Quy ước theo SQL hiện tại |
|---|---|
| Source | Hai bảng PD ở mục 2.2 |
| Date key | `REPORTING_DATE` |
| Account key | `ACCOUNT_ID` |
| Customer key | `CUSTOMER_ID` |
| Assignment attributes | `RATING`, `MODEL_TYPE`, `POOL_ID`, `POOL_NAME`, `BUCKET`, `BUCKET_DESC` |
| PD field | `PD`, alias thành `PD_TTC` |
| Expected range | 0 đến 1 |
| Assignment grain | Có thể là facility hoặc customer/account theo từng nguồn; cần xác nhận không overlap |

PD được dùng trong luồng này với tên `PD_TTC`, theo mô tả của SQL là Basel IRB PD BASE (TTC). Việc tái sử dụng PD BASE IFRS 9 như regulatory IRB PD cần được quản trị như một internal methodology decision, không suy ra chỉ từ tên cột.

### 4.2 LGD input

| Thuộc tính | Retail/secured/unsecured models | Corporate models |
|---|---|---|
| Source table | `IRB_MHRR.lgd.irb_tt14_nhnn_lgd_upload` | `IFRS9_PROVISIONAL.dbo.irb_lgd_upload` |
| Model filter | Autoloan, Consumer lending - secured/unsecured, Creditcard, Mortgage, Others, Overdraft | Corp - secured, Corp - unsecured |
| Key | REPORTING_DATE + ACCOUNT_ID | REPORTING_DATE + ACCOUNT_ID |
| BE field | `calibration_lgd` | `calibration_lgd` |
| DT field | `downturn_lgd` | `LGD` |
| Lineage fields | MODEL_NAME, MODUL, PREBIN, REBIN | MODEL_NAME, MODUL, PREBIN, REBIN |

Khoảng giá trị được procedure Portfolio EL kiểm tra là 0 đến 1.05 cho cả BE và DT. Dữ liệu missing hoặc invalid bị chặn trước khi insert output.

### 4.3 Outstanding balance

Nguồn: `[DEFAULT].dbo.ODR_CONTRACT_LEVEL_ECL`.

| Field | Vai trò |
|---|---|
| `PROCESS_DATE` | Join với output process date |
| `CONTRACT_ID` | Join với `PortfolioEL_Account.ACCOUNT_ID` |
| `OS_AMOUNT` | Cộng gộp outstanding balance trong các summary có OS |

SQL dùng `LEFT JOIN`, do đó không có matching source row thì account vẫn nằm trong summary nhưng `OS_AMOUNT` có thể không được đóng góp. Cần kiểm soát uniqueness của `PROCESS_DATE + CONTRACT_ID`; nếu nguồn có nhiều dòng cho một contract, phép join có thể nhân bản account và làm sai `COUNT_BIG` cũng như các phép tính AVG.

## 5. Công thức và xử lý

Tại account grain:

`EL_BE = PD_TTC * LGD_BE`

`EL_DT = PD_TTC * LGD_DT`

Summary hiện tại sử dụng `AVG()` arithmetic mean không trọng số theo account cho PD, LGD và EL. Đây không phải portfolio-weighted EL rate. `OS_AMOUNT` được tổng hợp riêng từ bảng ODR; SQL hiện tại không sử dụng OS_AMOUNT làm weight trong AVG hoặc nhân vào EL account.

Procedure điều phối: `basel.usp_CalculatePortfolioEL @PROCESS_DATE`.

Procedure thực hiện kiểm tra:

1. PROCESS_DATE bắt buộc và phải có PD source.
2. PD source không được có NULL/duplicate ACCOUNT_ID trong ngày.
3. LGD source không được duplicate cho account PD tương ứng.
4. PD account phải có key, POOL_NAME và PD hợp lệ.
5. LGD matched phải có BE/DT hợp lệ trong range 0–1.05.
6. Mọi PD account phải match LGD cùng REPORTING_DATE và ACCOUNT_ID.
7. Xóa output của process date rồi insert lại trong transaction; lỗi thì rollback.

## 6. Mapping với IRB Engine staging contract

Portfolio EL view/table ở trên là integration flow hiện có trong SQL nghiệp vụ. Các bảng `irb_stage.*` trong repository là contract tổng quát của IRB Engine; chúng chưa được chứng minh là đã load trực tiếp từ các source table Portfolio EL.

| Portfolio EL field | IRB Engine contract candidate | Lưu ý |
|---|---|---|
| REPORTING_DATE | PROCESS_DATE | Cần thống nhất date semantics và month-end policy |
| ACCOUNT_ID | ACCOUNT_ID / EXPOSURE_ID | Xác nhận một account tương ứng một exposure hay có nhiều facilities |
| CUSTOMER_ID | CUSTOMER_ID | Có thể là obligor key tùy exposure class |
| RATING | RATING_GRADE | Chuẩn hóa domain/value mapping |
| MODEL_TYPE | MODEL_TYPE | Xác nhận taxonomy |
| POOL_ID / POOL_NAME | POOL_ID / POOL_NAME | Retail pool assignment |
| BUCKET / BUCKET_DESC | BUCKET / BUCKET_DESC | Kiểm tra chiều dài và domain |
| PD_TTC | PD_TTC | Phải ghi rõ source, calibration basis, approval và parameter version |
| LGD_MODEL_NAME | MODEL_NAME | Cần mapping model name và exposure class |
| LGD_BE / LGD_DT | LGD_BE / LGD_DT | Cần quyết định lưu ở staging hay parameter snapshot |
| OS_AMOUNT | OUTSTANDING_BALANCE | Xác nhận balance definition, currency và accounting basis |

Không nên copy trực tiếp dữ liệu vào các bảng `irb_param.PDCalibration` hoặc `irb_param.LGDCalibration` chỉ vì cùng tên chỉ tiêu. Parameter tables yêu cầu thêm effective period, exposure class, assignment key, approval status và evidence reference. Source snapshot theo account/date nên đi vào staging trước; parameter governance và account assignment cần được phân tách.

## 7. Data quality controls và reconciliation cần bổ sung

Trước khi dùng dữ liệu trong calculation run, cần có các kiểm soát tối thiểu:

- Source row count và distinct account count theo reporting date, source table, model name.
- Duplicate check trên `REPORTING_DATE + ACCOUNT_ID` ở từng nguồn và sau khi union.
- PD coverage: số account có PD, missing PD, PD ngoài range, distribution theo pool/rating.
- LGD coverage: số account có LGD, missing BE/DT, invalid range, distribution theo MODEL_NAME/MODUL/PREBIN/REBIN.
- Cross-source overlap: account trùng giữa facility PD và customer PD; account trùng giữa hai LGD sources.
- OS coverage và uniqueness: distinct `PROCESS_DATE + CONTRACT_ID`, unmatched contracts, duplicate join candidates.
- Reconciliation giữa PD population, LGD population, account output và summary.
- Lưu source extract ID, load timestamp, methodology version và parameter version để tái lập kết quả.

## 8. Các điểm cần xác nhận từ database owner

SQL hiện có không cung cấp đủ thông tin để kết luận các nội dung sau:

1. Database triển khai thực tế và schema owner của từng source object.
2. Data type, nullability, primary key/index và row-level grain thực tế của các source tables.
3. `PD` ở hai source đã cùng semantics, cùng calibration vintage và cùng approval chưa.
4. Thứ tự ưu tiên khi một account xuất hiện đồng thời trong hai PD sources.
5. Corporate `LGD` field từ `irb_lgd_upload` có cùng định nghĩa với Retail downturn LGD hay không.
6. OS_AMOUNT là balance nào, currency nào, và có đúng một record trên contract/date hay không.
7. Quy tắc xử lý account default và rating NULL. Hai view ExclDefault trong SQL hiện có điều kiện lọc khác nhau: account view không giữ NULL rating, summary view giữ NULL rating.
8. Summary arithmetic mean có đúng mục tiêu phân tích hay cần thêm exposure-weighted metrics.

## 9. Script tham chiếu

- IRB Engine schemas: `database/reference/001_schema.sql`
- Exposure/PD/LGD staging contract: `database/staging/002_input_contract.sql`
- Off-balance input: `database/staging/003_off_balance_input.sql`
- PD/LGD parameter contracts: `database/parameters/003_parameter_contract.sql`
- CCF mapping: `database/parameters/004_ccf_mapping.sql`
- Portfolio EL source SQL: SQL do project owner cung cấp trong phiên làm việc; cần lưu script triển khai chính thức vào repository khi được xác nhận.

