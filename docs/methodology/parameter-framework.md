# Khung Parameter IRB

## PD

Tách biệt thiết kế PD assignment và calibration theo từng exposure class. Corporate PD được mapping theo cấu trúc obligor grade phù hợp; Retail PD phải tuân thủ yêu cầu assignment theo pool. Source grain và quy tắc assignment thực tế vẫn cần được xác minh.

PD BASE IFRS 9 nội bộ hiện được mô tả là đã calibration theo TTC / long-run. Đây là bằng chứng hữu ích về nguồn dữ liệu, nhưng tự thân không chứng minh đáp ứng yêu cầu IRB. Engine phải có bằng chứng riêng về historical default observation, tính đại diện, calibration, MoC, validation và mức PD tối thiểu áp dụng.

## LGD

Ý nghĩa của các source field được cung cấp cho thiết kế hiện tại:

- `LGD_BE`: long-run average LGD (giữ nguyên tên field nguồn).
- `LGD_DT`: downturn LGD được calibration bằng dữ liệu tổn thất trong giai đoạn downturn (giữ nguyên tên field nguồn).

Tên chuẩn trong Engine nên thể hiện ý nghĩa kinh tế thay vì phụ thuộc tên legacy ở source, ví dụ `LGD_LONG_RUN` và `LGD_DOWNTURN`. Regulatory LGD là parameter được xác định sau khi áp dụng regulatory floor, collateral recognition, adjustment và các yêu cầu liên quan. Không mặc định các source field này đã đáp ứng toàn bộ yêu cầu regulatory.

Hiện chưa xác nhận có collateral data ở cấp account. Mọi cách xử lý phụ thuộc collateral, đặc biệt với home mortgage exposure, phải để trạng thái chưa kết luận cho đến khi xác lập được eligibility và bằng chứng dữ liệu.

## EAD

EAD được chuyển sang giai đoạn triển khai sau. Không được suy ra EAD hoặc RWA amount chỉ từ PD và LGD.

## Defaulted Exposure

Defaulted exposure cần cách xử lý riêng và phải xác định riêng các parameter áp dụng cho exposure đã default. Không được tạo ELBE bằng cách đổi tên LGD của performing exposure hoặc tái sử dụng in-default curve của IFRS 9 khi chưa validation.

## Capital

Trong tương lai, Engine có thể cung cấp capital rate (K) ở cấp parameter, nhưng phải phân biệt rõ với capital amount và RWA. Không được gọi một phép tính phân tích là regulatory capital cho đến khi toàn bộ input, eligibility, công thức và control liên quan đã được phê duyệt.
