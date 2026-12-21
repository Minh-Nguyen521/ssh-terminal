# Remote Access với Tailscale — SSHTerminal

SSH tới máy của bạn **ngoài LAN** mà không cần mở port, port-forward, hay public IP — dùng Tailscale (WireGuard mesh VPN miễn phí cho cá nhân, tối đa 100 thiết bị).

## 1. Cài Tailscale

### Trên máy tính (máy muốn SSH tới — macOS ví dụ)

```bash
brew install --cask tailscale
```
hoặc tải từ https://tailscale.com/download → mở app → Sign in (Google/GitHub/Microsoft/email).

Bật: menu bar → Tailscale icon → **Connect**.

### Trên iPhone

1. App Store → cài **Tailscale**.
2. Đăng nhập **cùng một tài khoản** Tailscale với máy tính.
3. Mở app → toggle **VPN** ON (iOS xin quyền thêm VPN configuration → Allow).

> Tailscale hoạt động như một VPN profile của iOS, chỉ route dải IP của tailnet (100.x), không ảnh hưởng traffic thường.

## 2. Lấy IP 100.x của máy tính

Trên máy tính:

```bash
tailscale ip -4
# vd: 100.101.102.103
```
hoặc xem trên admin console: https://login.tailscale.com/admin/machines — mỗi máy có tên (MagicDNS, vd `minhs-mbp.tailnet-xxxx.ts.net`) và IP 100.x.

Khuyến nghị dùng **MagicDNS hostname** (ổn định hơn IP): Settings → DNS → bật MagicDNS. Khi đó SSH tới `minhs-mbp` thay vì `100.101.102.103`.

## 3. Dùng IP đó trong host profile của SSHTerminal

Trong ConnectionFormView:

- **Host:** `100.101.102.103` (hoặc MagicDNS hostname)
- **Port:** `22`
- **Username / auth:** như bình thường (password hoặc SSH key)

Tailscale giữ kết nối firewall-friendly: cả hai thiết bị đều gọi ra server điều phối, không cần mở bất kỳ port nào phía router. Kết nối giữa 2 node (khi khả thi) là peer-to-peer có mã hóa WireGuard.

## 4. Checklist trước khi test

- [ ] Cả hai thiết bị đã Connect và **online** trong admin console.
- [ ] macOS: bật **Remote Login** (System Settings → General → Sharing → Remote Login = ON). Kiểm tra user của bạn được phép truy cập.
- [ ] Linux: `sudo systemctl enable --now ssh`.
- [ ] Ping thử: `tailscale ping 100.101.102.103`.

## 5. Troubleshooting

### iPhone không thấy máy / timeout khi connect
- Kiểm tra Tailscale trên **iPhone đang bật** (icon VPN trên status bar).
- `tailscale status` trên máy tính — node phải "idle/active", không phải offline.
- Máy tính sleep → WoL không có qua Tailscale; giữ máy awake (`caffeinate`) hoặc bật "Prevent automatic sleeping".

### Local Network permission prompt
- iOS lần đầu dùng Bonjour sẽ hỏi **"Allow SSHTerminal to find and connect to devices on your local network"** → Allow.
- Nếu đã Deny: Settings → Privacy & Security → **Local Network** → bật lại cho SSHTerminal.
- Lưu ý: khi dùng **IP 100.x qua Tailscale**, không cần Local Network permission — chỉ Bonjour discovery trong LAN mới cần.
- Personal Hotspot / "Frozen frame" mạng khách: Bonjour thường không xuyên qua router mesh/guest WiFi — bình thường.

### macOS Remote Login
- `Remote Login` phải ON (Sharing settings), và user nằm trong "Allow full disk access / These users".
- Test từ máy khác: `ssh user@100.x.x.x` trước khi test từ iPhone.

### Keychain / SSH key trên iOS
- App lưu key trong **iOS Keychain** — không export được ra ngoài app (keychain per-app, protected).
- Muốn dùng key có sẵn: copy private key (OpenSSH format) rồi paste vào app trong lần cấu hình đầu — không dùng PPK của PuTTY (convert: `puttygen key.ppk -O private-openssh -o key`).
- Passphrase của key sẽ được hỏi lúc connect nếu key có passphrase.
- Nếu nghi ngờ keychain corrupt: xóa profile trong app rồi thêm lại.

### Kết nối SSH đứng sau khi handshake
- mtu của Tailscale wireguard đôi khi làm treo trên một số ISP — thử `tailscale up --mtu=1280` ở máy computer (không áp dụng iOS).
- Kiểm tra server sshd log: `sudo tail -f /var/log/auth.log` (Linux) hoặc Console.app (macOS).

### Không nhớ IP
- MagicDNS hostname là cách sạch nhất; IP 100.x cũng ổn định trừ khi node removed/re-added.
- `tailscale whois` không cần — chỉ cần admin console.

## 6. An ninh

- Tailnet của bạn là private — không ai ngoài các thiết bị trong account (hoặc node bạn share) kết nối được.
- Vẫn nên dùng key-based auth + disable password SSH trên server.
- Có thể tắt Tailscale VPN toggle bất cứ lúc nào từ Settings/iOS Control Center.
