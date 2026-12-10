# Calculation Layer

Chỉ bổ sung calculation procedure sau khi regulatory mapping và methodology nội bộ đã được phê duyệt.

Thiết kế contract ban đầu tách biệt các nội dung:

- Exposure class và điều kiện áp dụng IRB Approach.
- Parameter assignment.
- Performing exposure.
- Defaulted exposure.
- EL và capital rate.
- EAD foundation: `irb_calc.usp_CalculateEAD`, tổng hợp on-balance và CCF-converted off-balance theo exposure.
- RWA và các điều chỉnh regulatory EAD đầy đủ vẫn ở giai đoạn triển khai sau.

Mỗi procedure phải nhận `RUN_ID` tường minh, sử dụng một input snapshot bất biến và ghi output có thể tái lập dựa trên methodology version và parameter version đã lưu.
