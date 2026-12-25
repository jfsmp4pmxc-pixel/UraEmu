import Foundation
import CoreGraphics

enum VMState: Equatable {
    case stopped
    case running
    case paused
    case failed(String)

    var title: String {
        switch self {
        case .stopped: return "Đã tắt"
        case .running: return "Đang chạy"
        case .paused: return "Tạm dừng"
        case .failed: return "Lỗi"
        }
    }
}

/// Thông tin giao cho core khi khởi động.
struct EngineLaunch {
    var config: VMConfig
    var isoURL: URL?
    var diskURL: URL?
}

/// Giao diện giữa UI và core giả lập.
/// Core i386 thật (CPU, MMU, thiết bị, JIT) sẽ cài đặt protocol này,
/// UI không cần đổi.
protocol EmulatorEngine: AnyObject {
    var onStateChange: ((VMState) -> Void)? { get set }
    /// Gọi mỗi khi có frame mới.
    var onFrame: ((CGImage) -> Void)? { get set }
    /// Dòng log (BIOS, serial, debug).
    var onLog: ((String) -> Void)? { get set }

    func start(_ launch: EngineLaunch)
    func pause()
    func resume()
    func reset()
    func stop()

    /// Gửi phím (PS/2 scancode set 1).
    func sendKey(scancode: UInt8, pressed: Bool)
    /// Chuột tương đối (dx, dy) và nút bấm bitmask (bit0 trái, bit1 phải, bit2 giữa).
    func sendMouse(dx: Int, dy: Int, buttons: UInt8)
    /// Đổi / rút đĩa CD khi VM đang chạy.
    func changeCD(url: URL?)
}
