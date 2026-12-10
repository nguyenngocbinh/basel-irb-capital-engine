# Basel IRB Capital Engine

Bộ máy tính toán vốn tín dụng theo phương pháp IRB của Basel, được xây dựng độc lập trên Microsoft SQL Server và định hướng tuân thủ các quy định có liên quan của Ngân hàng Nhà nước Việt Nam.

> **Trạng thái:** Hiện repo đang ở giai đoạn xây dựng nền tảng phương pháp luận và kiến trúc. Đây chưa phải là bộ máy tính toán vốn đã sẵn sàng cho production hoặc được cơ quan quản lý phê duyệt. Các định nghĩa parameter, phân loại exposure, điều kiện áp dụng, floor, xử lý default và công thức phải được phê duyệt, kiểm chứng trước khi sử dụng chính thức.

## Phạm vi

Engine được thiết kế để tách biệt phép tính regulatory IRB khỏi phép tính expected credit loss (ECL) theo IFRS 9.

Các năng lực dự kiến:

- Phân loại exposure và xác định điều kiện áp dụng IRB Approach.
- Ước lượng, calibration, áp dụng floor và validation đối với Probability of Default (PD).
- Xác định Loss Given Default (LGD), bao gồm long-run estimate và downturn estimate.
- Xác định Exposure at Default (EAD) và Credit Conversion Factor (CCF).
- Tách biệt luồng tính toán regulatory cho Retail và Corporate.
- Tính Expected Loss (EL), capital requirement (K) và Risk-Weighted Assets (RWA).
- Kiểm soát chất lượng dữ liệu, quản trị parameter, khả năng tái lập calculation run và audit lineage.

## Nguyên tắc phương pháp luận

1. Phép tính regulatory phải tuân thủ văn bản quy định hiện hành và methodology nội bộ đã được phê duyệt.
2. Retail và Corporate phải có calculation path riêng khi quy định yêu cầu.
3. PD/LGD/EAD từ IFRS 9 không mặc nhiên là regulatory IRB parameter. Việc tái sử dụng phải có bằng chứng về tính tương thích và đáp ứng yêu cầu regulatory.
4. Parameter floor, Margin of Conservatism (MoC), downturn adjustment, maturity treatment, default treatment và eligibility rule phải được xác định tường minh và quản lý version.
5. Không được tự động thay thế input regulatory bị thiếu bằng proxy mà không có phê duyệt.
6. Mỗi run phải lưu process date, methodology version, input snapshot identifier, parameter version, kết quả validation và calculation status.

## Cấu trúc repository

```text
docs/
  deployment/        Hướng dẫn triển khai lần đầu và vận hành định kỳ
  methodology/       Quyết định phương pháp luận và đặc tả tính toán
  regulatory/        Mapping quy định và sổ theo dõi diễn giải
  data-dictionary/   Data contract cho dữ liệu đầu vào/đầu ra
database/
  reference/         Dữ liệu tham chiếu regulatory và phân loại exposure
  staging/           Tiếp nhận và chuẩn hóa dữ liệu đầu vào
  parameters/        Các object PD, LGD, EAD và parameter liên quan
  calculations/      Phép tính Retail, Corporate, EL và capital
  controls/          Quy trình kiểm soát chất lượng và đối soát
config/              Cấu hình mẫu độc lập với môi trường
```

## Kiến trúc dữ liệu

- Hướng dẫn triển khai database lần đầu và vận hành định kỳ: [Hướng dẫn triển khai và vận hành](docs/deployment/initial-deployment-and-periodic-operations.md).
- Danh mục schema, view và dữ liệu đầu vào: [Schema, view và dữ liệu đầu vào](docs/data-dictionary/schema-view-inputs.md).
- Các schema của Engine: `irb_ref`, `irb_stage`, `irb_param`, `irb_calc`, `irb_control`.
- Luồng hoàn chỉnh Exposure → PD → LGD → EAD → Vasicek → UL: [Exposure-to-UL pipeline](docs/methodology/exposure-to-ul-pipeline.md).
- Luồng staging và tính toán Vasicek theo `RUN_ID`: [Run-based Vasicek pipeline](docs/methodology/run-based-vasicek-pipeline.md).
- Nền tảng tính toán EAD: [EAD calculation foundation](docs/methodology/ead-calculation-foundation.md).
- Nền tảng Regulatory LGD và Collateral: [Regulatory LGD & Collateral foundation](docs/methodology/regulatory-lgd-collateral-foundation.md).
- Luồng tích hợp Portfolio EL hiện tham chiếu đến các database nguồn bên ngoài. Các object nguồn được mô tả riêng với object do repo quản lý; xem tài liệu danh mục để biết data lineage và các metadata cần xác minh.

## Giới hạn triển khai giai đoạn đầu

Nền tảng ban đầu chưa triển khai các công thức production cho K, RWA, EAD hoặc defaulted exposure. Các phép tính này phụ thuộc vào quyết định phương pháp luận và mapping regulatory đã được xác minh.

## Quy trình phát triển

- Làm việc trên feature branch.
- Tạo pull request để review.
- Không commit trực tiếp vào `main`.
- Comment trong code chỉ tập trung giải thích logic không hiển nhiên, không dùng để tường thuật nội dung cập nhật.
- Sử dụng Segoe UI làm font mặc định trong tài liệu và presentation.

## Công nghệ

- Database: Microsoft SQL Server / T-SQL.
- Tài liệu: Markdown.
- Kiểm thử: SQL-based test; CI validation sẽ được mở rộng khi phần SQL implementation hoàn thiện.

## Cơ sở pháp lý

Mapping regulatory ban đầu hướng đến Thông tư 14/2025/TT-NHNN và các văn bản sửa đổi, bổ sung hoặc thay thế có liên quan. Trước khi kết luận một kết quả tính toán tuân thủ quy định, phải rà soát mapping đến từng điều khoản trên văn bản pháp lý chính thức đang có hiệu lực.

## Tuyên bố giới hạn

Repo này là dự án triển khai kỹ thuật. Bản thân repo không xác lập sự chấp thuận của cơ quan quản lý, model validation hoặc quyền được áp dụng IRB Approach.
