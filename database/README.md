# Triển khai Database

Các SQL object được tổ chức theo chức năng:

- `reference/`: dữ liệu tham chiếu regulatory được kiểm soát và phân loại exposure.
- `staging/`: tiếp nhận dữ liệu nguồn và chuẩn hóa.
- `parameters/`: lưu parameter snapshot và thực hiện assignment.
- `calculations/`: các module tính toán theo exposure class và parameter.
- `controls/`: validation, reconciliation và kiểm soát run.
- `validation/`: procedure kiểm tra input contract và parameter assignment.

Sử dụng tên object đầy đủ schema, khai báo rõ data type và precision, định danh run có tính xác định và cơ chế load có thể chạy lặp an toàn (idempotent). Không đưa các summary view bên ngoài vào calculation procedure, trừ khi view đó là một phần được xác định rõ trong contract của procedure.
