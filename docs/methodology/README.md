# Methodology

Thư mục này lưu các đặc tả methodology đã được phê duyệt. Mỗi quyết định methodology phải ghi nhận cơ sở regulatory, công thức, input grain, cách xử lý dữ liệu thiếu, bằng chứng validation, đơn vị chịu trách nhiệm, effective date và version.

## Trạng thái quyết định

Sử dụng thống nhất các trạng thái sau:

- `PROPOSED`: đang thảo luận; chưa phải chỉ thị triển khai.
- `CONFIRMED_INTERNAL`: thiết kế nội bộ đã thống nhất, vẫn cần regulatory validation.
- `REGULATORY_VERIFIED`: đã mapping với văn bản pháp lý chính thức đang có hiệu lực và được rà soát.
- `APPROVED`: đã được phê duyệt chính thức cho mục đích sử dụng xác định.
- `DEFERRED`: chủ động đưa ra ngoài phạm vi của giai đoạn triển khai hiện tại.

Không được xem một giả định ở trạng thái đề xuất là methodology đã được phê duyệt.


## Regulatory LGD và Collateral

- `regulatory-lgd-collateral-foundation.md`: đặc tả staging và validation foundation. Trạng thái: nền tảng data contract; chưa có regulatory haircut, collateral eligibility hoặc công thức Regulatory LGD được phê duyệt.
