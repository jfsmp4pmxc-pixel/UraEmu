import Foundation
import CoreGraphics

/// Phiên chạy của một VM: giữ engine, trạng thái, frame và log để UI quan sát.
@MainActor
final class VMSession: ObservableObject {
    @Published private(set) var state: VMState = .stopped
    @Published private(set) var frame: CGImage?
    @Published private(set) var logLines: [String] = []

    let config: VMConfig
    private let engine: EmulatorEngine
    private let isoURL: URL?
    private let diskURL: URL?

    init(config: VMConfig, isoURL: URL?, diskURL: URL?, engine: EmulatorEngine = StubEngine()) {
        self.config = config
        self.isoURL = isoURL
        self.diskURL = diskURL
        self.engine = engine

        engine.onStateChange = { [weak self] s in
            DispatchQueue.main.async { self?.state = s }
        }
        engine.onFrame = { [weak self] img in
            DispatchQueue.main.async { self?.frame = img }
        }
        engine.onLog = { [weak self] line in
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.logLines.append(line)
                if self.logLines.count > 500 { self.logLines.removeFirst(self.logLines.count - 500) }
            }
        }
    }

    func start() { engine.start(EngineLaunch(config: config, isoURL: isoURL, diskURL: diskURL)) }
    func pause() { engine.pause() }
    func resume() { engine.resume() }
    func reset() { engine.reset() }
    func stop() { engine.stop() }
    func changeCD(url: URL?) { engine.changeCD(url: url) }
    func key(_ scancode: UInt8, pressed: Bool) { engine.sendKey(scancode: scancode, pressed: pressed) }
    func mouse(dx: Int, dy: Int, buttons: UInt8) { engine.sendMouse(dx: dx, dy: dy, buttons: buttons) }
}
