# UraEmu

Chạy máy ảo trên iOS 15+ (viết lại từ đầu, không dùng QEMU).

## Trạng thái

- Giao diện SwiftUI: thư viện VM, nhập ISO (kiểm tra ISO9660 + El Torito), tạo ổ cứng ảo,
  cài đặt VM (CPU i386, RAM, JIT/interpreter, thứ tự boot, màn hình, mạng, âm thanh),
  màn hình chạy VM (framebuffer, bàn phím mềm/cứng, touchpad, log).
- Core giả lập: **chưa có**. `StubEngine` chỉ vẽ màn hình thử. Core i386 thật cài đặt
  protocol `EmulatorEngine` (`UraEmu/Engine/EmulatorEngine.swift`).

## Build

```sh
brew install xcodegen
xcodegen generate
open UraEmu.xcodeproj
```

CI (`.github/workflows/build.yml`) build IPA không ký trên mỗi lần push vào `main`.

## Cấu trúc

- `UraEmu/Models` — `VMConfig` và các enum cấu hình
- `UraEmu/Storage` — `VMStore`, `ISOInspector`
- `UraEmu/Engine` — `EmulatorEngine`, `VMSession`, `StubEngine`
- `UraEmu/Input` — bảng scancode PS/2
- `UraEmu/Views` — giao diện
