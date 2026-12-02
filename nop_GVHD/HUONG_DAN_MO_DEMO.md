# HƯỚNG DẪN MỞ DEMO & NỘP BÀI PoC CHO GIẢNG VIÊN HƯỚNG DẪN

Thư mục `nop_GVHD/` đã đóng gói sẵn các thành phẩm để gửi cho thầy/cô mà **không cần quay video hay chụp ảnh**:

## 1. Thành phần trong gói nộp
1. `POC_DU_AN.md` — Tài liệu PoC chi tiết (đã cập nhật đầy đủ kiến trúc, thuật toán và bảng số liệu thực nghiệm thật). *(Nên điền tên + MSSV rồi lưu thêm bản PDF/Word nếu thầy yêu cầu).*
2. `KE_HOACH_DU_AN.md` — Kế hoạch chi tiết 12 tuần & tài nguyên dự án.
3. `FoodSmart-PoC-Android.apk` — File cài đặt trực tiếp trên điện thoại Android (đã cấu hình chuẩn Android 16/17, NDK r28, AGP 8.11.1, hỗ trợ 16 KB page size).

## 2. Cách cho thầy dùng thử Demo trực tiếp (Không cần cài Flutter/Android Studio)

### Cách A (Khuyên dùng — Thầy chỉ cần bấm 1 đường link trên trình duyệt):
Server Backend (`poc/backend`) đã được nhúng sẵn bản **Flutter Web Demo** tại đường dẫn gốc `/` (kèm `Dockerfile` và `render.yaml` ở gốc dự án):
1. Đưa thư mục `d:\DATN` lên GitHub.
2. Đăng nhập **Render.com** (miễn phí) $\rightarrow$ chọn **New +** $\rightarrow$ **Blueprint** (hoặc **Web Service** trỏ vào `poc/backend/Dockerfile`).
3. Sau ~2 phút, bạn sẽ nhận được đường link HTTPS công khai (VD: `https://foodsmart-poc.onrender.com`).
4. Gửi **link đó** cùng file `POC_DU_AN.md` cho thầy:
   * Thầy bấm vào link trên máy tính hoặc điện thoại là trải nghiệm trực tiếp được đủ 3 bước: **Hồ sơ khẩu vị & dị ứng $\rightarrow$ Bản đồ chọn vị trí ShopeeFood $\rightarrow$ Gợi ý AI + Đổi ngữ cảnh + Đặt đơn Feedback Loop**.
   * API Swagger cũng xem trực tiếp được tại `https://<link-cua-ban>/docs`.

> **Mẹo nếu muốn thầy cài cả APK kết nối về link Render đó:** Sau khi có link Render, chỉ cần build lại APK bằng lệnh:
> ```powershell
> cd d:\DATN\poc\mobile_flutter
> flutter build apk --release --dart-define=API_BASE_URL=https://<link-cua-ban>
> ```
> Hoặc trong màn hình đầu tiên của `FoodSmart-PoC-Android.apk`, bấm biểu tượng cài đặt mạng ở góc phải trên và dán link đó vào.

### Cách B (Chạy demo trực tiếp trên máy khi gặp thầy 1-1):
Chỉ cần nháy đúp vào file `d:\DATN\poc\START_DEMO.bat` — trình duyệt sẽ tự mở `http://localhost:8000` để thầy bấm trải nghiệm ngay.
