# Data Contract

Mỗi data contract đầu vào phải mô tả đầy đủ:

- Định nghĩa nghiệp vụ và mục đích regulatory.
- Source system, schema, table và field.
- Grain và business key.
- Ý nghĩa của effective date / process date.
- Data type, unit, currency, range, nullability và valid value.
- Logic transformation và assignment.
- Kiểm soát reconciliation và completeness.
- Data lineage và source snapshot identifier.

Các khóa chung tối thiểu cần đánh giá gồm `PROCESS_DATE`, exposure identifier, customer/obligor identifier, pool hoặc grade, methodology version và parameter version. Key contract cuối cùng phải dựa trên source metadata đã xác minh, không suy đoán từ tên cột.
