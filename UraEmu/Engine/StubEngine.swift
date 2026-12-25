import UIKit
import CoreGraphics

/// Engine tạm để UI chạy được trước khi có core i386.
/// Chỉ vẽ màn hình console giả: thông tin cấu hình, trạng thái boot và phím vừa bấm.
final class StubEngine: EmulatorEngine {
    var onStateChange: ((VMState) -> Void)?
    var onFrame: ((CGImage) -> Void)?
    var onLog: ((String) -> Void)?

    private var launch: EngineLaunch?
    private var timer: Timer?
    private var tick = 0
    private var state: VMState = .stopped { didSet { onStateChange?(state) } }
    private var lastKey = "—"
    private var cdPath: String?

    func start(_ launch: EngineLaunch) {
        self.launch = launch
        cdPath = launch.isoURL?.lastPathComponent
        tick = 0
        state = .running
        log("UraEmu \(launch.config.architecture.rawValue) — core chưa được cài đặt (StubEngine).")
        log("CPU: \(launch.config.cpuModel.rawValue) ×\(launch.config.cpuCores), RAM \(launch.config.ramMB) MB, mode \(launch.config.executionMode.rawValue)")
        startTimer()
    }

    func pause() {
        guard state == .running else { return }
        timer?.invalidate()
        state = .paused
        render()
    }

    func resume() {
        guard state == .paused else { return }
        state = .running
        startTimer()
    }

    func reset() {
        guard let launch = launch else { return }
        log("Reset.")
        start(launch)
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        state = .stopped
    }

    func sendKey(scancode: UInt8, pressed: Bool) {
        lastKey = String(format: "0x%02X %@", scancode, pressed ? "↓" : "↑")
    }

    func sendMouse(dx: Int, dy: Int, buttons: UInt8) {}

    func changeCD(url: URL?) {
        cdPath = url?.lastPathComponent
        log(url == nil ? "Đã rút đĩa CD." : "Đã đổi CD: \(url!.lastPathComponent)")
    }

    // MARK: -

    private func log(_ s: String) { onLog?(s) }

    private func startTimer() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            self?.tick += 1
            self?.render()
        }
        render()
    }

    private func render() {
        guard let cfg = launch?.config else { return }
        let size = cfg.resolution.size
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: size.width, height: size.height))
        let image = renderer.image { ctx in
            UIColor.black.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: size.width, height: size.height))

            let font = UIFont.monospacedSystemFont(ofSize: 16, weight: .regular)
            let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: UIColor(white: 0.85, alpha: 1)]
            let green: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: UIColor.systemGreen]

            var lines: [(String, Bool)] = [
                ("UraEmu BIOS (stub) v0.1", true),
                ("", false),
                ("CPU   : \(cfg.cpuModel.rawValue) x\(cfg.cpuCores) [\(cfg.architecture.rawValue)]", false),
                ("RAM   : \(cfg.ramMB) MB", false),
                ("Mode  : \(cfg.executionMode == .jit ? "JIT" : "Interpreter")", false),
                ("VGA   : \(cfg.graphics.rawValue), \(cfg.vramMB) MB", false),
                ("CD    : \(cdPath ?? "(trống)")", false),
                ("HDD   : \(launch?.diskURL?.lastPathComponent ?? "(trống)")", false),
                ("Boot  : " + cfg.bootOrder.map { $0.rawValue }.joined(separator: " > "), false),
                ("", false),
                ("Core i386 chưa được cài đặt — đây chỉ là màn hình thử UI.", true),
                ("Phím cuối: \(lastKey)", false)
            ]
            if tick % 2 == 0 { lines.append(("_", false)) }

            var y: CGFloat = 16
            for (text, highlight) in lines {
                (text as NSString).draw(at: CGPoint(x: 16, y: y), withAttributes: highlight ? green : attrs)
                y += 22
            }
        }
        if let cg = image.cgImage { onFrame?(cg) }
    }
}
