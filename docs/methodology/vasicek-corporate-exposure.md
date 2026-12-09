# Vasicek Risk Analytics — Corporate Exposure

## 1. Phạm vi

Tài liệu này mô tả phương pháp tính toán tạm thời đối với nhóm Corporate trong module Vasicek Risk Analytics.

Các `POOL_NAME` thuộc nhóm Corporate:

- `CORP_LARGE_LOAN`
- `CORP_MEDIUM_LOAN`
- `CORP_SMALL_LOAN`

Các pool trên được phân loại là `CORPORATE`, không được gộp vào `OTHER_RETAIL`. Retail và Corporate sử dụng các hàm tính Asset Correlation riêng biệt.

Đây là đặc tả tính toán tạm thời, không đồng nghĩa với việc các pool đã đáp ứng điều kiện áp dụng một IRB Approach cụ thể hoặc phương pháp đã được phê duyệt để sử dụng trong tính toán vốn chính thức.

## 2. Corporate Asset Correlation

Tạm thời áp dụng công thức Basel Corporate Asset Correlation cho cả ba Corporate pool:

\[
R(PD)=0.12\times\frac{1-e^{-50PD}}{1-e^{-50}}
+0.24\times\left(1-\frac{1-e^{-50PD}}{1-e^{-50}}\right)
\]

Trong đó:

- \(PD\): Regulatory PD ở cấp account sau khi áp dụng PD Floor tương ứng.
- \(R\): Asset Correlation.
- Asset Correlation biến thiên trong khoảng từ 12% đến 24% theo giá trị PD.

Trong giai đoạn hiện tại, chưa áp dụng Corporate SME size adjustment. Việc áp dụng điều chỉnh này yêu cầu xác định SME theo tiêu chí phù hợp và có dữ liệu annual sales/turnover đã được kiểm chứng. Tên pool có chứa `SMALL` hoặc `MEDIUM` không đủ cơ sở để kết luận exposure đáp ứng điều kiện SME theo quy định.

## 3. Pool Mapping

| POOL_NAME | EXPOSURE_CLASS | Asset Correlation |
|---|---|---|
| `CORP_LARGE_LOAN` | `CORPORATE` | Corporate function |
| `CORP_MEDIUM_LOAN` | `CORPORATE` | Corporate function |
| `CORP_SMALL_LOAN` | `CORPORATE` | Corporate function |

Mapping này phục vụ phân luồng trong calculation engine, không thay thế việc đánh giá regulatory exposure classification và IRB eligibility.

## 4. PD Floor

Corporate PD Floor phải được định nghĩa thành parameter riêng, có cơ sở methodology và được quản lý phiên bản. Không mặc định sử dụng PD Floor của Retail cho Corporate.

Cho đến khi Corporate PD Floor được xác nhận trong methodology đã phê duyệt, giá trị cấu hình phải được ghi nhận là provisional. PD Floor được áp dụng trước khi tính Asset Correlation và Conditional PD.

Các account đã default (`PD = 1`) được xử lý theo nhánh riêng và không tham gia phép biến đổi Vasicek dành cho non-defaulted exposure.

## 5. Vasicek Conditional PD và Capital

Đối với Corporate account chưa default, tính Conditional PD tại confidence level 99.9%:

\[
PD_{99.9}=\Phi\left(
\frac{\Phi^{-1}(PD)+\sqrt{R}\,\Phi^{-1}(0.999)}
{\sqrt{1-R}}
\right)
\]

Conditional PD tại confidence level 75% được giữ lại để phục vụ phân tích và so sánh rủi ro:

\[
PD_{75}=\Phi\left(
\frac{\Phi^{-1}(PD)+\sqrt{R}\,\Phi^{-1}(0.75)}
{\sqrt{1-R}}
\right)
\]

Thành phần capital tạm tính:

\[
K=LGD\times(PD_{99.9}-PD)
\]

Thực hiện tính riêng theo từng LGD measure được quy định trong input contract của procedure, ví dụ Best Estimate và Downturn.

Đặc tả này chỉ bao gồm thành phần Vasicek Unexpected Loss. Công thức hiện tại chưa bao gồm đầy đủ regulatory risk-weight function, maturity adjustment, scaling factor, exposure amount và RWA.

## 6. Implementation và Data Validation

1. Kiểm tra mỗi giá trị nguồn `POOL_NAME` thuộc danh sách pool đã được khai báo và hỗ trợ.
2. Kiểm tra PD và LGD không được NULL và nằm trong miền giá trị hợp lệ.
3. Chỉ áp dụng PD Floor cho non-defaulted account; giữ nguyên `PD = 1` đối với defaulted account.
4. Điều hướng Corporate pool sang Corporate Asset Correlation function; Retail pool sử dụng Retail function tương ứng.
5. Xử lý defaulted exposure trong calculation branch riêng.
6. Ghi nhận methodology version và PD Floor được cấu hình cho từng run.
7. Chưa áp dụng SME size adjustment cho đến khi SME qualification rule và dữ liệu turnover được xác nhận, kiểm chứng.

## 7. Các vấn đề Methodology cần xác nhận

- Xác nhận Corporate PD Floor và cơ sở regulatory/internal policy tương ứng.
- Xác nhận `CORP_MEDIUM_LOAN` và `CORP_SMALL_LOAN` được phân nhóm theo borrower size, facility size hay tiêu chí khác.
- Đánh giá khả năng sử dụng dữ liệu annual sales/turnover và SME qualification rule để áp dụng SME size adjustment.
- Xác nhận IRB Approach áp dụng và các yêu cầu regulatory liên quan trước khi mở rộng phép tính sang production capital/RWA.
