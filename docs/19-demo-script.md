# Kịch bản demo OurSpace (sau khi sửa)

Dùng 2 simulator: **iPhone 17** (máy A) và **iPhone 17 Pro** (máy B).  
Backend: `docker compose up -d` — health `http://127.0.0.1:8080/actuator/health`.

**Tài khoản demo đã ghép (nhiều dữ liệu bản đồ / kỷ niệm):**

| Máy | Email | Mật khẩu |
|---|---|---|
| A | `an@ourspace.dev` | `Password123!` |
| B | `binh@ourspace.dev` | `Password123!` |

Nếu thầy muốn xem **ghép đôi từ đầu**, đăng xuất rồi đăng ký 2 tài khoản mới (mục 2).

Nếu backend vừa restart, JWT hết hạn → **đăng nhập lại**. Không wipe Docker volume.

---

## 0. Mở đầu (~30 giây)

> OurSpace là không gian riêng cho **đúng một cặp đôi**. Không phải mạng xã hội. Hai người ghép mã mời, rồi chia sẻ ảnh, lịch, kế hoạch hẹn, kỷ niệm và bản đồ những chỗ đã đi.  
> Ảnh chỉ hai người trong couple xem được. Demo trên iOS Simulator vì đây là đồ án học, chưa dùng tài khoản Apple Developer trả phí.

---

## 1. Đăng ký / đăng nhập / hồ sơ

**Làm:** mở app → Đăng nhập (hoặc Đăng ký nếu demo tài khoản mới) → vào Couple Home kiểu Locket.

**Nói:**

> Form có validation, loading và lỗi. Token JWT lưu trên máy; đóng app mở lại vẫn còn phiên. Hồ sơ: sửa tên hiển thị, ảnh đại diện. Nút **Đăng xuất** ở menu bên và ở màn ghép đôi.

**Menu (icon hamburger):** Hồ sơ.

---

## 2. Ghép đôi (đã sửa)

Trước đây chỉ máy **nhập mã** nhảy vào không gian chung; máy **tạo mã** đứng yên.  
Giờ máy tạo mã hỏi lại server mỗi 3 giây.

**Làm (2 tài khoản mới):**

1. Máy A: Tạo mã mời → **giữ màn mã**, đừng back, đừng đăng xuất.
2. Máy B: Nhập mã mời → gửi.
3. Đợi ~3 giây: máy A tự vào camera / Couple Home.

**Nói:**

> Mã dùng một lần, hết hạn 24 giờ. Không tự ghép với chính mình. Người đã có couple thì không ghép tiếp. Khi B nhập xong, A không cần bấm gì — app tự mở không gian chung.

---

## 3. Màn hình chính (camera Locket)

**Làm:** vuốt / chụp hoặc chọn ảnh thư viện → gửi. Máy kia (đang mở Photos/home) thấy ảnh mới qua polling trong app.

**Nói:**

> Home là camera kiểu Locket: gửi JPEG/PNG, có preview, loading, retry. Widget iOS (WidgetKit) hiện ảnh mới nhất qua App Group. Không dùng APNs background vì cần tài khoản Apple trả phí — trong scope đồ án dùng polling khi màn ảnh đang mở.

Không còn mục “Gửi ảnh cho người ấy” trong sidebar. Gửi ảnh ngay trên home.

---

## 4. Timeline ảnh

**Làm:** từ camera/home vào timeline (vuốt lên theo UI Locket) → mở 1 ảnh → thả reaction.

**Nói:**

> Timeline chỉ của couple. Người thứ ba không đọc được. Có ảnh chi tiết và reaction.

---

## 5. Phòng chat

**Menu:** Phòng chat của hai bạn.

**Làm:** máy A gửi tin → máy B mở chat, thấy tin (kéo để tải lại nếu cần).

**Nói:**

> Chat nội bộ hai người, không realtime socket. Đủ để demo nhắn trong couple.

---

## 6. Ngày kỷ niệm & lịch chung

**Menu:** Ngày kỷ niệm & lịch chung.

**Làm:** lướt tháng → bấm một ngày có sự kiện → sửa / đánh dấu to-do. Có thể đưa kế hoạch hẹn lên lịch (mục 8).

**Nói:**

> Lịch chung của couple: sự kiện, ngày lễ, to-do theo ngày. Ngày đã qua thì việc hết hạn không chiếm lịch. Hai người cùng sửa; nếu đụng nhau thì báo conflict, tải bản mới rồi lưu lại.

---

## 7. Album chung

**Menu:** Album chung.

**Làm:** tạo album → thêm ảnh từ timeline.

**Nói:**

> Album chỉ chứa ảnh đã thuộc couple. Không kéo ảnh người lạ vào.

---

## 8. Kế hoạch hẹn + gợi ý AI + chọn quán

**Menu:** Kế hoạch hẹn → Tạo kế hoạch.

### 8.1 Gợi ý AI (Gemini)

**Làm:**

- Thành phố: `Hà Nội` (hoặc `Khánh Hoà`)
- Sở thích: `Cà phê, ngắm cảnh, chơi cầu lông`
- Bấm **Gợi ý AI theo sở thích** — đợi vài giây (có thể tới ~1 phút).

**Nói:**

> Đây là **chỗ duy nhất gọi Gemini**. AI viết tiêu đề, đoạn gợi ý và danh sách việc. Gợi ý **chưa kiểm chứng**, không đặt chỗ, không bịa giờ mở cửa. User sửa rồi mới **Lưu kế hoạch**.  
> Gemini 2.0-flash đã ngừng; app dùng `gemini-3.8-flash`. Nếu AI chậm/lỗi, backend vẫn có bản nháp local.

### 8.2 Chọn quán — **không phải AI**

**Làm:** trên một việc (ví dụ `chơi cầu lông`) → **Tìm quán theo việc này** hoặc ô tìm → ghim hiện trên bản đồ → chọn quán.

**Nói:**

> Chọn quán là **OpenStreetMap / Nominatim**. Tọa độ thật, không review, không ranking.  
> Ô “cầu lông” trước đây bị hiểu thành Cầu Long Biên nên trống. Đã sửa: tìm sân `badminton` / sân cầu lông.

### 8.3 Lưu và đưa lên lịch

**Làm:** Lưu kế hoạch → mở lại → **Đưa lên lịch chung** → sang Lịch thấy sự kiện.

**Nói:**

> Kế hoạch lưu theo couple. Có thể đưa thành sự kiện lịch để hai người cùng xem.

---

## 9. Bản đồ kỷ niệm

**Menu:** Bản đồ kỷ niệm.

**Làm (nên dùng An/Bình — đã seed nhiều ghim):**

- Xem ghim quán từ các kế hoạch
- +/- zoom, bấm ghim để phóng gần
- Đổi lớp đường phố / vệ tinh (Esri, không cần Google Maps SDK trả phí)
- Chỉ đường: mở Google Maps trên trình duyệt (URL, không SDK)

**Nói:**

> Bản đồ gom các bước kế hoạch có tọa độ thành ghim. Tile Esri miễn phí; không dùng Google Maps SDK vì cần billing. Mở Google Maps chỉ khi user bấm chỉ đường.

---

## 10. Kỷ niệm: hôm nay năm xưa & phong thư

**Menu:** Kỷ niệm (có thể có banner hồng trên drawer).

**Tab 1 — Năm xưa:** ảnh đúng ngày này các năm trước.

**Tab 2 — Phong thư:** lời nhắn khóa ngày; tới ngày mới mở.

**Nói:**

> Không phải feed công khai. Ảnh “hôm nay năm xưa” lấy từ timeline couple. Phong thư có ngày mở; trước ngày đó vẫn niêm.

**Tài khoản An/Bình đã có dữ liệu fake để demo cho đẹp.**

---

## 11. Hủy ghép đôi

**Menu:** Hủy ghép đôi.

**Nói:**

> Tách hai tài khoản. Ảnh, album, lịch, kế hoạch **không xóa**. Sau khi tách, trong app không còn xem nội dung chung.

Không demo destructive trừ khi thầy hỏi.

---

## 12. Câu hỏi hay gặp

| Câu hỏi | Trả lời ngắn |
|---|---|
| Chọn quán có phải AI không? | Không. OSM. AI chỉ nút **Gợi ý AI theo sở thích**. |
| Sao máy tạo mã không vào? | Đã sửa: poll `GET /couples/me` mỗi 3 giây. |
| Sao tìm cầu lông trống? | “Cầu lông” trùng Cầu Long Biên. Giờ tìm `badminton`. |
| Sao không cài iPhone thật? | Cần Apple Developer trả phí. Đồ án demo Simulator. |
| App gọi API ngoài nào? | Gemini (gợi ý kế hoạch). Nominatim/OSM (quán). Esri (tile bản đồ). Google Maps chỉ URL chỉ đường. Backend local: PostgreSQL + object storage. |
| Firebase / push? | Scaffolding, không APNs. Ảnh mới: polling trong app. |
| Người thứ ba xem được ảnh? | Không. Mọi API (trừ login/register) cần JWT; resource gắn `couple_id`. |

---

## Thứ tự demo gọn (8–10 phút)

1. Hai máy An/Bình đã login — home camera.  
2. Menu: chat 10 giây.  
3. Lịch chung.  
4. Kế hoạch hẹn → AI gợi ý → tìm sân cầu lông → lưu.  
5. Bản đồ kỷ niệm (seed đẹp).  
6. Kỷ niệm (năm xưa + phong thư).  
7. (Nếu còn giờ) đăng xuất, 2 nick mới, ghép mã — máy trái tự vào.

**Không làm trên sân khấu:** `docker compose down -v`, commit secret, gọi AI liên tục cho “cho vui”.
