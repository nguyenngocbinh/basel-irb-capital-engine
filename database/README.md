# Triển khai Database

Các SQL object được tổ chức theo chức năng:

- `reference/`: dữ liệu tham chiếu regulatory được kiểm soát và phân loại exposure.
- `staging/`: tiếp nhận dữ liệu nguồn và chuẩn hóa.
- `parameters/`: lưu parameter snapshot và thực hiện assignment.
- `calculations/`: các module tính toán theo exposure class và parameter.
- `controls/`: validation, reconciliation và kiểm soát run.
- `validation/`: procedure kiểm tra input contract và parameter assignment.

Sử dụng tên object đầy đủ schema, khai báo rõ data type và precision, định danh run có tính xác định và cơ chế load có thể chạy lặp an toàn (idempotent). Không đưa các summary view bên ngoài vào calculation procedure, trừ khi view đó là một phần được xác định rõ trong contract của procedure.


## Thứ tự triển khai luồng Exposure đến UL

1. Cài đặt schema, run control và input contracts.
2. Nạp Exposure, CustomerDefault, PDInput và LGDInput.
3. Cài đặt OffBalanceInput, CCFMapping và EADResult; nạp manifest và phê duyệt CCF mapping khi có off-balance records.
4. Chạy `irb_calc.usp_CalculateEAD @RUN_ID`.
5. Cài đặt/cập nhật `irb_calc.VasicekRiskAnalytics` theo `database/controls/005_run_manifest_and_result.sql`.
6. Với database đã triển khai Vasicek trước đó, chạy migration `database/migrations/013_vasicek_ead_integration.sql`.
7. Cài đặt procedure `basel_irb.usp_CalculateVasicekRiskAnalytics` và chạy test `tests/sql/vasicek/02_test_vasicek_ead_integration.sql`.
8. Chạy EAD trước Vasicek trong cùng `RUN_ID`.

Migration giữ các kết quả Vasicek lịch sử; các cột EAD/amount của những run cũ được để NULL vì không tự suy diễn lại EAD từ nguồn hiện tại.
