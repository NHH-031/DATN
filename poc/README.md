# FoodSmart PoC — Đặt đồ ăn trực tuyến tích hợp Gợi ý thông minh

Thư mục này chứa bản **Proof of Concept (PoC) chạy thực tế** gồm Backend FastAPI + Module Gợi ý AI + Ứng dụng Flutter tối ưu cho **Android 16 (API 36)** & **Android 17 (API 37)**.

---

## Cấu trúc thư mục
```text
poc/
├── backend/
│   ├── app/                  # FastAPI API & Hybrid Context-Aware Recommender
│   ├── data/seed_data.json   # Dữ liệu mẫu (20 quán, 148 món Việt Nam, 80 user, 2.400 tương tác)
│   ├── scripts/
│   │   ├── generate_dataset.py
│   │   └── evaluate.py       # Đánh giá Precision@5, Recall@5, NDCG@5 (80/20 time-split)
│   └── tests/test_recommender.py
└── mobile_flutter/           # Flutter App (Edge-to-Edge, PopScope, NDK r28, AGP 8.11.1, 16KB-ready)
```

---

## Bước 1: Chạy Backend API & Đánh giá thuật toán

Mở PowerShell tại `d:\DATN\poc\backend`:

```powershell
# 1. Chạy script đánh giá offline (lấy số liệu bảng so sánh gửi thầy)
.\.venv\Scripts\python.exe scripts\evaluate.py

# 2. Chạy kiểm thử tự động 4 kịch bản PoC
.\.venv\Scripts\pytest.exe -v

# 3. Khởi động API Server (lắng nghe trên cổng 8000)
.\.venv\Scripts\uvicorn.exe app.main:app --host 0.0.0.0 --port 8000 --reload
```

Kiểm tra nhanh trên trình duyệt: `http://localhost:8000/docs`

---

## Bước 2: Chạy ứng dụng Flutter trên Emulator Android 16 / 17

Mở một cửa sổ PowerShell mới tại `d:\DATN\poc\mobile_flutter`:

```powershell
flutter pub get
flutter run --profile
```

> **Lưu ý kết nối:**
> * Trên **Android Emulator**, app mặc định kết nối `http://10.0.2.2:8000` (trỏ thẳng vào `localhost:8000` trên máy tính).
> * Nếu chạy trên **điện thoại Android thật** (cùng mạng Wi-Fi với máy tính), bấm biểu tượng cài đặt mạng ở góc phải trên màn hình Onboarding và nhập IP LAN của máy tính (VD: `http://192.168.1.15:8000`).

---

## Kịch bản Demo nhanh cho Giảng viên hướng dẫn (2 phút)

1. **Cold-Start & An toàn dị ứng:** Tại màn hình Onboarding, chọn thích *"Món nước, Thanh đạm"* và tích dị ứng *"Hải sản"* $\rightarrow$ Vào Home sẽ thấy các món nước như Phở/Cháo/Bún chay và **không có bất kỳ món hải sản nào**.
2. **Thay đổi ngữ cảnh trực tiếp:** Bấm chip chuyển từ **Trưa + Nắng nóng** sang **Tối + Mưa lạnh** $\rightarrow$ Danh sách gợi ý tự động đảo thứ tự ưu tiên món nóng/nước/lẩu phù hợp buổi tối mưa.
3. **Explainable AI:** Bấm vào mục `Điểm AI` trên từng thẻ món ăn để xem chi tiết điểm `CF | CB | Context | Pop` và lý do hệ thống chọn món đó.
4. **Feedback Loop:** Thêm 2 món vào giỏ và bấm **Đặt đơn ngay** $\rightarrow$ Quay lại Home, nhãn chuyển từ `Chế độ Cold-Start` sang `Chế độ Warm (CF + CB + Context)` và điểm CF được kích hoạt ngay lập tức.
