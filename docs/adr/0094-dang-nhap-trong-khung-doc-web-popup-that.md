# ADR-0094 — Đăng nhập ngay trong khung đọc web (popup thật + chế độ tương thích Google tùy chọn)

- Trạng thái: Accepted — 2026-12-04
- Card: WEB-LOGIN-INAPP-001 · Liên quan: WEB-AUTH-HANDOFF-001/002 (đưa đăng nhập ra trình duyệt)

## Bối cảnh

WEB-AUTH-HANDOFF-001/002 đưa bước đăng nhập Google (spage.vn, class.vicasa.org)
sang trình duyệt (Custom Tabs). Thử trên máy thật: đăng nhập xong quay lại app,
khung đọc **vẫn chưa đăng nhập**. Custom Tabs/Chrome và WebView của app có kho
cookie + IndexedDB riêng (Firebase Auth lưu phiên trong IndexedDB) ⇒ phiên không
bao giờ sang được khung đọc. Owner: *"tôi muốn đăng nhập bằng chính app để kế
thừa việc học ngôn ngữ trong app"* — từ điển, đọc to, lưu từ phải dùng được trên
trang đã đăng nhập. Owner bác bỏ phương án đăng nhập bằng trình duyệt.

Hai rào cản trong WebView:

1. **Không có cửa sổ thứ hai.** webview_flutter Android nạp `window.open` đè vào
   chính khung đọc ⇒ mất `window.opener`. Nút Google Identity Services (GSI) và
   Firebase `signInWithPopup` trả kết quả qua opener ⇒ hỏng.
2. **Google chặn OAuth trong WebView nhúng** (`403 disallowed_useragent`), nhận
   diện qua `; wv` trong User-Agent và brand "Android WebView" của client hints.
   Header `X-Requested-With` đã bị WebView bỏ (androidx.webkit 1.15 ghi rõ API
   allow-list không còn tác dụng) nên không cần xử lý.

## Quyết định

1. **Popup thật (native, `WebPopupPlugin.kt`).** Lấy WebView của khung đọc qua
   API công khai `WebViewFlutterAndroidExternalApi.getWebView`, bọc
   `WebChromeClientImpl` của plugin bằng lớp kế thừa `SecureWebChromeClient`
   (plugin chỉ nhận lớp này), chuyển tiếp đủ 11 callback plugin override, và tự
   xử lý `onCreateWindow` bằng WebView con thật qua `WebViewTransport` (giữ opener).
   - Popup tới trang đăng nhập (khớp `WebAuthHandoff.isLoginNavigation`) ⇒ hỏi
     Dart rồi hiện Dialog toàn màn hình (thanh trên: Đóng · tên miền · Mở trong
     trình duyệt).
   - Popup thường ⇒ y hệt plugin gốc (hỏi WebViewClient khung chính rồi nạp vào
     khung chính).
2. **Sheet "Trang này cần đăng nhập" có nút chính "Đăng nhập ngay trong app"**
   (Android, khi popup gắn được). Trình duyệt vẫn là lựa chọn phụ.
3. **"Chế độ tương thích đăng nhập Google" — TÙY CHỌN, MẶC ĐỊNH TẮT** (owner chọn
   2026-12-04 sau khi được giải thích rủi ro). Công tắc nằm ngay trong sheet, ghi
   rõ: trái chính sách của Google, có thể bị chặn bất cứ lúc nào. Khi bật:
   - Popup đăng nhập dùng UA kiểu Chrome (`WebInAppLogin.chromeLikeUserAgent`:
     bỏ `; wv`, `Build/…`, `Version/4.0`) + client hints brand "Google Chrome".
   - Khung chính chỉ đổi UA trên **tên miền người dùng đã chọn đăng nhập trong
     app** và các bước đăng nhập của chúng (`wantsCompat`); đổi UA chỉ khi vào/ra
     tên miền (chặn điều hướng → đổi UA → nạp lại đúng URL) để UA có hiệu lực
     trước khi request đi.
   - Tên miền đã chọn ⇒ lần sau đăng nhập thẳng, không hỏi lại. Chọn trình duyệt
     ⇒ gỡ tên miền khỏi danh sách.
   Khi tắt: không đổi gì; chọn "đăng nhập trong app" chỉ cho phép một lần (3 phút).
4. Lưu cục bộ (SharedPreferences): `web_reader_google_compat_v1`,
   `web_reader_inapp_login_hosts_v1`. Không đồng bộ.

## Hệ quả

- Đăng nhập xong, phiên nằm trong kho của app ⇒ khung đọc giữ phiên, công cụ học
  ngôn ngữ dùng được trên trang đã đăng nhập.
- Không bật chế độ tương thích ⇒ Google có thể vẫn báo `disallowed_useragent`;
  thanh popup luôn có "Mở trong trình duyệt" (luồng cũ).
- Phụ thuộc chi tiết nội bộ webview_flutter_android 4.12 (`SecureWebChromeClient`,
  `WebChromeClientImpl`). Nâng plugin mà lớp đổi ⇒ `attach` trả `false`, app tự
  về luồng cũ (không crash). Cần thêm `androidx.webkit:webkit` vào app.
- Android < 8 (API 26), iOS, Windows: giữ luồng WEB-AUTH-HANDOFF cũ.
- Bật cookie bên thứ ba cho khung đọc (iframe hỗ trợ đăng nhập cần) — subframe
  vẫn bị `_decideNavigation` chặn trừ iframe hỗ trợ đăng nhập.

## Kiểm chứng

- `test/web_reader/web_inapp_login_test.dart`: UA tương thích, phân loại popup,
  `wantsCompat` (mặc định tắt ⇒ không đổi gì), `skipPrompt`, store.
- Máy thật: spage.vn/login (GSI popup), class.vicasa.org (Firebase) — bật/tắt
  chế độ tương thích, quay lại app vẫn còn phiên.
