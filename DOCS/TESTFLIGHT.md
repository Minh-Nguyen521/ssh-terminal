# TestFlight — SSHTerminal

Hướng dẫn từng bước đưa SSHTerminal lên TestFlight với Apple Developer tài khoản cá nhân (Individual).

## 0. Yêu cầu

- Apple Developer Program ($99/năm) — enrollment **Individual** là đủ, không cần organization.
- Xcode 15+ đã đăng nhập Apple ID: **Xcode → Settings → Accounts → Add Apple ID**.
- iPhone thật để cài build TestFlight (build ad-hoc/dev vẫn chạy tốt qua TestFlight).

## 1. Tạo record App Store Connect

1. Truy cập https://appstoreconnect.apple.com → **My Apps → New App (+)** (lần đầu cần bấm Agree các agreement mới).
2. Điền:
   - **Platforms:** iOS
   - **Name:** SSHTerminal (đổi nếu bị trùng)
   - **Primary Language:** English (U.S.)
   - **Bundle ID:** `com.minh.sshterminal` *(phải khớp `project.yml` / Signing & Capabilities)*
   - **SKU:** `sshterminal-001`
3. **Access:** Full Access → Create.

> Nếu Bundle ID `com.minh.sshterminal` chưa tồn tại, Xcode tự tạo khi build/archive ở bước dưới (cần đăng ký trong Certificates, Identifiers & Profiles hoặc để Xcode "automatically manage signing").

## 2. Chuẩn bị Info.plist / project.yml

- **Version:** `MARKETING_VERSION` (vd 1.0), **Build:** `CURRENT_PROJECT_VERSION` (vd 1) — tăng build mỗi lần upload.
- **ITSAppUsesNonExemptEncryption = NO** (app chỉ dùng HTTPS/SSH của hệ thống — tránh câu hỏi export compliance mỗi upload).
- Cần các key Local Network / Bonjour (nếu đã thêm trong project):
  ```
  NSLocalNetworkUsageDescription: "SSHTerminal scans your local network for SSH servers to make connecting easier."
  NSBonjourServices: ["_ssh._tcp"]
  ```
- Privacy manifest nếu dùng required-reason APIs.

## 3. Archive & Upload bằng Xcode

1. Chọn scheme **SSHTerminal**, destination: **Any iOS Device (arm64)**.
2. **Product → Archive**.
3. Organizer mở ra → chọn archive → **Distribute App → TestFlight & App Store → Upload**.
4. Chọn **Automatically manage signing**; leave "Upload symbols to Apple" bật (crash symbolication).
5. Upload và chờ processing (~5–30 phút). Build xuất hiện trong **App Store Connect → TestFlight**.

### Lỗi hay gặp khi upload
- **Invalid Bundle ID / signing**: kiểm tra team trong Signing & Capabilities trùng account cá nhân.
- **Missing Purpose String**: thiếu `NSLocalNetworkUsageDescription` → ITMS-90xxx rejection ở bước upload.
- **Export compliance**: sau upload, vào TestFlight → build → Answer questions (hoặc set ITSAppUsesNonExemptEncryption).

## 4. Internal Testing (nhanh nhất)

1. TestFlight tab → **Internal Testing → Create Group** (vd "Team").
2. Thêm testers: đây chính là Apple ID của bạn (Developer role mặc định có thể test). Tối đa 100 internal testers, **không cần review của Apple**, processing xong là cài được.
3. Tải app **TestFlight** từ App Store trên iPhone → mở link invite (email/TestFlight tự hiện).

## 5. External Testing (cần Beta App Review)

1. **External Testing → Create Group** → thêm email tester (tối đa 10,000).
2. Điền **Beta App Review Information**:
   - Notes cho reviewer: xem checklist §6.
   - Có thể cần một SSH server demo reviewer có thể truy cập (public IP / port đã mở) — hoặc giải thích app yêu cầu người dùng tự có server.
3. Submit → Beta App Review (thường 1–2 ngày, nhẹ hơn full review).
4. Được duyệt → mọi build mới trong group tự available.

## 6. Checklist App Review Notes (app network utility)

Soạn sẵn phần "Notes for App Review":

- [ ] **Mục đích app**: "SSHTerminal is an SSH client that lets users securely connect to *their own* servers/machines over SSH to run a terminal session. It does not provide, host, or sell any server or content. Users enter their own credentials and server addresses."
- [ ] **Demo credentials / server**: cung cấp 1 SSH test account công khai (host, username, password) để reviewer login thử, hoặc ghi rõ "Reviewer can use their own SSH server; app connects to user-provided hosts only." *Best practice: mở 1 VM/VPS port 22 với user bị giới hạn.*
- [ ] **Privacy (nutrition label)**: App Store Connect → App Privacy:
  - Data collected: **None** (hoặc identifiers nếu có analytics). Credentials/passwords được lưu **trên thiết bị (Keychain)** và không gửi đi đâu trừ SSH server của người dùng.
  - Data linked to user: No. Data used for tracking: No.
- [ ] **Local Network**: giải thích quyền Local Network chỉ dùng cho Bonjour discovery (`_ssh._tcp`) trong LAN của người dùng.
- [ ] **No VPN/proxy claims**: app là SSH client, không claim chức năng VPN.
- [ ] **Screenshots**: không chứa nội dung server của người thật, không có credential thật.
- [ ] **Guideline 2.5.2 (Networking)**: app dùng mạng để kết nối SSH do người dùng chỉ định — OK.
- [ ] Export compliance: ITSAppUsesNonExemptEncryption = NO.

## 7. Quy trình lặp

```
Sửa code → tăng CURRENT_PROJECT_VERSION → Archive → Upload →
Internal testers thấy ngay → External testers sau Beta Review (build đầu tiên)
```

Build expire sau 90 ngày — bump version & re-upload định kỳ.
