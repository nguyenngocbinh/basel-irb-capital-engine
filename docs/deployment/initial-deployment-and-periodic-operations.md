# Hướng dẫn triển khai và vận hành Basel IRB Capital Engine

## 1. Mục đích và phạm vi

Tài liệu này hướng dẫn cài đặt database lần đầu và thực hiện calculation run định kỳ cho luồng hiện có:

`Exposure → PD → LGD → EAD → Vasicek → EL / VaR / UL`

Phạm vi triển khai hiện tại:
- Database engine trên Microsoft SQL Server.
- Exposure, PD, LGD, Customer Default và Off-balance input theo `RUN_ID`.
- EAD foundation sử dụng on-balance và off-balance quy đổi theo CCF đã được phê duyệt.
- Vasicek risk analytics sử dụng PD floor, LGD BE/DT và EAD snapshot.

**Giới hạn:** đây là hướng dẫn triển khai kỹ thuật cho nền tảng hiện tại, không phải xác nhận engine đã sẵn sàng production, đã được model validation hoặc được cơ quan quản lý phê duyệt. Kết quả UL hiện tại không phải capital requirement `K` hoặc RWA. EAD và LGD source cũng chưa mặc nhiên là regulatory EAD/LGD hoàn chỉnh.

## 2. Điều kiện trước triển khai

### 2.1 Môi trường

- Microsoft SQL Server hỗ trợ các cú pháp T-SQL đang dùng trong repository.
- Tài khoản triển khai có quyền tạo schema, table, index, function, procedure và constraint.
- Tài khoản vận hành có quyền đọc nguồn dữ liệu, ghi staging, parameter manifest và calculation output.
- Xác định database đích, schema owner, lịch backup và cơ chế kiểm soát thay đổi SQL.
- Chuẩn hóa ngày báo cáo theo quy ước của nguồn dữ liệu. `PROCESS_DATE` trong engine là kiểu `date`; không tự đổi ngày báo cáo nếu chưa thống nhất với source.

### 2.2 Kết nối nguồn dữ liệu

Các procedure hiện tại tham chiếu trực tiếp các object ngoài repository:

| Nguồn | Object | Mục đích |
|---|---|---|
| Portfolio EL | `basel.vw_PortfolioEL_IRB_PD` | PD source theo reporting date và account |
| Portfolio EL | `basel.vw_PortfolioEL_IRB_LGD` | LGD BE/DT source theo reporting date và account |
| Default | `[DEFAULT].[dbo].[ODR_CUSTOMER_LEVEL_ECL]` | Customer default snapshot |

Trước khi triển khai cần xác nhận các view và database nguồn tồn tại trong cùng SQL Server instance hoặc được truy cập qua cơ chế được ngân hàng phê duyệt. Các view Portfolio EL phải trả về đúng các cột mà loader sử dụng; nguồn Default phải có `PROCESS_DATE`, `CUSTOMER_ID`, `CURRENT_GB` và `DEFAULT_FLAG`.

Tài liệu nguồn và mapping chi tiết: [Schema, view và dữ liệu đầu vào](../data-dictionary/schema-view-inputs.md).

### 2.3 Quy ước dữ liệu bắt buộc

- Một `RUN_ID` đại diện cho một input snapshot và một bộ `PROCESS_DATE`, `METHODOLOGY_VERSION`, `PARAMETER_VERSION`.
- Grain hiện tại của adapter Portfolio EL là một `EXPOSURE_ID` cho mỗi `ACCOUNT_ID` trong một run. Trường hợp một account có nhiều facility/exposure chưa được adapter hiện tại hỗ trợ.
- `Exposure.CUSTOMER_ID` phải khớp với customer key trong nguồn Default.
- `PD_TTC` nằm trong [0, 1]; `LGD_BE` và `LGD_DT` nằm trong [0, 1.05].
- Mỗi performing exposure phải khớp đúng một `PDFloor` đã được phê duyệt, đúng `PARAMETER_VERSION`, `EXPOSURE_CLASS`, `POOL_NAME` và effective date.
- Nếu có off-balance record thuộc phạm vi tính, mỗi record phải khớp một CCF mapping đã được phê duyệt theo `PARAMETER_VERSION + PRODUCT_TYPE + PRODUCT_CODE`. `PRODUCT_CODE` `B400` và `BAZZ` được loại khỏi phạm vi Off-balance EAD theo quyết định nghiệp vụ.
- Currency của off-balance record phải khớp currency của exposure.

## 3. Triển khai database lần đầu

Thực hiện trên database đích mới. Mở SQL Server Management Studio hoặc công cụ triển khai SQL tương đương, chọn đúng database trước khi chạy từng script.

### 3.1 Thứ tự chạy DDL

Chạy các script sau theo thứ tự:

| Thứ tự | Script | Nội dung |
|---:|---|---|
| 1 | `database/reference/001_schema.sql` | Tạo schema và `irb_control.EngineRun` |
| 2 | `database/staging/002_input_contract.sql` | Tạo `Exposure`, `PDInput`, `LGDInput` và validation issue |
| 3 | `database/parameters/003_parameter_contract.sql` | Tạo PD/LGD calibration parameter tables |
| 4 | `database/staging/003_off_balance_input.sql` | Tạo off-balance staging |
| 5 | `database/staging/004_customer_default_input.sql` | Tạo customer default staging |
| 6 | `database/parameters/004_ccf_mapping.sql` | Tạo CCF mapping và seed mapping trạng thái pending |
| 7 | `database/parameters/005_pd_floor.sql` | Tạo PD floor parameter table |
| 8 | `database/parameters/006_seed_pd_floor.sql` | Seed PD floor ở trạng thái `PENDING_VALIDATION`; phải cấu hình ngày hiệu lực đã được phê duyệt |
| 9 | `database/controls/005_run_manifest_and_result.sql` | Tạo input/parameter manifest và Vasicek result table |
| 10 | `database/controls/006_register_run_parameter_manifests.sql` | Tạo procedure đăng ký parameter manifest theo RUN_ID |
| 11 | `database/controls/007_ead_result.sql` | Tạo EAD result table |
| 12 | `database/staging/007_customer_default_source_view.sql` | Tạo adapter view cho Customer Default source |
| 13 | `database/staging/008_exposure_source_view.sql` | Tạo PD-derived Exposure source view |
| 14 | `database/staging/009_load_exposure.sql` | Tạo Exposure loader |
| 15 | `database/staging/005_load_customer_default.sql` | Tạo Customer Default loader |
| 16 | `database/staging/006_load_portfolio_el_inputs.sql` | Tạo `usp_LoadPDInput` |
| 17 | `database/staging/010_load_lgd_input.sql` | Tạo `usp_LoadLGDInput`, chỉ load LGD thuộc PD population |
| 18 | `database/staging/011_validate_portfolio_el_inputs.sql` | Tạo `usp_ValidatePortfolioELInputs` |
| 19 | `database/staging/012_load_off_balance_input.sql` | Tạo `usp_LoadOffBalanceInput` |
| 20 | `database/calculations/ead/usp_CalculateEAD.sql` | Tạo EAD calculation procedure |
| 21 | `database/calculations/vasicek/usp_CalculateVasicekRiskAnalytics.sql` | Tạo Normal CDF/Inverse functions và Vasicek procedure |

Các script có thể chứa `GO`; cần chạy bằng client hiểu batch separator này (ví dụ SSMS hoặc sqlcmd).

### 3.2 Script không chạy trong cài đặt mới

Các file dưới đây là migration/điều chỉnh cho database đã tồn tại ở phiên bản cũ, không phải bước DDL bắt buộc cho database mới:

- `database/migrations/007_lgd_input_range_1_05.sql`: cập nhật CHECK constraint LGD của staging trên database cũ. DDL mới trong `database/staging/002_input_contract.sql` đã khai báo range [0, 1.05].
- `database/migrations/008_off_balance_currency.sql` và `database/migrations/009_off_balance_product_code.sql`: migration cấu trúc off-balance cũ. DDL hiện tại trong `database/staging/003_off_balance_input.sql` đã có `CURRENCY_CODE` và `PRODUCT_CODE`.
- `database/migrations/013_vasicek_ead_integration.sql`: chỉ áp dụng cho database đã có Vasicek table theo contract cũ, chưa có EAD integration.
- `database/migrations/014_lgd_calibration_ceiling_1_05.sql`: áp dụng cho database hiện hữu có `irb_param.LGDCalibration` nhưng constraint LGD chưa cho phép giá trị tối đa 1.05.
- `database/migrations/015_parameter_contract_lgd_range.sql`: loại bỏ cột PD floor trùng lặp khỏi `PDCalibration` (chỉ khi không còn dữ liệu) và đồng bộ range `RegulatoryLGDInput` lên [0, 1.05].

Toàn bộ script migration được quản lý tập trung trong `database/migrations/`; thư mục `staging/` và `parameters/` chỉ chứa DDL khởi tạo hoặc object runtime, không đặt migration tại đây. Không chạy migration chỉ dựa trên số thứ tự. Kiểm tra object, column và constraint hiện hữu trước; sao lưu database và đánh giá dữ liệu bị ảnh hưởng trước khi thực thi. Migration 014 chỉ thay CHECK constraint, không tự sửa/cap dữ liệu hiện có.

### 3.3 Kiểm tra sau cài đặt

    SELECT s.name AS SCHEMA_NAME
    FROM sys.schemas AS s
    WHERE s.name IN ('irb_ref', 'irb_stage', 'irb_param', 'irb_calc', 'irb_control', 'basel_irb')
    ORDER BY s.name;

    SELECT
        OBJECT_SCHEMA_NAME(o.object_id) AS SCHEMA_NAME,
        o.name AS OBJECT_NAME,
        o.type_desc
    FROM sys.objects AS o
    WHERE o.schema_id IN
        (SCHEMA_ID('irb_ref'), SCHEMA_ID('irb_stage'),
         SCHEMA_ID('irb_param'), SCHEMA_ID('irb_calc'),
         SCHEMA_ID('irb_control'), SCHEMA_ID('basel_irb'))
      AND o.type IN ('U', 'P', 'FN', 'IF', 'V')
    ORDER BY SCHEMA_NAME, o.type_desc, OBJECT_NAME;

    SELECT name, definition
    FROM sys.check_constraints
    WHERE parent_object_id = OBJECT_ID(N'irb_param.LGDCalibration')
      AND name IN
          ('CK_LGDCalibration_BE', 'CK_LGDCalibration_DT', 'CK_LGDCalibration_Regulatory');

Đối chiếu số lượng object với script triển khai và kiểm tra ba LGD constraints đều có giới hạn 1.05. Kiểm tra nguồn Portfolio EL và Default bằng tài khoản vận hành trước khi tạo run đầu tiên.

## 4. Chuẩn bị parameter trước calculation

### 4.1 PD floor

Nạp `irb_param.PDFloor` cho đúng parameter version, exposure class, pool và khoảng hiệu lực. Với luồng hiện tại, `EXPOSURE_SUBCLASS` được đối chiếu với `PDInput.POOL_NAME`.

Với bộ dữ liệu khởi tạo, sau khi tạo bảng bằng `database/parameters/005_pd_floor.sql`, có thể chạy `database/parameters/006_seed_pd_floor.sql`. Trước khi chạy phải cấu hình `@EFFECTIVE_FROM` thành ngày hiệu lực đã được phê duyệt. Script chỉ seed ở trạng thái `PENDING_VALIDATION`; cần hoàn tất governance và chuyển các dòng đủ điều kiện sang `APPROVED` trước khi đăng ký manifest.

Không có PD floor mặc định được tự động seed. Mọi dòng phải có nguồn tham chiếu và trạng thái phê duyệt theo quy trình governance nội bộ. Performing exposure không có đúng một floor hợp lệ sẽ làm calculation dừng.

Sau khi các parameter cần thiết đã được phê duyệt, tạo manifest thống nhất cho run bằng procedure dùng chung:

    EXEC irb_control.usp_RegisterRunParameterManifests
        @RUN_ID = 1;

Procedure tự lấy `PROCESS_DATE` và `PARAMETER_VERSION` từ `irb_control.EngineRun`, sau đó:

- Đăng ký `PD_FLOOR` từ các dòng đã `APPROVED` và có hiệu lực tại `PROCESS_DATE`.
- Đăng ký `CCF_MAPPING` khi run có off-balance records; nếu population bằng 0 thì không tạo CCF manifest.
- Kiểm tra `OFF_BALANCE_INPUT` manifest và đối soát số dòng, số account với snapshot.
- Kiểm tra off-balance records khớp CCF mapping đã phê duyệt.
- Ghi `EFFECTIVE_DATE = EngineRun.PROCESS_DATE`; đây là ngày tham chiếu của run, không phải `EFFECTIVE_FROM` của từng parameter.
- Nếu manifest đã tồn tại và khớp chính xác, procedure không ghi thêm. Nếu khác version, approval status, effective date hoặc parameter count, procedure dừng và không ghi đè.

`PARAMETER_COUNT` là số dòng parameter được phê duyệt và có hiệu lực của version tại ngày chạy; không phải số exposure hoặc số pool thực tế sử dụng. Calculation vẫn kiểm tra từng exposure có đúng một PD floor và từng off-balance record khớp CCF mapping.

Manifest chỉ được tạo sau khi parameter đã được phê duyệt. Không sửa parameter rows hoặc manifest của run đã được sử dụng; nếu cần thay đổi parameter snapshot, tạo run mới để giữ khả năng tái lập.

### 4.2 CCF mapping

`database/parameters/004_ccf_mapping.sql` seed các mapping `INITIAL` ở trạng thái `PENDING_VALIDATION`. Đây không phải mapping đã được phê duyệt để sử dụng. Chỉ chuyển sang `APPROVED` sau khi kiểm tra product mapping và phê duyệt theo governance. Riêng `B400` và `BAZZ` không cần CCF mapping trong luồng Off-balance EAD vì được loại khỏi tập dữ liệu loader; không diễn giải việc loại trừ này thành CCF = 0.

Không cần INSERT CCF manifest thủ công. `usp_RegisterRunParameterManifests` chỉ đăng ký `CCF_MAPPING` khi `OFF_BALANCE_INPUT` có dữ liệu. Nếu không có off-balance records, vẫn phải tạo `OFF_BALANCE_INPUT` manifest với `ROW_COUNT = 0`; CCF manifest không bắt buộc.


## 5. Chạy calculation định kỳ

### 5.1 Tạo một EngineRun mới

Mỗi kỳ báo cáo tạo một `RUN_ID` mới. Ví dụ:

    DECLARE @RUN_ID bigint;

    INSERT INTO irb_control.EngineRun
    (
        PROCESS_DATE,
        METHODOLOGY_VERSION,
        PARAMETER_VERSION
    )
    OUTPUT inserted.RUN_ID
    VALUES
    (
        '2026-10-31',
        'VASICEK_V1',
        'INITIAL'
    );

Ghi nhận `RUN_ID` được trả về và sử dụng thống nhất trong tất cả bước tiếp theo. Thay `PROCESS_DATE`, `METHODOLOGY_VERSION` và `PARAMETER_VERSION` theo kỳ chạy và phiên bản đã được phê duyệt. `PARAMETER_VERSION` trong ví dụ chỉ là giá trị minh họa, không hàm ý bộ parameter INITIAL đã được phê duyệt.

### 5.2 Nạp Exposure

Nạp dữ liệu vào `irb_stage.Exposure` theo `RUN_ID`. ETL nguồn cần map tối thiểu:

- `PROCESS_DATE`, `EXPOSURE_ID`, `ACCOUNT_ID`, `CUSTOMER_ID`.
- `EXPOSURE_CLASS`, `IRB_APPROACH`, `POOL_ID`, `POOL_NAME`, `RATING_GRADE`.
- `OUTSTANDING_BALANCE`, `CURRENCY_CODE`, `SOURCE_SYSTEM`, `SOURCE_RECORD_ID`.

Các giá trị `EXPOSURE_CLASS` hiện được hỗ trợ trong contract gồm `CORPORATE`, `HOME_MORTGAGE`, `QRRE`, `OTHER_RETAIL`, `UNCLASSIFIED`. Calculation hiện yêu cầu phân loại hợp lệ theo pool; không để exposure ở trạng thái chưa phân loại khi đưa vào calculation.

Đảm bảo một account chỉ có một exposure trong một run theo adapter hiện tại. `DEFAULT_FLAG` được cập nhật từ loader Customer Default ở bước tiếp theo; không tự suy ra default từ PD.

### 5.3 Nạp Customer Default và PD/LGD

Thực hiện nạp theo đúng thứ tự dưới đây:

    EXEC irb_stage.usp_LoadCustomerDefault @RUN_ID = 1;
    EXEC irb_stage.usp_LoadExposure @RUN_ID = 1;
    EXEC irb_stage.usp_LoadPDInput @RUN_ID = 1;
    EXEC irb_stage.usp_LoadLGDInput @RUN_ID = 1;
    EXEC irb_stage.usp_ValidatePortfolioELInputs @RUN_ID = 1;

- Loader Customer Default đọc `[DEFAULT].[dbo].[ODR_CUSTOMER_LEVEL_ECL]`, ghi `irb_stage.CustomerDefault` và tạo `CUSTOMER_DEFAULT` manifest. Loader không còn yêu cầu Exposure tồn tại; manifest được tạo trước với số Exposure bằng 0.
- `usp_LoadExposure` lấy population từ PD-derived `irb_stage.vw_ExposureSource`; không INNER JOIN thêm với PD để làm giảm population. Mỗi Exposure phải khớp đúng một CustomerDefault record theo RUN_ID, PROCESS_DATE và CUSTOMER_ID; `DEFAULT_FLAG` lấy từ `CURRENT_GB`. Sau khi load, Exposure loader cập nhật `CUSTOMER_DEFAULT.DISTINCT_EXPOSURE_COUNT` bằng số Exposure đã nạp.
- `usp_LoadPDInput` đọc `basel.vw_PortfolioEL_IRB_PD`, ghi riêng vào `irb_stage.PDInput` và tạo `PD_INPUT` manifest; Exposure phải tồn tại trước khi chạy loader này.
- `usp_LoadLGDInput` đọc `basel.vw_PortfolioEL_IRB_LGD`, nhưng chỉ nạp các dòng có `ACCOUNT_ID` khớp `PDInput.ACCOUNT_ID` trong cùng `RUN_ID`. LGD account ngoài PD population được loại khỏi staging; không tạo extra account trong `LGDInput`. `LGD_INPUT` manifest ghi nhận số dòng thực tế sau lọc.
- `usp_ValidatePortfolioELInputs` đối soát population theo `EXPOSURE_ID`: Exposure và LGD phải khớp một-một với PD. Account PD không có LGD vẫn bị phát hiện là missing; account LGD ngoài PD không xuất hiện trong staging do đã lọc ở bước load.

Không sử dụng procedure cũ `usp_LoadPortfolioELInputs`; loader PD và LGD hiện được tách độc lập.

### 5.4 Nạp Off-balance input và manifest

Nạp off-balance từ cùng nguồn `irb_stage.vw_ExposureSource` bằng procedure:

    EXEC irb_stage.usp_LoadOffBalanceInput @RUN_ID = 1;

Procedure chỉ lấy `MODUL = 'lc_bl'`, sử dụng `OS_AMOUNT` làm `NOMINAL_AMOUNT`, lấy `PRODUCT_CODE` để resolve duy nhất một `PRODUCT_TYPE + CCF` đã `APPROVED` trong `irb_param.CCFMapping` theo parameter version của run, và quy đổi `CREDIT_EQUIVALENT_AMOUNT = ROUND(NOMINAL_AMOUNT * CCF, 4)`. Currency hiện theo contract của Exposure loader là `VND`. Mỗi LC_BL account phải khớp đúng một Exposure cùng run và CUSTOMER_ID phải nhất quán. Nếu một account có nhiều LC_BL record, loader dừng vì source view hiện chưa cung cấp contract-level identifier riêng để tạo `SOURCE_RECORD_ID` duy nhất.

Procedure tự nạp `irb_stage.OffBalanceInput` và tạo/cập nhật `OFF_BALANCE_INPUT` manifest trong cùng transaction. Nếu snapshot không có `lc_bl`, procedure vẫn tạo manifest với row count và distinct account count bằng 0. CCF mapping phải được phê duyệt trước khi nạp population có dữ liệu; procedure không tự suy đoán hoặc gán CCF.

Nếu có off-balance records, ETL nạp `irb_stage.OffBalanceInput` với các trường `RUN_ID`, `PROCESS_DATE`, `SOURCE_RECORD_ID`, `ACCOUNT_ID`, `CUSTOMER_ID`, `PRODUCT_TYPE`, `PRODUCT_CODE`, `NOMINAL_AMOUNT`, `CCF`, `CREDIT_EQUIVALENT_AMOUNT`, `CURRENCY_CODE`, `PARAMETER_VERSION`, `SOURCE_SYSTEM`.

`CREDIT_EQUIVALENT_AMOUNT` phải bằng `ROUND(NOMINAL_AMOUNT * CCF, 4)`. CCF và product mapping phải khớp CCFMapping approved. Không tự gán currency hoặc CCF khi source thiếu dữ liệu.

Sau khi nạp, ghi manifest. Ví dụ dưới đây ghi nhận population hiện có của run:

    DECLARE @RUN_ID bigint = 1;

    IF EXISTS
    (
        SELECT 1
        FROM irb_control.RunInputManifest
        WHERE RUN_ID = @RUN_ID
          AND INPUT_NAME = 'OFF_BALANCE_INPUT'
    )
        THROW 52790, 'OFF_BALANCE_INPUT manifest already exists; reconcile before replacing it.', 1;

    INSERT INTO irb_control.RunInputManifest
    (
        RUN_ID, INPUT_NAME, SOURCE_OBJECT, SOURCE_SYSTEM, ROW_COUNT,
        DISTINCT_EXPOSURE_COUNT
    )
    SELECT
        @RUN_ID,
        'OFF_BALANCE_INPUT',
        N'ETL source for off-balance contracts',
        'SOURCE_ETL',
        COUNT_BIG(*),
        COUNT_BIG(DISTINCT LTRIM(RTRIM(ACCOUNT_ID)))
    FROM irb_stage.OffBalanceInput
    WHERE RUN_ID = @RUN_ID;

Khi không có off-balance records, câu lệnh vẫn tạo manifest có `ROW_COUNT = 0` và distinct account count bằng 0. Nếu ETL được chạy lại sau khi manifest đã tồn tại, cần đối soát và cập nhật manifest trong cùng quy trình kiểm soát dữ liệu; không để manifest khác số dòng thực tế.

### 5.5 Kiểm tra parameter manifest và tính EAD

Trước khi chạy EAD, xác nhận:

- PD floor đã được nạp, phê duyệt và có hiệu lực tại PROCESS_DATE.
- Off-balance manifest đã tồn tại và đối soát đúng, kể cả khi population bằng 0.
- Nếu có off-balance rows: CCF mapping đã được phê duyệt và từng record khớp mapping.
- Exposure có outstanding balance, account key, currency hợp lệ và PROCESS_DATE khớp EngineRun.

Đăng ký parameter manifests sau khi input manifest đã sẵn sàng:

    EXEC irb_control.usp_RegisterRunParameterManifests @RUN_ID = 1;

Procedure tạo `PD_FLOOR` manifest và chỉ tạo `CCF_MAPPING` manifest khi run có off-balance records. Nếu manifest đã tồn tại nhưng không khớp version, trạng thái phê duyệt, ngày hiệu lực hoặc số lượng parameter, procedure dừng thay vì ghi đè.

Chạy EAD:

    EXEC irb_calc.usp_CalculateEAD @RUN_ID = 1;

Đối soát `irb_calc.EADResult` theo `RUN_ID`: số dòng phải bằng số Exposure; `TOTAL_EAD = ON_BALANCE_EAD + OFF_BALANCE_CREDIT_EQUIVALENT`; currency và parameter/methodology version phải khớp run.

### 5.6 Tính Vasicek và UL

Chỉ chạy sau khi EAD thành công:

    EXEC basel_irb.usp_CalculateVasicekRiskAnalytics @RUN_ID = 1;

Procedure kiểm tra PD/LGD/Exposure/EAD counts, input manifests, PD floor manifest, default mapping, exposure classification và tính nhất quán EAD trước khi ghi `irb_calc.VasicekRiskAnalytics`.

Kết quả có grain `RUN_ID + EXPOSURE_ID`; summary được nhóm theo `CURRENCY_CODE`. Không cộng trực tiếp amount giữa các currency khác nhau. Với defaulted exposure, `PD_IRB = 1`; VaR/UL performing Vasicek được để NULL theo nhánh default hiện tại.

### 5.7 Đối soát sau calculation

    DECLARE @RUN_ID bigint = 1;

    SELECT
        e.RUN_ID,
        COUNT_BIG(*) AS EXPOSURE_COUNT,
        COUNT_BIG(DISTINCT e.ACCOUNT_ID) AS ACCOUNT_COUNT,
        SUM(CASE WHEN e.DEFAULT_FLAG = 1 THEN 1 ELSE 0 END) AS DEFAULT_COUNT
    FROM irb_stage.Exposure AS e
    WHERE e.RUN_ID = @RUN_ID
    GROUP BY e.RUN_ID;

    SELECT
        RUN_ID,
        COUNT_BIG(*) AS EAD_RESULT_COUNT,
        SUM(ON_BALANCE_EAD) AS ON_BALANCE_EAD,
        SUM(OFF_BALANCE_CREDIT_EQUIVALENT) AS OFF_BALANCE_CREDIT_EQUIVALENT,
        SUM(TOTAL_EAD) AS TOTAL_EAD
    FROM irb_calc.EADResult
    WHERE RUN_ID = @RUN_ID
    GROUP BY RUN_ID;

    SELECT
        RUN_ID,
        CURRENCY_CODE,
        COUNT_BIG(*) AS EXPOSURE_COUNT,
        SUM(EAD_TOTAL) AS TOTAL_EAD,
        SUM(EL_AMOUNT_BE) AS TOTAL_EL_BE,
        SUM(EL_AMOUNT_DT) AS TOTAL_EL_DT,
        SUM(VAR_AMOUNT_99_9_BE) AS TOTAL_VAR_BE,
        SUM(VAR_AMOUNT_99_9_DT) AS TOTAL_VAR_DT,
        SUM(UL_AMOUNT_99_9_BE) AS TOTAL_UL_BE,
        SUM(UL_AMOUNT_99_9_DT) AS TOTAL_UL_DT
    FROM irb_calc.VasicekRiskAnalytics
    WHERE RUN_ID = @RUN_ID
    GROUP BY RUN_ID, CURRENCY_CODE
    ORDER BY CURRENCY_CODE;

Lưu kết quả đối soát, source extract identifiers, parameter/methodology versions, log triển khai và người phê duyệt theo quy trình vận hành.

## 6. Lịch chạy định kỳ và kiểm soát rerun

Một kỳ chạy định kỳ nên được điều phối theo chuỗi:

1. Chốt source snapshot và xác nhận PROCESS_DATE.
2. Tạo EngineRun mới, ghi methodology/parameter version.
3. Nạp Customer Default snapshot và tạo `CUSTOMER_DEFAULT` manifest.
4. Nạp Exposure từ PD-derived source view; gán default flag từ CustomerDefault và cập nhật số Exposure trong manifest.
5. Nạp PDInput.
6. Nạp LGDInput sau khi lọc theo population PD.
7. Chạy `usp_ValidatePortfolioELInputs`; chỉ tiếp tục khi không thiếu và không lệch population.
8. Nạp Off-balance và ghi manifest. Loader bỏ qua `PRODUCT_CODE` `B400` và `BAZZ`; các mã này không được đưa vào `OffBalanceInput` hoặc mẫu số manifest.
9. Kiểm tra PD Floor/CCF approval và chạy `irb_control.usp_RegisterRunParameterManifests @RUN_ID`.
10. Chạy EAD.
11. Chạy Vasicek.
12. Đối soát, lưu kết quả và đóng kỳ theo quy trình nội bộ.

Không dùng lại RUN_ID cho một source snapshot khác. Nếu dữ liệu nguồn hoặc parameter thay đổi cần tính lại, tạo run mới để giữ lịch sử và khả năng truy vết. Chỉ rerun cùng RUN_ID khi đã xác nhận dữ liệu nguồn và parameter snapshot không thay đổi; các loader/calculation có thể xóa và nạp lại dữ liệu của chính RUN_ID đó.

`EngineRun.RUN_STATUS` có các giá trị contract như `CREATED`, `VALIDATING`, `VALIDATED`, `CALCULATING`, `SUCCEEDED`, `FAILED`. Các procedure loader/calculation hiện tại không tự điều phối toàn bộ state transition; orchestration cần quản lý status, retry, log và thông báo lỗi. Không đánh dấu `SUCCEEDED` trước khi cả EAD, Vasicek và đối soát cuối kỳ hoàn tất.

## 7. Kiểm thử và kiểm soát trước khi vận hành

Các SQL tests là kiểm tra contract/object; chúng không thay thế kiểm thử tích hợp với dữ liệu thực và benchmark độc lập.

Có thể chạy các test phù hợp sau khi cài đặt:

- `tests/sql/001_input_contract_tests.sql`
- `tests/sql/ead/01_test_ead_contract.sql`
- `tests/sql/lgd/01_test_regulatory_lgd_collateral_contract.sql`
- `tests/sql/lgd/03_test_lgd_calibration_ceiling.sql`
- `tests/sql/vasicek/01_test_vasicek_functions.sql`
- `tests/sql/vasicek/02_test_vasicek_ead_integration.sql`
- `tests/sql/vasicek/04_test_calculation_foundation.sql`
- `tests/sql/vasicek/05_test_customer_default_contract.sql`
- `tests/sql/vasicek/06_test_run_based_vasicek_contract.sql`

Lưu ý trước khi chạy:

- `tests/sql/vasicek/02_validate_vasicek_inputs.sql` đang khai báo PROCESS_DATE mẫu trong nội dung file; cần điều chỉnh đúng kỳ kiểm tra.
- `tests/sql/vasicek/03_validate_ccf_mapping.sql` hiện tham chiếu tên cột `ERA_CONTRACT_TYPE`, trong khi contract hiện tại sử dụng `PRODUCT_CODE`. Không dùng script này làm bằng chứng kiểm thử CCF cho đến khi test được đồng bộ với schema hiện tại.
- SQL static checks/CI không chứng minh các procedure đã chạy thành công trên SQL Server với dữ liệu nguồn thực tế.
- Cần có integration test trên môi trường kiểm thử, đối soát độc lập và sign-off nghiệp vụ trước khi vận hành production.

## 8. Xử lý lỗi thường gặp

| Tình huống | Nguyên nhân cần kiểm tra |
|---|---|
| Loader báo thiếu source view | Chưa triển khai hoặc chưa cấp quyền với `basel.vw_PortfolioEL_IRB_PD/LGD` |
| Customer Default không có dữ liệu ngày chạy | PROCESS_DATE không khớp nguồn hoặc source chưa hoàn tất |
| Trùng ACCOUNT_ID | Source view có overlap/duplicate hoặc Exposure grain chưa đúng contract |
| `usp_ValidatePortfolioELInputs` báo LGD không reconcile | Kiểm tra `PD_COUNT`, `LGD_COUNT`, `MISSING_LGD_COUNT`; loader LGD phải chạy sau PDInput và lọc theo đúng `RUN_ID + ACCOUNT_ID`. Không bỏ qua trường hợp PD thiếu LGD. |
| Không tìm thấy PD floor | Thiếu floor, sai version/pool/exposure class/effective date hoặc chưa APPROVED |
| EAD yêu cầu OFF_BALANCE_INPUT manifest | Chưa ghi manifest, kể cả trường hợp population bằng 0 |
| EAD báo CCF không khớp | Product type/code, CCF, parameter version hoặc approval manifest không đồng nhất |
| Vasicek báo manifest không reconcile | Staging rows đã thay đổi nhưng manifest chưa được cập nhật đúng |
| LGD vượt range | Kiểm tra source mapping và giá trị thực tế; contract hiện tại cho phép tối đa 1.05, không tự động cap dữ liệu |

Khi có lỗi, giữ nguyên log và RUN_ID để truy vết. Không bỏ qua validation, không tự thay input thiếu bằng giá trị mặc định và không sửa trực tiếp kết quả calculation để làm khớp đối soát.

## 9. Tài liệu liên quan

- [Danh mục schema, view và dữ liệu đầu vào](../data-dictionary/schema-view-inputs.md)
- [Luồng dữ liệu và tính toán Vasicek theo RUN_ID](../methodology/run-based-vasicek-pipeline.md)
- [Luồng Exposure đến UL](../methodology/exposure-to-ul-pipeline.md)
- [Nền tảng tính toán EAD](../methodology/ead-calculation-foundation.md)
- [Quản trị parameter](../methodology/parameter-framework.md)
- [Chiến lược kiểm thử](../../tests/README.md)
