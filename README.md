# zalo-desktop — Claude Code skill đọc Zalo PC chạy ngầm

Skill cho [Claude Code](https://claude.com/claude-code): Claude đọc **app Zalo PC trên Windows** (tài khoản cá nhân) **mà không chiếm chuột, bàn phím hay cửa sổ** của bạn. Xem tin chưa đọc, danh sách chat, mở chat theo tên, đọc tin, cả tin cũ, lấy ảnh. Gửi tin thì Claude phải hỏi bạn từng tin.

Không dùng Zalo Web, không quét QR, không giải mã dữ liệu Zalo. Chỉ dùng Windows UI Automation trên app Zalo đang chạy.

## Cài

```powershell
git clone https://github.com/BuiDat189/zalo-desktop-skill.git
Copy-Item -Recurse .\zalo-desktop-skill\zalo-desktop "$HOME\.claude\skills\"
```

Yêu cầu: Windows 10/11, Windows PowerShell 5.1, Zalo PC đang chạy và đã đăng nhập. Lệnh `gui` (gửi tin) cần thêm `npm i -g agent-desktop`.

## Dùng

Nói với Claude Code: "xem Zalo có tin nào chưa đọc", "mở nhóm ABC trên Zalo đọc tin hôm qua"... Hoặc chạy tay:

```powershell
& "$HOME\.claude\skills\zalo-desktop\zalo.ps1" chuadoc
& "$HOME\.claude\skills\zalo-desktop\zalo.ps1" mo -Ten "Tên nhóm"
& "$HOME\.claude\skills\zalo-desktop\zalo.ps1" doc -Cuon 3
```

Danh sách lệnh, luật an toàn và giới hạn: xem [zalo-desktop/SKILL.md](zalo-desktop/SKILL.md).

## Lưu ý

- Mở một chat thì bên kia thấy "Đã xem".
- Zalo cập nhật giao diện có thể làm hỏng chỗ dò cây trợ năng. Sửa trong `zalo.ps1`.
- Dự án không liên quan tới Zalo/VNG. Chỉ dùng trên máy và tài khoản của chính bạn.

MIT License.
