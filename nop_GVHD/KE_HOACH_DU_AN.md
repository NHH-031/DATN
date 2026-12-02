# KẾ HOẠCH CHI TIẾT DỰ ÁN & TÀI NGUYÊN SỬ DỤNG
**Đề tài:** Xây dựng ứng dụng đặt đồ ăn trực tuyến trên nền tảng Android tích hợp gợi ý món ăn thông minh theo ngữ cảnh  
**Nền tảng mục tiêu:** Android (tối ưu & kiểm thử trên **Android 16 / API 36** và **Android 17 / API 37**)  
**Thời gian dự kiến:** 12 tuần  

---

## 1. Tổng quan kiến trúc & Phạm vi dự án

Hệ thống gồm 3 thành phần chính phối hợp với nhau:
1. **Ứng dụng di động (Mobile Client - Flutter):** Phục vụ người dùng cuối tìm kiếm, xem gợi ý cá nhân hóa, đặt món, theo dõi trạng thái đơn hàng và quản lý sở thích/dị ứng.
2. **Backend API & Quản lý nghiệp vụ (Python FastAPI):** Xử lý xác thực, quản lý nhà hàng/thực đơn, giỏ hàng, đơn hàng, ghi nhận log tương tác và điều phối thông báo.
3. **Hệ thống Gợi ý Thông minh (Hybrid Context-Aware Recommendation Engine):** Tích hợp cùng Backend (hoặc tách module riêng), thực hiện lọc ràng buộc (dị ứng, giờ mở cửa), tính điểm lai (Collaborative Filtering + Content-Based + Context) và sinh lý do gợi ý (Explainable AI).

---

## 2. Tài nguyên cần sử dụng

### 2.1. Tài nguyên phần cứng & Thiết bị kiểm thử

| Hạng mục | Yêu cầu tối thiểu | Khuyến nghị | Mục đích sử dụng |
| :--- | :--- | :--- | :--- |
| **Máy tính lập trình** | CPU Intel Core i5 / Ryzen 5, RAM 16 GB, SSD trống 40 GB | CPU 8 nhân+, RAM 24–32 GB, SSD trống 60 GB+ | Chạy đồng thời Android Studio, Emulator API 36/37, VS Code, Docker (PostgreSQL + Redis) |
| **Emulator Android 16 & 17** | Android Studio Emulator cài System Image **API 36** & **API 37** | Bật **Hardware Acceleration** (HAXM/WHPX/KVM), chọn image hỗ trợ **16 KB page size** | Kiểm thử tương thích Edge-to-Edge, Predictive Back, 16 KB page alignment |
| **Thiết bị Android thật (nếu có)** | 01 điện thoại Android (ưu tiên Android 15/16/17) | Hỗ trợ màn hình 90Hz/120Hz | Đo độ mượt thực tế (`--profile` / `--release`), test GPS & thông báo đẩy FCM |

### 2.2. Tài nguyên phần mềm & Công cụ phát triển (Dev Tools)

| Công cụ / SDK | Phiên bản khuyến nghị | Vai trò |
| :--- | :--- | :--- |
| **Flutter SDK & Dart** | Bản **Stable mới nhất** (hỗ trợ mặc định Impeller & căn chỉnh 16 KB ELF) | Phát triển giao diện & logic ứng dụng di động |
| **Android Studio & SDK** | Bản mới nhất kèm **Android SDK Platform 36 & 37** | Quản lý Emulator, build APK/AAB, dùng **Analyze APK** kiểm tra thư viện `.so` |
| **Android Build Tools** | **AGP $\ge$ 8.5.1** (khuyên dùng mới nhất), **Android NDK $\ge$ r27** | Đảm bảo đóng gói thư viện native tương thích chuẩn trang nhớ 16 KB |
| **Python** | Python 3.11 hoặc 3.12 | Chạy Backend FastAPI và module Machine Learning/RecSys |
| **Docker & Docker Compose** | Bản Desktop mới nhất | Dựng nhanh môi trường PostgreSQL + Redis đồng nhất |
| **Git & GitHub** | Git CLI + GitHub repository | Quản lý phiên bản mã nguồn, lưu lịch sử phát triển cho báo cáo |
| **Postman / Swagger UI** | Swagger tích hợp sẵn trong FastAPI (`/docs`) | Kiểm thử API Contract giữa Mobile và Backend |
| **Figma** | Tài khoản Free (Education) | Thiết kế Wireframe & UI/UX trước khi code Flutter |

### 2.3. Tài nguyên thư viện & Công nghệ (Tech Stack)

#### A. Phía Mobile (Flutter)
* **Quản lý trạng thái (State Management):** `flutter_riverpod` (tối ưu rebuild từng widget nhỏ khi tăng/giảm số lượng món).
* **Điều hướng (Routing):** `go_router` (kết hợp `PopScope` xử lý chuẩn Predictive Back trên Android 16/17).
* **Kết nối mạng & Serialize dữ liệu:** `dio`, `freezed`, `json_annotation`.
* **Tối ưu ảnh & UI mượt:** `cached_network_image` (dùng kèm `memCacheWidth`/`memCacheHeight` giảm tải RAM), `shimmer`.
* **Tính năng thiết bị:** `geolocator` (lấy tọa độ tính khoảng cách quán), `firebase_core` & `firebase_messaging` (nhận thông báo trạng thái đơn hàng), `shared_preferences` (lưu token & cache nhẹ).
* *Lưu ý tài nguyên thư viện Android 16/17:* Mọi thư viện có chứa mã C/C++ (`.so`) phải được kiểm tra hỗ trợ **16 KB memory page size** trước khi đưa vào sử dụng chính thức.

#### B. Phía Backend & AI Recommendation (Python)
* **Web Framework:** `fastapi`, `uvicorn[standard]`, `pydantic`.
* **Truy cập dữ liệu:** `sqlalchemy` (async) + `asyncpg`, `alembic` (migration DB), `redis` (cache kết quả gợi ý & giỏ hàng).
* **Bảo mật:** `python-jose` / `pyjwt`, `passlib[bcrypt]` (JWT Authentication).
* **Thuật toán gợi ý & Xử lý dữ liệu:** `numpy`, `pandas`, `scikit-learn` (Cosine Similarity, TF-IDF/One-Hot Encoding, đánh giá Precision/Recall/NDCG), `scipy` (ma trận thưa).
* **Tùy chọn nâng cao (nếu mở rộng tìm kiếm ngữ nghĩa):** `sentence-transformers` hoặc gọi API LLM (Gemini API Free Tier) để chuyển câu tìm kiếm tự nhiên thành bộ lọc có cấu trúc.

#### C. Cơ sở dữ liệu & Lưu trữ
* **PostgreSQL 16+:** Lưu dữ liệu có cấu trúc (người dùng, nhà hàng, món ăn, đơn hàng, log tương tác).
* **Redis 7+:** Cache danh sách gợi ý theo `user_id + context`, lưu phiên giỏ hàng tạm.
* **Lưu trữ ảnh món ăn:** Cloudinary (Free tier 25 GB bandwidth/tháng) hoặc MinIO chạy cục bộ qua Docker khi demo offline.

### 2.4. Tài nguyên dữ liệu (Data Resources)

Đây là phần quyết định chất lượng của hệ thống gợi ý:
1. **Bộ dữ liệu Nhà hàng & Món ăn (Menu Dataset):**
   * Quy mô đề xuất: **30–50 quán ăn** và **300–500 món ăn Việt Nam** (cơm, phở, bún, đồ uống, đồ ăn vặt, đồ chay...).
   * Mỗi món ăn cần được **chuẩn hóa siêu dữ liệu (Metadata)** để AI hoạt động chính xác:
     * `flavor_tags`: cay, mặn, ngọt, chua, thanh đạm, béo, món nước, món khô...
     * `meal_times`: sáng, trưa, xế, tối, khuya.
     * `allergens`: hải sản, đậu phộng, sữa, trứng, gluten...
     * `weather_suitability`: trời nóng, trời mưa/lạnh, mọi thời tiết.
     * `price`, `calories`, `prep_time_minutes`.
2. **Bộ dữ liệu Tương tác người dùng (User Interactions Dataset):**
   * **Giai đoạn PoC & Huấn luyện ban đầu:** Sinh dữ liệu giả lập có quy luật (Synthetic Behavioral Data: ~100–200 user với các nhóm khẩu vị khác nhau và ~3.000–5.000 lượt tương tác `view`, `click`, `add_to_cart`, `order`, `rating`) để huấn luyện & đo lường thuật toán khách quan.
   * **Giai đoạn hoàn thiện:** Thu thập log tương tác thực tế từ 10–20 người dùng thử nghiệm (bạn bè/sinh viên test app) để đối chiếu với dữ liệu mô phỏng.

### 2.5. Tài nguyên API & Dịch vụ bên ngoài (External APIs - Free Tier)

| Dịch vụ | Mục đích | Gói sử dụng | Phương án dự phòng (Fallback) |
| :--- | :--- | :--- | :--- |
| **OpenWeatherMap API** | Lấy nhiệt độ, trạng thái mưa/nắng theo vị trí để làm ngữ cảnh gợi ý | Free Tier (1.000 calls/ngày) | Cache thời tiết theo quận trong Redis 30 phút; cho phép chuyển tay ngữ cảnh khi demo |
| **OpenStreetMap / OSRM hoặc Google Geocoding** | Tính khoảng cách & thời gian giao hàng ước tính | Miễn phí (OSM) / Free credit | Công thức Haversine tính khoảng cách đường chim bay $\times$ hệ số giao thông |
| **Firebase Cloud Messaging (FCM)** | Đẩy thông báo cập nhật trạng thái đơn hàng về app Flutter | Miễn phí (Spark Plan) | Polling trạng thái đơn mỗi 5–10 giây trên màn hình theo dõi đơn |

### 2.6. Tài nguyên nhân lực & Dự trù chi phí

* **Nhân lực:**
  * *Trường hợp 1 sinh viên:* Phân chia tỷ trọng thời gian 40% Mobile Flutter – 30% Backend/DB – 30% AI Recommendation & Báo cáo.
  * *Trường hợp nhóm 2 sinh viên:* Thành viên 1 phụ trách Flutter UI/UX & Tương thích Android 16/17; Thành viên 2 phụ trách FastAPI, Database & Hệ thống gợi ý AI.
* **Chi phí dự kiến:** **0 VNĐ** nếu phát triển và demo hoàn toàn qua Localhost / Docker + Ngrok / LAN (hoặc ~100.000–250.000 VNĐ/tháng nếu thuê VPS/Render/Railway ở tháng cuối để hội đồng tự cài APK và dùng thử qua Internet).

---

## 3. Kế hoạch triển khai chi tiết (12 Tuần)

| Giai đoạn | Thời gian | Đầu việc chính | Kết quả bàn giao (Deliverables) |
| :--- | :--- | :--- | :--- |
| **1. Khởi tạo & PoC** | Tuần 1 – 2 | Thiết kế DB, API Contract; tạo dataset mẫu món ăn Việt Nam; dựng Backend RecSys cơ bản + 3–4 màn hình Flutter PoC; kiểm thử trên Emulator API 36/37 | Tài liệu PoC, mã nguồn PoC chạy được, bảng đánh giá baseline vs Hybrid |
| **2. Backend Core** | Tuần 3 – 5 | Xây dựng Auth (JWT), CRUD Quán/Món, Giỏ hàng, Quy trình đặt đơn (`PENDING` $\rightarrow$ `COMPLETED`), Background task mô phỏng trạng thái đơn + FCM | API Server hoàn chỉnh có Swagger docs & unit test các luồng đặt hàng |
| **3. Mobile App Flutter** | Tuần 6 – 8 | Thiết kế & code đầy đủ màn hình: Onboarding, Home (gợi ý theo ngữ cảnh), Tìm kiếm & Lọc, Chi tiết quán/món, Giỏ hàng, Checkout, Theo dõi đơn, Hồ sơ khẩu vị/dị ứng | Ứng dụng Flutter đầy đủ chức năng, chuẩn Edge-to-Edge & Predictive Back |
| **4. Tối ưu AI & Thực nghiệm** | Tuần 9 – 10 | Tinh chỉnh trọng số Hybrid, cơ chế Cold-start, MMR đa dạng hóa kết quả, Explainable AI; chạy thực nghiệm so sánh `Precision@K`, `Recall@K`, `NDCG@K` | Bộ tham số tối ưu, biểu đồ & số liệu thực nghiệm đưa vào khóa luận |
| **5. Kiểm thử Android 16/17 & Tối ưu** | Tuần 11 | Kiểm tra 16 KB page size bằng Analyze APK; chạy test `--profile` đo FPS trên Emulator API 36/37; fix lỗi layout trên màn hình lớn | Báo cáo kiểm thử tương thích Android 16/17, file APK/AAB release ổn định |
| **6. Viết báo cáo & Bảo vệ** | Tuần 12 | Hoàn thiện báo cáo ĐATN, vẽ sơ đồ kiến trúc/sequence, làm slide & quay video dự phòng kịch bản demo | Quyển khóa luận, Slide bảo vệ, Video demo |

---

## 4. Rủi ro kỹ thuật & Phương án xử lý

| Rủi ro | Mức độ ảnh hưởng | Phương án phòng ngừa |
| :--- | :--- | :--- |
| **Thư viện Flutter bên thứ 3 không hỗ trợ 16 KB page size trên Android 16/17** | Cao (Crash app khi mở) | Kiểm tra APK ngay từ Tuần 2; ưu tiên package thuần Dart hoặc bản mới nhất hỗ trợ NDK r27+. |
| **Dữ liệu tương tác ít dẫn đến Collaborative Filtering kém hiệu quả (Cold-start)** | Cao | Kết hợp Onboarding chọn khẩu vị ngay lần đầu + Trọng số động (User mới ưu tiên Content-Based & Context). |
| **Mất mạng hoặc API thời tiết/bản đồ bị giới hạn khi bảo vệ trước hội đồng** | Trung bình | Cache kết quả trong Redis + Tích hợp chế độ "Demo Context Switcher" cho phép chuyển nhanh ngữ cảnh (Trưa nắng / Tối mưa) khi thuyết trình. |
| **Giao diện bị thanh điều hướng Android 16/17 che mất nút "Đặt hàng"** | Trung bình | Bắt buộc dùng `SafeArea` / `MediaQuery.paddingOf(context)` ở tất cả các Bottom Bar và Bottom Sheet. |
