# Nguồn dữ liệu và ánh xạ Default Flag

## 1. Nguồn dữ liệu

Nguồn customer-level default classification:

`[DEFAULT].[dbo].[ODR_CUSTOMER_LEVEL_ECL]`

Các cột được sử dụng:

| Cột nguồn | Ý nghĩa trong IRB Engine |
|---|---|
| `PROCESS_DATE` | Ngày snapshot |
| `CUSTOMER_ID` | Khóa khách hàng |
| `CURRENT_GB` | Trạng thái default hiện tại tại ngày báo cáo |
| `DEFAULT_FLAG` | Trạng thái default phát sinh trong cửa sổ 12 tháng |

Hai trường `CURRENT_GB` và `DEFAULT_FLAG` có miền giá trị nguồn là 0/1.

## 2. Quy tắc mapping

- `CURRENT_GB` được chuẩn hóa thành `irb_stage.CustomerDefault.DEFAULT_FLAG_CURR`.
- `DEFAULT_FLAG` được chuẩn hóa thành `irb_stage.CustomerDefault.DEFAULT_FLAG_12M`.
- `irb_stage.Exposure.DEFAULT_FLAG` nhận giá trị từ `DEFAULT_FLAG_CURR`.
- `DEFAULT_FLAG_12M` được lưu riêng, không thay thế trạng thái default tại ngày báo cáo.
- Join key là `RUN_ID + PROCESS_DATE + CUSTOMER_ID`; ngày được lấy từ `irb_control.EngineRun`, customer được chuẩn hóa về chuỗi đã trim hai đầu.

Không suy luận default từ PD, rating hoặc DPD trong loader này.

## 3. Grain và kiểm soát

Bảng staging có grain `RUN_ID + CUSTOMER_ID`. Loader dừng nếu:

- Không tìm thấy EngineRun hoặc Exposure staging cho RUN_ID.
- Nguồn không có dữ liệu tại PROCESS_DATE.
- CUSTOMER_ID rỗng/NULL.
- Một trong hai flag NULL hoặc nằm ngoài miền 0/1.
- Nguồn trùng CUSTOMER_ID trong cùng PROCESS_DATE.
- Có exposure không ghép được với customer default record.
- Sau mapping vẫn còn Exposure.DEFAULT_FLAG NULL.

Loader cập nhật `irb_control.RunInputManifest` với INPUT_NAME = `CUSTOMER_DEFAULT` để lưu lineage của nguồn.

## 4. Triển khai

Thứ tự triển khai bổ sung:

1. `database/staging/004_customer_default_input.sql`
2. `database/staging/005_load_customer_default.sql`
3. `tests/sql/vasicek/05_test_customer_default_contract.sql`

Điều kiện tiên quyết: các schema, `irb_control.EngineRun`, `irb_control.RunInputManifest`, `irb_stage.Exposure` và `irb_stage.Exposure.DEFAULT_FLAG` đã được tạo; database `DEFAULT` và view nguồn phải truy cập được từ database IRB Engine.

## 5. Cách chạy

```sql
EXEC irb_stage.usp_LoadCustomerDefault
    @RUN_ID = 1;
```

Loader lấy PROCESS_DATE từ EngineRun, không nhận ngày báo cáo độc lập để tránh lệch snapshot. Thủ tục có thể chạy lại cho cùng RUN_ID; dữ liệu customer default và Exposure.DEFAULT_FLAG được nạp lại trong cùng transaction.

## 6. Giới hạn

Loader không xác nhận tính đúng đắn nghiệp vụ của quy tắc xác định default trong hệ thống nguồn. Việc sử dụng CURRENT_GB làm trạng thái default tại reporting date cần được quản trị theo định nghĩa default và policy đã được phê duyệt của ngân hàng. FIRST_TO_DEFAULT, DPD và nhóm nợ được giữ ngoài contract loader ở giai đoạn này do chưa có xác nhận kiểu dữ liệu và mục đích sử dụng trong calculation.
