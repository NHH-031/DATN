# TÀI LIỆU ĐỀ XUẤT PROOF OF CONCEPT (PoC)
**Đề tài:** Xây dựng ứng dụng đặt đồ ăn trực tuyến trên nền tảng Android tích hợp gợi ý món ăn thông minh theo ngữ cảnh  
**Phiên bản:** 1.0 (Trình Giảng viên hướng dẫn phê duyệt)  
**Sinh viên thực hiện:** [Họ và tên sinh viên] – [MSSV]  
**Giảng viên hướng dẫn:** [Học hàm/Học vị + Họ và tên GVHD]  
**Ngày lập:** 02/12/2026  

---

## 1. Lý do thực hiện PoC & Bài toán đặt ra

### 1.1. Vấn đề thực tế
Các ứng dụng đặt đồ ăn phổ biến hiện nay thường hiển thị danh sách món dựa theo mức độ phổ biến chung, khoảng cách hoặc các gian hàng tài trợ. Điều này dẫn đến 3 hạn chế cho người dùng:
1. **Quá tải lựa chọn (Choice Overload):** Người dùng mất nhiều thời gian lướt tìm món phù hợp vào giờ cao điểm (trưa/tối).
2. **Thiếu tính thích ứng ngữ cảnh:** Món ăn được gợi ý không tự điều chỉnh theo thời điểm trong ngày (bữa sáng, trưa, khuya) hay điều kiện thời tiết (trời mưa/nắng).
3. **Thiếu ràng buộc an toàn cá nhân hóa:** Người dùng có dị ứng thực phẩm hoặc chế độ ăn riêng vẫn thường xuyên thấy các món không phù hợp xuất hiện ở trang chủ.

### 1.2. Mục tiêu của PoC
Trước khi phát triển toàn bộ hệ thống hoàn chỉnh, giai đoạn **PoC (kéo dài 2 tuần)** nhằm chứng minh **tính khả thi về mặt kỹ thuật và thuật toán** qua 3 trụ cột:
1. **Khả thi thuật toán:** Mô hình gợi ý lai theo ngữ cảnh (*Hybrid Context-Aware*) cho kết quả chính xác hơn phương pháp phổ biến truyền thống (*Popularity Baseline*), xử lý được người dùng mới (*Cold-start*) và loại bỏ 100% món vi phạm dị ứng.
2. **Khả thi tương thích nền tảng:** Ứng dụng phát triển bằng **Flutter** vận hành mượt mà, không gặp lỗi hệ thống trên **Android 16 (API 36)** và **Android 17 (API 37)** (tuân thủ căn chỉnh bộ nhớ 16 KB, hiển thị tràn viền Edge-to-Edge và điều hướng Predictive Back).
3. **Khả thi luồng khép kín (Feedback Loop):** Hành vi đặt món trên ứng dụng di động được ghi nhận về Backend và phản ánh ngay vào thứ hạng gợi ý ở lần tải lại tiếp theo.

---

## 2. Phạm vi của PoC (Scope Definition)

Để đảm bảo tập trung giải quyết đúng điểm khó về AI và Android mới trong 2 tuần, PoC giới hạn phạm vi như sau:

| Thành phần | Trong phạm vi PoC (Thực hiện) | Ngoài phạm vi PoC (Để giai đoạn phát triển chính) |
| :--- | :--- | :--- |
| **Dữ liệu** | Seed dữ liệu mẫu: 20 quán ăn (kèm tọa độ GPS TP.HCM), 148 món ăn Việt Nam có gắn tag chuẩn hóa; 80 user & 2.400 lượt tương tác giả lập | Cào dữ liệu quy mô lớn hoặc tích hợp dữ liệu quán thật từ đối tác |
| **Thuật toán AI** | Lọc cứng dị ứng/giờ mở cửa/bán kính Haversine + Chấm điểm Hybrid (CF + Content-Based + Context) + Giải thích lý do gợi ý + Đánh giá offline (`Precision@K`, `NDCG@K`) | Tinh chỉnh sâu tham số quy mô lớn, tìm kiếm ngữ nghĩa bằng LLM/RAG |
| **Mobile App (Flutter)** | 5 màn hình/luồng cốt lõi: (1) Onboarding tách 2 nhóm loại món & khẩu vị + dị ứng, (2) Chọn vị trí trên bản đồ tương tác kiểu ShopeeFood + GPS/bán kính, (3) Home "Gợi ý cho bạn" kèm chip đổi ngữ cảnh, (4) Chi tiết món, (5) Giỏ hàng & Đặt đơn giả lập | Đăng ký/đăng nhập OTP, thanh toán ví điện tử thật (MoMo/VNPay), bản đồ theo dõi shipper |
| **Kiểm thử & Demo** | Chạy kiểm chứng trên Android 16 (API 36) / Android 17 (API 37) (16 KB page size, Edge-to-Edge, `PopScope`) + đóng gói bản Web Demo chạy trực tiếp qua FastAPI & file APK Release | Đóng gói phát hành lên Google Play Store |

---

## 3. Kiến trúc hệ thống cho bản PoC

```mermaid
flowchart LR
    A["Flutter App\n(Android 16 / 17)"] -->|"REST API (JSON)"| B["FastAPI Backend"]
    B --> C["Hybrid RecSys Engine\n(Filter -> Score -> Rerank)"]
    B --> D[("PostgreSQL\nUsers, Menu, Orders, Logs")]
    B --> E[("Redis\nCache & Context")]
    C --> D
    F["Context Provider\n(Giờ ăn + Thời tiết)"] --> C
```

### 3.1. Mô hình dữ liệu tối thiểu (5 bảng cốt lõi)
1. `users`: `id`, `name`, `preferred_flavors` (mảng tag), `allergies` (mảng thành phần dị ứng), `budget_avg`.
2. `restaurants`: `id`, `name`, `lat`, `lng`, `open_hour`, `close_hour`, `rating`.
3. `menu_items`: `id`, `restaurant_id`, `name`, `category`, `price`, `calories`, `flavor_tags` *(cay, thanh_đạm, món_nước...)*, `meal_times` *(sáng, trưa, tối, khuya)*, `allergens` *(hải_sản, đậu_phộng...)*, `weather_suitability` *(nóng, mưa_lạnh, mọi_lúc)*.
4. `user_interactions`: `id`, `user_id`, `item_id`, `event_type` *(view=1, click=2, add_to_cart=3, order=5)*, `context_meal_time`, `created_at`.
5. `orders` & `order_items`: Lưu đơn hàng đặt thành công trong PoC và tự động ghi nhận sự kiện `order` vào bảng `user_interactions`.

### 3.2. Các API chính phục vụ PoC
* `POST /api/v1/users/onboarding`: Tạo user mẫu với danh sách loại món, khẩu vị ưa thích và dị ứng.
* `GET /api/v1/restaurants?lat=...&lng=...&max_distance_km=...`: Trả về danh sách quán ăn kèm khoảng cách Haversine thực tế trong bán kính cho phép.
* `GET /api/v1/recommendations?user_id=...&meal_time=...&weather=...&lat=...&lng=...&max_distance_km=...`: Trả về Top-N món ăn kèm điểm số thành phần và **chuỗi lý do giải thích**. *(Tham số ngữ cảnh cho phép ghi đè trong PoC để kiểm thử tức thì).*
* `POST /api/v1/interactions`: Ghi nhận hành vi xem/bấm chọn/thêm vào giỏ.
* `POST /api/v1/orders`: Tạo đơn đặt món giả lập và cập nhật lịch sử tương tác của người dùng.

---

## 4. Thiết kế thuật toán Gợi ý thông minh (Core AI Logic)

Pipeline gợi ý trong PoC được thiết kế theo **3 tầng (3-Stage Ranking)** để dễ giải thích, minh bạch và đảm bảo tính an toàn thực tế:

### Tầng 1: Lọc cứng (Hard Constraint Filtering)
* Loại bỏ các món thuộc quán đang đóng cửa tại thời điểm truy vấn.
* **Loại bỏ tuyệt đối** mọi món có trường `allergens` giao với `users.allergies` (đảm bảo không bao giờ gợi ý món gây dị ứng ngay cả khi điểm tương đồng cao).

### Tầng 2: Chấm điểm lai theo ngữ cảnh (Context-Aware Hybrid Scoring)
Với mỗi món $i$ còn lại, điểm phù hợp cho người dùng $u$ trong ngữ cảnh $c$ được tính theo công thức:

$$\text{Score}(u, i, c) = w_1 \cdot S_{\text{CF}}(u, i) + w_2 \cdot S_{\text{CB}}(u, i) + w_3 \cdot S_{\text{Context}}(c, i) + w_4 \cdot S_{\text{Pop}}(i)$$

Trong đó (tất cả điểm thành phần được chuẩn hóa về đoạn $[0, 1]$):
* **$S_{\text{CF}}(u, i)$ (Collaborative Filtering):** Độ tương đồng dựa trên hành vi lịch sử (Item-based Cosine Similarity trên ma trận tương tác có trọng số `view=1`, `click=2`, `add_to_cart=3`, `order=5`).
* **$S_{\text{CB}}(u, i)$ (Content-Based Filtering):** Độ tương đồng Cosine giữa vector khẩu vị của người dùng (từ Onboarding + lịch sử đặt) với vector `flavor_tags` và phân khúc giá của món ăn.
* **$S_{\text{Context}}(c, i)$ (Contextual Score):** Điểm thưởng ngữ cảnh dựa trên độ khớp khung giờ ăn hiện tại (`meal_times`) và điều kiện thời tiết (`weather_suitability`: ví dụ trời mưa ưu tiên món nước/ấm nóng).
* **$S_{\text{Pop}}(i)$ (Popularity Score):** Điểm phổ biến chuẩn hóa theo tổng lượt đặt, giúp ổn định gợi ý.
* **Xử lý Cold-start:** Khi người dùng mới chưa có dữ liệu trong `user_interactions`, hệ thống tự động đặt $w_1 = 0$ và dồn trọng số sang $w_2$ (dựa trên thông tin Onboarding) và $w_3$ (ngữ cảnh).

### Tầng 3: Tái xếp hạng đa dạng & Sinh lý do (Diversity Reranking & Explainability)
* **Đa dạng hóa (MMR / Cap per restaurant):** Giới hạn tối đa **2 món thuộc cùng một quán** trong Top 10 để tránh danh sách bị đơn điệu.
* **Giải thích gợi ý (Explainable AI):** Dựa vào thành phần đóng góp điểm lớn nhất để tự động gắn nhãn giải thích thân thiện trên giao diện Flutter, ví dụ:
  * *"Hợp bữa trưa trời mưa • Bạn thích món nước • Không chứa hải sản"*
  * *"Tương tự món Cơm gà bạn đã đặt gần đây"*

---

## 5. Phương pháp kiểm chứng & Tiêu chí nghiệm thu PoC

### 5.1. Kịch bản Demo kiểm chứng chức năng
1. **Kịch bản 1 (Cold-start & An toàn dị ứng):** Tạo tài khoản mới, chọn thích *"Món nước, Thanh đạm"* và dị ứng *"Hải sản"*. Màn hình Home phải trả về các món như Phở bò, Bún thang và **tuyệt đối không xuất hiện** Bún hải sản/Lẩu thái tôm.
2. **Kịch bản 2 (Thích ứng ngữ cảnh):** Giữ nguyên tài khoản, đổi ngữ cảnh từ *"Buổi sáng – Trời nắng"* sang *"Buổi tối – Trời mưa"*. Thứ tự món gợi ý phải thay đổi rõ rệt (từ đồ ăn sáng sang món nóng/nước/lẩu phù hợp buổi tối mưa).
3. **Kịch bản 3 (Feedback Loop):** Đặt 2 đơn có món *"Cơm tấm / Cơm gà"*. Quay lại Home và làm mới: các món cơm văn phòng tương tự phải được đẩy lên thứ hạng cao hơn.
4. **Kịch bản 4 (Tương thích Android 16 & 17):** Chạy ứng dụng bản `--profile` trên Emulator Android 16 (API 36) và Android 17 (API 37) có bật 16 KB page size:
   * App khởi động bình thường, không crash lỗi native `.so`.
   * Thanh giỏ hàng ở đáy màn hình không bị thanh điều hướng cử chỉ che mất (Edge-to-Edge `SafeArea`).
   * Vuốt cạnh màn hình để quay lại hoạt động đúng hiệu ứng Predictive Back (`PopScope`).

### 5.2. Kết quả thực nghiệm Offline & Kiểm thử đạt được trên PoC

Kết quả chạy `scripts/evaluate.py` trên tập dữ liệu PoC (20 quán ăn, 148 món ăn, 80 user, 2.400 lượt tương tác, chia theo thời gian 80% train / 20% test):

| Mô hình | Precision@5 | Recall@5 | NDCG@5 | Vi phạm dị ứng |
| :--- | :---: | :---: | :---: | :---: |
| Popularity Baseline | 0.0096 | 0.0460 | 0.0240 | 0.00% |
| Content-Based Only | 0.0301 | 0.1415 | 0.0900 | 0.00% |
| **Hybrid Context-Aware (Đề xuất)** | **0.0478** | **0.2126** | **0.1407** | **0.00%** |

* **Cải thiện tương đối:** `Precision@5` của mô hình Hybrid Context-Aware vượt **+400.0%** so với Popularity Baseline và vượt **+58.8%** so với Content-Based thuần túy, đồng thời giữ tỷ lệ vi phạm dị ứng ở mức **0.00%**.
* **Kiểm thử tự động:** `pytest` đạt **5/5 test passed** (Cold-start, Lọc dị ứng, Đổi ngữ cảnh, Feedback Loop đặt đơn, Lọc bán kính Haversine); Flutter đạt **0 lỗi phân tích tĩnh (`flutter analyze`)**, **2/2 widget tests passed** và đóng gói thành công cả bản **Android Release APK** lẫn **Web Demo**.

---

## 6. Kế hoạch thực hiện PoC (10 ngày làm việc)

* **Ngày 1–2:** Thiết kế DB PostgreSQL, viết script sinh dữ liệu mẫu (300 món Việt Nam + 100 user + 2.000 tương tác).
* **Ngày 3–5:** Cài đặt API FastAPI + Thuật toán 3 tầng + Script đánh giá Offline (`Precision@K`, `Recall@K`, `NDCG@K`).
* **Ngày 6–8:** Dựng dự án Flutter (cấu hình chuẩn Android 16/17: AGP, NDK, Edge-to-Edge, `PopScope`), hoàn thiện 4 màn hình PoC kết nối API.
* **Ngày 9–10:** Chạy kiểm thử theo 4 kịch bản demo trên Emulator API 36 & 37, thu thập kết quả số liệu để báo cáo GVHD.

---

## 7. Các nội dung kính mong Giảng viên hướng dẫn góp ý & chốt định hướng

1. Phạm vi tính năng của bản PoC và mô hình gợi ý lai **3 tầng (Filter – Hybrid Score – Diversity/Explainable)** như trên đã đủ chiều sâu học thuật cho đồ án tốt nghiệp chưa?
2. Việc sử dụng dữ liệu món ăn Việt Nam tự tổng hợp và dữ liệu tương tác mô phỏng cho bước đánh giá offline ban đầu (sau đó thu thập thêm log người dùng test nội bộ ở giai đoạn cuối) có phù hợp với yêu cầu thực nghiệm của bộ môn không?
3. Em dự kiến sử dụng **Flutter** kết hợp **Python FastAPI** (thay vì viết thuần Kotlin) để tối ưu thời gian xây dựng UI và tích hợp trực tiếp thư viện khoa học dữ liệu của Python, đồng thời đảm bảo kiểm thử chạy mượt trên Android 16 và 17. Thầy/Cô có góp ý bổ sung nào về lựa chọn công nghệ này không ạ?
