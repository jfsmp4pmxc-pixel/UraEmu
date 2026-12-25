import Foundation
import SwiftUI

enum VMStoreError: LocalizedError {
    case notISO
    case copyFailed(String)

    var errorDescription: String? {
        switch self {
        case .notISO: return "File này không phải ISO9660 hợp lệ."
        case .copyFailed(let m): return "Không thể nhập file: \(m)"
        }
    }
}

/// Quản lý danh sách VM + file của từng VM trong Documents/VMs/<uuid>/.
@MainActor
final class VMStore: ObservableObject {
    @Published private(set) var vms: [VMConfig] = []
    @Published var lastError: String?

    private let fm = FileManager.default

    private var root: URL {
        let docs = fm.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return docs.appendingPathComponent("VMs", isDirectory: true)
    }

    init() {
        try? fm.createDirectory(at: root, withIntermediateDirectories: true)
        load()
    }

    // MARK: Đường dẫn

    func directory(for vm: VMConfig) -> URL {
        root.appendingPathComponent(vm.id.uuidString, isDirectory: true)
    }

    func isoURL(for vm: VMConfig) -> URL? {
        guard let iso = vm.iso else { return nil }
        return directory(for: vm).appendingPathComponent(iso.fileName)
    }

    func diskURL(for vm: VMConfig) -> URL? {
        guard let name = vm.diskFileName else { return nil }
        return directory(for: vm).appendingPathComponent(name)
    }

    // MARK: CRUD

    func load() {
        var result: [VMConfig] = []
        let dirs = (try? fm.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)) ?? []
        for dir in dirs {
            let file = dir.appendingPathComponent("config.json")
            guard let data = try? Data(contentsOf: file),
                  let cfg = try? JSONDecoder().decode(VMConfig.self, from: data) else { continue }
            result.append(cfg)
        }
        vms = result.sorted { $0.createdAt < $1.createdAt }
    }

    @discardableResult
    func create(name: String = "Máy ảo mới") -> VMConfig {
        var cfg = VMConfig()
        cfg.name = name
        try? fm.createDirectory(at: directory(for: cfg), withIntermediateDirectories: true)
        save(cfg)
        return cfg
    }

    func save(_ cfg: VMConfig) {
        do {
            let dir = directory(for: cfg)
            try fm.createDirectory(at: dir, withIntermediateDirectories: true)
            let data = try JSONEncoder.vmEncoder.encode(cfg)
            try data.write(to: dir.appendingPathComponent("config.json"), options: .atomic)
            if let i = vms.firstIndex(where: { $0.id == cfg.id }) {
                vms[i] = cfg
            } else {
                vms.append(cfg)
            }
        } catch {
            lastError = error.localizedDescription
        }
    }

    func duplicate(_ vm: VMConfig) {
        var copy = vm
        copy.id = UUID()
        copy.name = vm.name + " (bản sao)"
        copy.createdAt = Date()
        let src = directory(for: vm)
        let dst = directory(for: copy)
        do {
            try fm.copyItem(at: src, to: dst)
            save(copy)
        } catch {
            lastError = error.localizedDescription
        }
    }

    func delete(_ vm: VMConfig) {
        try? fm.removeItem(at: directory(for: vm))
        vms.removeAll { $0.id == vm.id }
    }

    // MARK: ISO

    /// Sao chép ISO người dùng chọn vào thư mục VM và đọc thông tin boot.
    func importISO(from source: URL, into vm: VMConfig) async throws -> VMConfig {
        let didAccess = source.startAccessingSecurityScopedResource()
        defer { if didAccess { source.stopAccessingSecurityScopedResource() } }

        var cfg = vm
        let dir = directory(for: cfg)
        let destName = "boot.iso"
        let dest = dir.appendingPathComponent(destName)
        let displayName = source.lastPathComponent
        let fm = self.fm

        let result: (Int64, ISOInspector.Info) = try await Task.detached(priority: .userInitiated) {
            do {
                try fm.createDirectory(at: dir, withIntermediateDirectories: true)
                if fm.fileExists(atPath: dest.path) { try fm.removeItem(at: dest) }
                try fm.copyItem(at: source, to: dest)
            } catch {
                throw VMStoreError.copyFailed(error.localizedDescription)
            }
            let size = (try? fm.attributesOfItem(atPath: dest.path)[.size] as? Int64) ?? 0
            return (size, ISOInspector.inspect(url: dest))
        }.value

        guard result.1.isISO9660 else {
            try? fm.removeItem(at: dest)
            throw VMStoreError.notISO
        }

        cfg.iso = MediaFile(fileName: destName,
                            displayName: displayName,
                            sizeBytes: result.0,
                            volumeLabel: result.1.volumeLabel,
                            isBootable: result.1.isBootable)
        if cfg.name == "Máy ảo mới" {
            cfg.name = result.1.volumeLabel ?? (displayName as NSString).deletingPathExtension
        }
        save(cfg)
        return cfg
    }

    func ejectISO(from vm: VMConfig) -> VMConfig {
        var cfg = vm
        if let url = isoURL(for: cfg) { try? fm.removeItem(at: url) }
        cfg.iso = nil
        save(cfg)
        return cfg
    }

    // MARK: Ổ cứng

    /// Tạo file ảnh đĩa raw dạng sparse (không chiếm dung lượng thật cho tới khi ghi).
    func createDisk(for vm: VMConfig) throws -> VMConfig {
        var cfg = vm
        let url = directory(for: cfg).appendingPathComponent("disk.img")
        if fm.fileExists(atPath: url.path) { try fm.removeItem(at: url) }
        guard fm.createFile(atPath: url.path, contents: nil) else {
            throw VMStoreError.copyFailed("không tạo được file")
        }
        let handle = try FileHandle(forWritingTo: url)
        defer { try? handle.close() }
        try handle.truncate(atOffset: UInt64(cfg.diskSizeGB) * 1024 * 1024 * 1024)
        cfg.diskFileName = "disk.img"
        save(cfg)
        return cfg
    }

    func removeDisk(from vm: VMConfig) -> VMConfig {
        var cfg = vm
        if let url = diskURL(for: cfg) { try? fm.removeItem(at: url) }
        cfg.diskFileName = nil
        save(cfg)
        return cfg
    }
}

extension JSONEncoder {
    static let vmEncoder: JSONEncoder = {
        let e = JSONEncoder()
        e.outputFormatting = [.prettyPrinted, .sortedKeys]
        return e
    }()
}
