# Data Contract cho Off-balance Exposure và CCF

## Mapping dữ liệu nguồn

Mapping ban đầu được nạp vào `irb_param.CCFMapping` với parameter version `INITIAL`. Tất cả các dòng được gán trạng thái `PENDING_VALIDATION`; không được sử dụng cho regulatory capital run cho đến khi mapping được rà soát và phê duyệt theo quy định NHNN/Basel có liên quan và chính sách nội bộ.

Mapping key là `PARAMETER_VERSION + ERA_CONTRACT_TYPE`. `PRODUCT_TYPE` được lưu như thuộc tính kiểm tra tính nhất quán và phải khớp với phân loại contract từ source system.

## Grain của Staging

`irb_stage.OffBalanceInput` được lưu ở grain source record, không chỉ ở grain account. Một account có thể có nhiều cam kết ngoại bảng, bảo lãnh hoặc thư tín dụng. Vì vậy, primary key là `RUN_ID + SOURCE_RECORD_ID`.

## Công thức tính

Với từng off-balance record đủ điều kiện:

```text
CREDIT_EQUIVALENT_AMOUNT = NOMINAL_AMOUNT * CCF
```

Giá trị `CCF` được áp dụng và `PARAMETER_VERSION` phải được lưu trong staging để có thể tái lập run. Việc tổng hợp EAD ở cấp account chỉ nên kết hợp exposure on-balance đủ điều kiện với credit-equivalent off-balance amount sau khi hoàn tất source reconciliation và kiểm tra product eligibility.

## Kiểm soát bắt buộc

- Từ chối giá trị `ERA_CONTRACT_TYPE` chưa được mapping.
- Từ chối trường hợp `PRODUCT_TYPE` không khớp với mapping đã cấu hình.
- Từ chối source-record identifier bị thiếu hoặc trùng trong cùng một run.
- Kiểm tra nominal amount và CCF không âm, đồng thời nằm trong khoảng [0, 1].
- Giữ mapping được cung cấp ở trạng thái `PENDING_VALIDATION` cho đến khi xác nhận cơ sở regulatory, ý nghĩa tại source system và effective date.
- Không mặc định mapping CCF được cung cấp tự động hợp lệ cho cả FIRB và AIRB.
