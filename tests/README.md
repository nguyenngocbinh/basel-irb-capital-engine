# Chiến lược Kiểm thử

Các kiểm thử phải bao phủ:

1. Tính đầy đủ, tính duy nhất và miền giá trị hợp lệ của dữ liệu đầu vào.
2. Phân loại exposure và điều kiện áp dụng IRB Approach.
3. Parameter floor và các trường hợp biên.
4. Tách biệt calculation path của Retail và Corporate.
5. Tách biệt defaulted và non-defaulted exposure.
6. Các trường hợp tham chiếu của công thức và sai số số học cho phép.
7. Đối soát với kết quả benchmark được tính độc lập.
8. Khả năng tái lập run và truy vết parameter version.\n9. Đăng ký parameter manifest theo `RUN_ID`, bao gồm idempotency, đối soát snapshot và bảo vệ manifest đã tồn tại khỏi bị ghi đè.

Không tạo kiểm thử đạt chỉ dựa trên giả định regulatory chưa được xác minh. Các trường hợp tham chiếu phải dẫn chiếu đến methodology specification đã được phê duyệt.
