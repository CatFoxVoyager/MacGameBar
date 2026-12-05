# Security Policy

## Privacy & macOS Permission Transparency

MacGameBar is a **non-sandboxed** macOS utility (`Hardened Runtime` enabled) so it can read local Steam libraries across external drives, observe Xbox Guide presses while backgrounded, and focus/close full-screen game sessions cleanly. Because macOS Input Monitoring and Accessibility permissions are sensitive, MacGameBar enforces strict technical boundaries that are verified in CI (`./scripts/verify-repo.sh`):

- **Zero Keylogging:** `IOHIDPassiveSource` matches **only** Gamepad (`0x01/0x05`), Multi-Axis Controller (`0x01/0x08`), and Consumer Page (`0x0C` / `0x0223` AC Home) HID usages, and explicitly rejects non-gamepad/keyboard devices.
- **Strictly Passive HID:** `IOHIDManager` always opens with `kIOHIDOptionsTypeNone` (never `kIOHIDOptionsTypeSeizeDevice`) so games and macOS continue receiving controller events normally.
- **No Screen Recording Permission Required:** Live Xbox stream previews are captured strictly in-process from MacGameBar's own `WKWebView` instance.
- **Local-Only Session Persistence:** Optional WebKit Xbox/Microsoft session cookies are stored locally in `~/Library/Application Support/MacGameBar/xbox-webkit-cookies.plist` with owner-only (`0600`) file permissions. No telemetry or analytics are sent anywhere.
- **Domain Allowlist:** Built-in WebKit streaming restricts main-frame navigation to official Xbox and Microsoft OAuth HTTPS domains (`XboxAllowedDomainPolicy`).

## Supported Versions

| Version | Supported |
|---------|-----------|
| `0.3.x` | Yes |
| `< 0.3.0` | No |

## Reporting a Vulnerability

Please **do not** open a public GitHub issue for security vulnerabilities.

Instead, report security concerns privately via [GitHub Security Advisories](https://github.com/CatFoxVoyager/MacGameBar/security/advisories/new). Please include:

- A clear description of the vulnerability and affected component
- Steps to reproduce (including macOS version and build version)
- Potential impact and any suggested mitigation

Maintainers will acknowledge receipt promptly and coordinate a fix and disclosure timeline.
