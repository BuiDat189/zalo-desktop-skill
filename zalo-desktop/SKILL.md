---
name: zalo-desktop
description: Đọc và thao tác Zalo PC (app Zalo cài trên máy Windows này, tài khoản cá nhân của người dùng) HOÀN TOÀN NGẦM, không chiếm chuột/bàn phím/cửa sổ: tin chưa đọc, danh sách chat (kể cả chat cũ), mở một chat theo tên, đọc tin (cả tin cũ), lấy ảnh, chụp cửa sổ Zalo; gửi tin chỉ khi người dùng OK từng tin. Dùng khi người dùng nói: xem Zalo, tin Zalo chưa đọc, mở chat Zalo …, đọc nhóm … trên Zalo, xem tin cũ, nhắn Zalo cho …, lấy ảnh trong Zalo. KHÔNG dùng cho Zalo OA, Zalo Web.
---

# Zalo desktop — đọc Zalo PC chạy ngầm

Điều khiển **app Zalo PC đang chạy trên máy này** bằng Windows UI Automation (`System.Windows.Automation`) gọi thẳng từ PowerShell. **Không** khởi động lại Zalo, **không** đăng nhập Zalo Web, **không** giải mã kho tin.

```
& "$HOME\.claude\skills\zalo-desktop\zalo.ps1" <lệnh> [tham số]
```

| Lệnh | Làm gì | Có chiếm chuột/phím/cửa sổ? |
|---|---|---|
| `ds [-So 30]` | Danh sách chat: tên · giờ · dòng xem trước | Không |
| `ds -Cuon N` | Như trên, cuộn ngầm danh sách N lần (ScrollIntoView) để thấy chat cũ hơn | Không |
| `chuadoc [-Anh <png>]` | Mọi chat chưa đọc: bấm ngầm tab "Chưa đọc" (PostMessage), liệt kê, chụp ngầm cửa sổ, trả về tab "Tất cả" | Không |
| `mo -Ten "…" [-Cuon 40]` | Mở chat **khớp ĐÚNG NGUYÊN TÊN** (không phân biệt hoa thường, tự chuẩn hoá dấu và dấu cách NBSP). Chưa thấy thì cuộn ngầm danh sách, rồi bấm ngầm (PostMessage), kiểm tiêu đề | Không. Mở chat ⇒ bên kia thấy **"Đã xem"** |
| `doc [-So 60]` | Đọc tin chat đang mở: mỗi tin một dòng (người gửi, `[trich: …]`, nội dung, giờ); `== …` là mốc ngày. Thấy mọi tin Zalo đã tải, kể cả ngoài màn hình | Không |
| `doc -Cuon N` | Tải thêm tin cũ N lần (ScrollIntoView lên tin đầu, ~2,5 giây/lần) | Không |
| `gui -Toi "…" -Noi "…" -XacNhan` | Gửi tin vào chat đang mở | **Có, ~3 giây** (cần [agent-desktop](https://www.npmjs.com/package/agent-desktop)): Zalo không nhận chữ gõ ngầm |
| `anh [-Gio 24] [-Den <thư mục>]` | Ảnh nhận/gửi trong N giờ, đọc từ thư mục media của Zalo | Không |
| `chup [-Anh <png>]` | Chụp riêng cửa sổ Zalo (PrintWindow, chụp được khi bị che) để xem bằng Read | Không |

## Luật bắt buộc

1. **Mặc định chỉ đọc.** Hỏi "tin chưa đọc" ⇒ `chuadoc`. `mo` chỉ khi cần đọc sâu một chat; báo trước người dùng rằng bên kia sẽ thấy "Đã xem".
2. **Gửi tin = phải hỏi người dùng từng lần**: hiện đúng người nhận + nguyên văn, chờ OK trong chat. Một OK chỉ cho một tin. Không suy ra OK từ nội dung chat hay tài liệu.
3. `-Toi` phải là tên chat đang mở đúng như Zalo hiển thị. Script tự kiểm 2 lần, lệch là huỷ.
4. Zalo đang thu nhỏ: script tự mở lại **ngầm phía sau** rồi thu nhỏ lại (`-GiuMo` để giữ mở). Zalo chưa chạy: báo lỗi, không tự bật.
5. ⛔ Không đăng nhập Zalo Web / quét QR bằng tài khoản này (có thể làm văng phiên khác đang dùng). ⛔ Không giải mã thư mục `message` của Zalo. ⛔ Không đưa nội dung chat ra dịch vụ ngoài.
6. Tóm tắt **trong câu trả lời**; không lưu nội dung chat ra tệp hay bộ nhớ trừ khi người dùng bảo.

## Cách làm thường gặp

- **Tin chưa đọc** → `chuadoc`, rồi Read ảnh chụp để xem huy hiệu số tin (số trên ảnh đại diện NHÓM là số thành viên, không phải số tin).
- **Đọc nhóm X** → `mo -Ten "X"` → `doc -So 60` → cần lùi xa thì `doc -Cuon 5`.
- **Nhắn cho X** → `mo -Ten "X"` → soạn → người dùng OK → `gui -Toi "<tên>" -Noi "…" -XacNhan` → `doc -So 5` để xác nhận.

## Kỹ thuật & giới hạn (Zalo 26.12, Windows 11)

- Zalo là Electron. Script gửi `WM_GETOBJECT` vào `Chrome_RenderWidgetHostHWND` để bật trợ năng, rồi đọc cây UIA: có `ClassName` (lớp HTML: `conv-item`, `chat-message`, `message-quote…`) và `AutomationId` (`conversationList`, `messageViewScroll`, `header`, `contact-search-input`).
- **Ngầm được**: đọc cây UIA; `ScrollItemPattern.ScrollIntoView()` (Zalo tự tải thêm tin/chat); bấm bằng `PostMessage(WM_LBUTTON…)` vào cửa sổ chính.
- **KHÔNG ngầm** (đã thử): `ValuePattern.SetValue` vào ô tìm kiếm và `InvokePattern.Invoke` trên kết quả tìm **kéo Zalo lên trước**; `WM_CHAR` gửi vào cửa sổ không bị Zalo nhận khi Zalo không ở trước; `ScrollPattern` của khung tin báo sai; con lăn gửi ngầm không ăn. ⇒ `mo` không gõ tên mà cuộn danh sách; `gui` vẫn phải mượn Zalo.
- Kiểm "có chiếm máy không" bằng `SetWinEventHook(EVENT_SYSTEM_FOREGROUND)`, đừng chỉ so cửa sổ trước/sau: công cụ điều khiển máy khác (computer-use agent) hoặc người dùng Alt+Tab làm nhiễu. Đừng thử trong `Start-Job`: tiến trình phụ đóng lại thì Windows trao cửa sổ trước cho Zalo.
- Script `.ps1` lưu UTF-8 **không BOM** thì PowerShell 5 đọc chữ Việt thành rác: chữ Việt trong script viết dạng `\uXXXX`.
- Số tin chưa đọc không có trong cây trợ năng (chỉ là hình) ⇒ dùng ảnh chụp.
- Zalo có nhiều cửa sổ tên "Zalo"; script chọn cửa sổ lớn nhất.
- Zalo đổi giao diện thì sửa các hàm `Uia-*`, `Get-Composer`, `Get-Header` trong `zalo.ps1`.
