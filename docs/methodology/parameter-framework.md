# Khung Parameter IRB

## PD

Tách biệt thiết kế PD assignment và calibration theo từng exposure class. Corporate PD được mapping theo cấu trúc obligor grade phù hợp; Retail PD phải tuân thủ yêu cầu assignment theo pool. Source grain và quy tắc assignment thực tế vẫn cần được xác minh.

PD BASE IFRS 9 nội bộ hiện được mô tả là đã calibration theo TTC / long-run. Đây là bằng chứng hữu ích về nguồn dữ liệu, nhưng tự thân không chứng minh đáp ứng yêu cầu IRB. Engine phải có bằng chứng riêng về historical default observation, tính đại diện, calibration, MoC, validation và mức PD tối thiểu áp dụng.

### Vai trò của PD parameter tables

- `irb_param.PDFloor` là nguồn dữ liệu duy nhất cho PD floor đang được calculation sử dụng. `basel_irb.usp_CalculateVasicekRiskAnalytics` đọc bảng này, kiểm tra effective date, approval status và parameter manifest trước khi áp dụng floor.
- `irb_param.PDCalibration` lưu thông tin calibration theo assignment, gồm `PD_RAW`, `PD_REGULATORY`, calibration basis và evidence. Hiện tại chưa có loader hoặc calculation procedure đọc bảng này; đây là parameter registry, chưa phải runtime input của Vasicek.
- Không lưu PD floor trong `PDCalibration`. Floor được quản trị tập trung tại `PDFloor`, tránh hai nguồn có thể xung đột.

Việc một parameter table có constraint và approval field không đồng nghĩa parameter đó đã được tích hợp vào calculation. Chỉ coi parameter là runtime input khi procedure có đọc, validation và manifest tương ứng.

## Run parameter manifest

`irb_control.RunParameterManifest` ghi nhận parameter runtime được sử dụng cho từng `RUN_ID`. Procedure `irb_control.usp_RegisterRunParameterManifests` tự lấy `PROCESS_DATE` và `PARAMETER_VERSION` từ `irb_control.EngineRun`, không yêu cầu truyền lại các giá trị này từ phía vận hành.

Các parameter type được procedure đăng ký theo runtime contract hiện tại:

- `PD_FLOOR`: bắt buộc cho Vasicek run; chỉ đếm các dòng `PDFloor` đã `APPROVED` và có hiệu lực tại `PROCESS_DATE`.
- `CCF_MAPPING`: chỉ đăng ký khi run có off-balance records; đối soát `OFF_BALANCE_INPUT` manifest và từng record với mapping đã `APPROVED`.
- `PDCalibration` và `LGDCalibration` không được đăng ký bởi procedure này vì hiện chưa phải parameter input trực tiếp của Vasicek calculation. `LGDCalibration` vẫn được sử dụng trong Regulatory LGD validation flow riêng.

Ý nghĩa các trường manifest:

- `EFFECTIVE_DATE` là `EngineRun.PROCESS_DATE`, tức ngày tham chiếu để resolve parameter cho run. Đây không phải `EFFECTIVE_FROM` của parameter record.
- `PARAMETER_COUNT` là số dòng parameter approved thuộc version và hiệu lực tương ứng; không phải số exposure hoặc số pool xuất hiện trong run.
- `APPROVAL_STATUS = 'APPROVED'` chỉ được ghi khi procedure xác nhận các dòng parameter nguồn ở trạng thái approved.

Procedure có tính idempotent: chạy lại với cùng manifest hợp lệ không tạo bản ghi mới. Nếu manifest đã tồn tại nhưng khác parameter version, approval status, effective date hoặc count, procedure dừng và không tự cập nhật. Không chỉnh sửa/xóa parameter rows đã được sử dụng cho run; khi thay đổi bộ parameter, tạo version mới và run mới theo quy trình kiểm soát. Manifest hiện lưu version, ngày hiệu lực và count; việc bảo toàn nội dung parameter rows vẫn cần được đảm bảo bằng quyền truy cập và quy trình governance.


## LGD

Ý nghĩa của các source field được cung cấp cho thiết kế hiện tại:

- `LGD_BE`: long-run average LGD (giữ nguyên tên field nguồn).
- `LGD_DT`: downturn LGD được calibration bằng dữ liệu tổn thất trong giai đoạn downturn (giữ nguyên tên field nguồn).

Tên chuẩn trong Engine nên thể hiện ý nghĩa kinh tế thay vì phụ thuộc tên legacy ở source, ví dụ `LGD_LONG_RUN` và `LGD_DOWNTURN`. Regulatory LGD là parameter được xác định sau khi áp dụng regulatory floor, collateral recognition, adjustment và các yêu cầu liên quan. Không mặc định các source field này đã đáp ứng toàn bộ yêu cầu regulatory.

### Vai trò của LGD parameter tables

- `irb_param.LGDCalibration` là registry của approved LGD assignment. Hiện procedure `irb_stage.usp_ValidateRegulatoryLGDInputs` sử dụng bảng này để đối chiếu Regulatory LGD snapshot theo assignment, hiệu lực, approval, collateral treatment và evidence.
- Procedure Vasicek hiện tại không đọc `LGDCalibration`; calculation tiếp tục sử dụng `irb_stage.LGDInput.LGD_BE` và `LGD_DT`.
- Chưa có procedure tự sinh `RegulatoryLGDInput` từ `LGDCalibration`, cũng chưa có Regulatory LGD calculation engine. Không mô tả registry/validator này như một calculation flow.

Hiện chưa xác nhận có collateral data ở cấp account. Mọi cách xử lý phụ thuộc collateral, đặc biệt với home mortgage exposure, phải để trạng thái chưa kết luận cho đến khi xác lập được eligibility và bằng chứng dữ liệu.

## EAD

EAD được chuyển sang giai đoạn triển khai sau. Không được suy ra EAD hoặc RWA amount chỉ từ PD và LGD.

## Defaulted Exposure

Defaulted exposure cần cách xử lý riêng và phải xác định riêng các parameter áp dụng cho exposure đã default. Không được tạo ELBE bằng cách đổi tên LGD của performing exposure hoặc tái sử dụng in-default curve của IFRS 9 khi chưa validation.

## Capital

Trong tương lai, Engine có thể cung cấp capital rate (K) ở cấp parameter, nhưng phải phân biệt rõ với capital amount và RWA. Không được gọi một phép tính phân tích là regulatory capital cho đến khi toàn bộ input, eligibility, công thức và control liên quan đã được phê duyệt.
