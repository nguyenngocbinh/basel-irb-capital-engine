# Nhật ký Quyết định Methodology

| Chủ đề | Quan điểm hiện tại | Trạng thái | Bằng chứng / quyết định còn thiếu |
|---|---|---|---|
| Ranh giới Engine | Độc lập với IFRS 9 ECL | CONFIRMED_INTERNAL | Việc tái sử dụng source parameter cần có bằng chứng về tính tương thích |
| Cơ sở regulatory | Thông tư 14/2025/TT-NHNN, hiệu lực từ ngày 15/09/2025 | REGULATORY_VERIFIED | Xác nhận văn bản sửa đổi trước mỗi lần phát hành |
| IRB Approach | Retail AIRB và Corporate IRB sử dụng calculation path riêng | CONFIRMED_INTERNAL | Xác nhận eligibility ở cấp portfolio và asset class, bao gồm phê duyệt bắt buộc |
| Nguồn PD | PD BASE IFRS 9 nội bộ, được mô tả là TTC / long-run average | PROPOSED | Xác nhận assignment grain, observed default rate lịch sử, calibration, MoC và validation |
| PD assignment | Corporate theo obligor grade; Retail theo pool | REGULATORY_VERIFIED | Xác minh assignment thực tế ở source và phương pháp xây dựng pool đã được tài liệu hóa |
| Retail PD floor | QRRE qualifying revolving retail exposure: 0,10%; Retail exposure khác: 0,05% | REGULATORY_VERIFIED | Xác minh điều kiện QRRE và phân loại subtype của Retail |
| Corporate PD floor | Nhật ký quyết định này chưa chốt giá trị | PROPOSED | Xác nhận quy định tại Điều 42 và mức tối thiểu áp dụng trước khi triển khai |
| Nguồn LGD | `LGD_BE` = long-run average; `LGD_DT` = downturn calibrated | CONFIRMED_INTERNAL | Xác minh economic loss, default-weighting, discounting, workout/recovery data, MoC và source grain |
| Retail LGD floor | Phụ thuộc exposure subtype và tình trạng/giá trị collateral đủ điều kiện; floor của unsecured qualifying QRRE là 50%, unsecured Retail khác là 30% | REGULATORY_VERIFIED | Chỉ triển khai công thức collateral toàn phần/một phần tại Điều 51 sau khi xác nhận collateral data contract |
| Collateral | Chưa xác nhận có collateral data ở cấp account | CONFIRMED_INTERNAL | Không áp dụng secured floor cho Mortgage nếu chưa có bằng chứng collateral đủ điều kiện và điều kiện áp dụng |
| Corporate LGD | Giá trị quy định tại Điều 43 và cách xử lý collateral tại Điều 44 cần calculation path riêng | PROPOSED | Hoàn thiện mapping Corporate subtype và eligible CRM trước khi triển khai |
| EAD | Để ngoài phạm vi thiết kế hiện tại | DEFERRED | Xác định contract và methodology EAD/CCF áp dụng ở giai đoạn sau |
| Corporate maturity | M = 2,5 năm theo Điều 48 | REGULATORY_VERIFIED | Kiểm tra phạm vi và ngoại lệ cụ thể trước khi áp dụng |
| Retail maturity | Không áp dụng máy móc Corporate M = 2,5 | REGULATORY_VERIFIED | Mapping công thức Retail riêng theo Điều 49 |
| Default | Cần calculation path riêng cho defaulted exposure | PROPOSED | Xác nhận default flag, định nghĩa regulatory, cure và cách xử lý ELBE |
| K / RWA | Calculation path riêng theo Retail subtype và Corporate exposure | PROPOSED | Hoàn thiện việc chuyển công thức và numerical benchmark trước khi viết SQL |
