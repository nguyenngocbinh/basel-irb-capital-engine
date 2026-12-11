# Triển khai Database

Các SQL object được tổ chức theo chức năng:

- `reference/`: dữ liệu tham chiếu regulatory được kiểm soát và phân loại exposure.
- `staging/`: tiếp nhận dữ liệu nguồn và chuẩn hóa.
- `parameters/`: lưu parameter snapshot và thực hiện assignment.
- `calculations/`: các module tính toán theo exposure class và parameter.
- `controls/`: validation, reconciliation và kiểm soát run.
- `validation/`: procedure kiểm tra input contract và parameter assignment.
- `migrations/`: tập trung toàn bộ script nâng cấp database hiện hữu theo thứ tự phiên bản. Không đặt migration trong `staging/` hoặc `parameters/`; hai thư mục này chỉ chứa DDL khởi tạo và object runtime.

Sử dụng tên object đầy đủ schema, khai báo rõ data type và precision, định danh run có tính xác định và cơ chế load có thể chạy lặp an toàn (idempotent). Không đưa các summary view bên ngoài vào calculation procedure, trừ khi view đó là một phần được xác định rõ trong contract của procedure.

## Tài liệu triển khai

Tham khảo [Hướng dẫn triển khai lần đầu và vận hành định kỳ](../docs/deployment/initial-deployment-and-periodic-operations.md) để biết:

- Điều kiện môi trường và kết nối nguồn dữ liệu.
- Thứ tự chạy DDL cho database mới.
- Phân biệt script cài đặt mới và migration cho database hiện hữu.
- Chuẩn bị PD floor, CCF mapping và đăng ký run parameter manifests bằng `irb_control.usp_RegisterRunParameterManifests`.
- Nạp input, chạy EAD trước Vasicek và đối soát kết quả theo RUN_ID.
- Quy trình chạy định kỳ, rerun, kiểm thử và xử lý lỗi.

## Thứ tự triển khai luồng Exposure đến UL

1. Cài đặt schema, run control và input contracts.
2. Nạp CustomerDefault trước Exposure; Exposure lấy `DEFAULT_FLAG` từ CustomerDefault và cập nhật `CUSTOMER_DEFAULT.DISTINCT_EXPOSURE_COUNT` sau khi load.
3. Nạp PDInput sau Exposure, tiếp đó nạp LGDInput sau PDInput; chạy `usp_ValidatePortfolioELInputs` để đối soát population.
4. Nạp OffBalanceInput và manifest; phê duyệt CCF mapping khi có off-balance records.
5. Nạp và phê duyệt PD Floor theo parameter version và effective date của run.
6. Chạy `irb_control.usp_RegisterRunParameterManifests @RUN_ID` để đăng ký `PD_FLOOR` và tự động đăng ký `CCF_MAPPING` nếu run có off-balance records.
7. Chạy `irb_calc.usp_CalculateEAD @RUN_ID`.
8. Cài đặt/cập nhật `irb_calc.VasicekRiskAnalytics` theo `database/controls/005_run_manifest_and_result.sql`.
9. Với database đã triển khai Vasicek trước đó, đánh giá và chạy migration `database/migrations/013_vasicek_ead_integration.sql`.
10. Cài đặt procedure `basel_irb.usp_CalculateVasicekRiskAnalytics` và chạy test `tests/sql/vasicek/02_test_vasicek_ead_integration.sql`.
11. Chạy EAD trước Vasicek trong cùng `RUN_ID`.

## Migration parameter và Regulatory LGD

Với database đã triển khai trước thay đổi này, đánh giá và chạy `database/migrations/015_parameter_contract_lgd_range.sql` sau khi backup. Migration dừng nếu `PDCalibration.PD_FLOOR` đang chứa giá trị; cần export/đối soát dữ liệu đó trước khi chạy, không tự động chuyển sang `PDFloor` vì hai bảng có grain và assignment contract khác nhau.

`LGDCalibration` hiện được dùng bởi Regulatory LGD validator để kiểm tra assignment; Vasicek calculation vẫn đọc `LGDInput.LGD_BE` và `LGD_DT`. `PDCalibration` hiện là registry chưa được runtime procedure sử dụng; `PDFloor` mới là nguồn PD floor runtime duy nhất.


## Quy ước Migration

Tất cả script thay đổi cấu trúc hoặc constraint của database đã triển khai phải nằm trong `database/migrations/` và dùng số thứ tự tăng dần. Không đặt migration trong `database/staging/` hoặc `database/parameters/`. DDL tạo mới cho cài đặt lần đầu tiếp tục nằm cạnh nhóm object tương ứng.

Migration hiện có:

| Script | Phạm vi |
|---|---|
| `007_lgd_input_range_1_05.sql` | Nâng giới hạn LGD của staging |
| `008_off_balance_currency.sql` | Bổ sung currency cho off-balance input |
| `009_off_balance_product_code.sql` | Chuẩn hóa contract type thành product code |
| `013_vasicek_ead_integration.sql` | Bổ sung EAD vào Vasicek result |
| `014_lgd_calibration_ceiling_1_05.sql` | Nâng giới hạn LGD calibration |
| `015_parameter_contract_lgd_range.sql` | Loại bỏ PD floor trùng lặp và đồng bộ Regulatory LGD range |
