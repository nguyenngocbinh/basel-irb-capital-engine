# Nền tảng quản lý Vasicek Calculation

## 1. Mục tiêu

Tài liệu xác định contract để lưu trữ calculation result có thể tái lập theo `RUN_ID`. Đây là nền tảng kỹ thuật, không phải xác nhận methodology hoặc regulatory approval.

## 2. Run lineage

Mỗi calculation run phải liên kết với:

- `PROCESS_DATE`, `METHODOLOGY_VERSION` và `PARAMETER_VERSION` trong `irb_control.EngineRun`.
- `irb_control.RunInputManifest`: nguồn dữ liệu, extract identifier, row count, distinct exposure count và content hash nếu nguồn cung cấp.
- `irb_control.RunParameterManifest`: parameter type/version, approval status, effective date và số lượng parameter được sử dụng.
- `irb_calc.VasicekRiskAnalytics`: kết quả ở grain `RUN_ID + EXPOSURE_ID`.

Không sử dụng riêng `PROCESS_DATE` làm khóa lịch sử calculation vì một ngày có thể có nhiều lần chạy với methodology hoặc parameter version khác nhau.

## 3. PD Floor

`irb_param.PDFloor` lưu floor theo `EXPOSURE_CLASS + EXPOSURE_SUBCLASS`, parameter version và khoảng hiệu lực. Không seed sẵn giá trị mặc định. Chỉ parameter có `APPROVAL_STATUS = 'APPROVED'` mới được sử dụng trong regulatory calculation.

Không gán QRRE revolver/transactor chỉ từ tên sản phẩm hoặc pool. Cần source indicator và eligibility rule được xác nhận trước khi assignment.

## 4. Default classification

Default status phải được lấy từ nguồn default classification đã được phê duyệt và lưu thành `irb_stage.Exposure.DEFAULT_FLAG`. Không suy luận default chỉ từ `PD = 1`.

Khi nối `PDInput` với `Exposure`, phải đối soát đầy đủ khóa `RUN_ID + EXPOSURE_ID`, kiểm tra NULL và bảo đảm không nhân bản grain. Nếu chưa có default source đã được xác nhận, run phải dừng ở bước validation thay vì tự suy luận.

## 5. Result contract

`irb_calc.VasicekRiskAnalytics` lưu source PD, PD floor, PD sau floor, source LGD, correlation, conditional PD, EL rate và Vasicek UL rate. Các trường LGD được đặt tên rõ là source measure; không đồng nhất với Regulatory LGD.

Các cột UL là Vasicek analytical component. Không sử dụng trực tiếp làm capital amount hoặc RWA khi chưa có EAD, maturity treatment, regulatory scaling và công thức được phê duyệt.

## 6. Triển khai

Thứ tự triển khai và thực thi đầy đủ được mô tả tại [Run-based Vasicek pipeline](run-based-vasicek-pipeline.md). Các object chính:

1. `database/reference/001_schema.sql`
2. Các contract trong `database/staging` và `database/parameters`.
3. `database/parameters/005_pd_floor.sql`
4. `database/controls/005_run_manifest_and_result.sql`
5. `database/controls/006_lgd_input_range_1_05.sql` đối với database đã triển khai staging contract cũ.
6. Các loader `usp_LoadCustomerDefault`, `usp_LoadPortfolioELInputs`.
7. `basel_irb.usp_CalculateVasicekRiskAnalytics @RUN_ID`.

Cần chạy SQL contract tests và integration tests trên SQL Server test database trước khi triển khai môi trường nghiệp vụ. Việc review source code không thay thế kiểm thử thực thi trên database có đủ source views và quyền truy cập.
