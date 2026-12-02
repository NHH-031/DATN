# Đồ án Tốt nghiệp (ĐATN) — Ứng dụng Đặt Đồ Ăn Trực Tuyến Tích Hợp Gợi Ý Món Ăn Thông Minh

**Nền tảng Mobile:** Flutter (cấu hình cho Android 16 / API 36 & Android 17 / API 37: Edge-to-Edge, `PopScope` Predictive Back, NDK r28, 16 KB page size)  
**Backend & AI Engine:** Python FastAPI + Hybrid Context-Aware Recommendation (Lọc dị ứng, Lọc bán kính Haversine, Item-based CF + Content-Based + Ngữ cảnh bữa ăn/thời tiết + Explainable AI)

## Cấu trúc Repository
- `KE_HOACH_DU_AN.md` — Kế hoạch 12 tuần & tài nguyên dự án.
- `POC_DU_AN.md` — Tài liệu thiết kế PoC & kết quả thực nghiệm Offline (`Precision@5`, `Recall@5`, `NDCG@5`).
- `poc/backend/` — Mã nguồn FastAPI, thuật toán gợi ý 3 tầng, dữ liệu mẫu (`seed_data.json`), script đánh giá `evaluate.py`, `pytest`, `Dockerfile` và bản Web Demo (`web_dist/`).
- `poc/mobile_flutter/` — Mã nguồn ứng dụng Flutter (Onboarding 2 nhóm + Bản đồ chọn vị trí kiểu ShopeeFood + Home gợi ý & Giỏ hàng).
- `nop_GVHD/` — Tài liệu tổng hợp nộp Giảng viên hướng dẫn.
- `render.yaml` — Cấu hình deploy miễn phí lên Render.com.

## Chạy nhanh cục bộ
1. **Backend + Web Demo:**
   ```bash
   cd poc/backend
   python -m venv .venv
   # Windows: .venv\Scripts\pip install -r requirements.txt
   uvicorn app.main:app --host 0.0.0.0 --port 8000
   ```
   Mở `http://localhost:8000` để dùng thử Web Demo hoặc `http://localhost:8000/docs` để xem Swagger API.
2. **Đánh giá thuật toán & Kiểm thử:**
   ```bash
   cd poc/backend
   python scripts/evaluate.py
   pytest -v
   ```
3. **Ứng dụng Flutter (Android):**
   ```bash
   cd poc/mobile_flutter
   flutter pub get
   flutter run --profile
   ```
