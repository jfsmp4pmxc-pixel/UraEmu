import Foundation

// MARK: - Enums

enum CPUArchitecture: String, Codable, CaseIterable, Identifiable {
    case i386
    // Dự phòng cho các kiến trúc sau này.
    case x86_64
    case arm64

    var id: String { rawValue }

    var title: String {
        switch self {
        case .i386: return "x86 32-bit (i386)"
        case .x86_64: return "x86 64-bit (x86_64)"
        case .arm64: return "ARM 64-bit (AArch64)"
        }
    }

    /// Kiến trúc nào đã có core chạy được.
    var isImplemented: Bool { self == .i386 }
}

enum CPUModel: String, Codable, CaseIterable, Identifiable {
    case i486 = "486"
    case pentium = "Pentium"
    case pentium2 = "Pentium II"
    case pentium3 = "Pentium III"

    var id: String { rawValue }
}

enum ExecutionMode: String, Codable, CaseIterable, Identifiable {
    case interpreter
    case jit

    var id: String { rawValue }

    var title: String {
        switch self {
        case .interpreter: return "Interpreter (ổn định)"
        case .jit: return "JIT / Dynamic Recompiler (nhanh)"
        }
    }
}

enum BootDevice: String, Codable, CaseIterable, Identifiable {
    case cdrom, disk, floppy

    var id: String { rawValue }

    var title: String {
        switch self {
        case .cdrom: return "CD-ROM (ISO)"
        case .disk: return "Ổ cứng"
        case .floppy: return "Đĩa mềm"
        }
    }

    var symbol: String {
        switch self {
        case .cdrom: return "opticaldisc"
        case .disk: return "internaldrive"
        case .floppy: return "square.and.arrow.down"
        }
    }
}

enum GraphicsAdapter: String, Codable, CaseIterable, Identifiable {
    case vga = "VGA chuẩn"
    case cirrus = "Cirrus Logic GD5446"
    case vbe = "Bochs VBE"

    var id: String { rawValue }
}

enum NetworkMode: String, Codable, CaseIterable, Identifiable {
    case none = "Tắt"
    case nat = "NAT (user-mode)"

    var id: String { rawValue }
}

enum NetworkCard: String, Codable, CaseIterable, Identifiable {
    case ne2000 = "NE2000"
    case rtl8139 = "RTL8139"
    case pcnet = "AMD PCnet"

    var id: String { rawValue }
}

enum SoundCard: String, Codable, CaseIterable, Identifiable {
    case none = "Tắt"
    case sb16 = "Sound Blaster 16"
    case ac97 = "Intel AC'97"

    var id: String { rawValue }
}

enum Resolution: String, Codable, CaseIterable, Identifiable {
    case r640x480 = "640×480"
    case r800x600 = "800×600"
    case r1024x768 = "1024×768"

    var id: String { rawValue }

    var size: (width: Int, height: Int) {
        switch self {
        case .r640x480: return (640, 480)
        case .r800x600: return (800, 600)
        case .r1024x768: return (1024, 768)
        }
    }
}

// MARK: - Media

/// Một file (ISO / ảnh đĩa) đã được nhập vào thư mục của VM.
struct MediaFile: Codable, Equatable {
    /// Tên file bên trong thư mục VM.
    var fileName: String
    /// Tên hiển thị gốc.
    var displayName: String
    var sizeBytes: Int64
    /// Nhãn volume ISO9660 (nếu có).
    var volumeLabel: String?
    /// ISO có boot record El Torito.
    var isBootable: Bool
}

// MARK: - VMConfig

struct VMConfig: Codable, Identifiable, Equatable {
    var id: UUID = UUID()
    var name: String = "Máy ảo mới"
    var notes: String = ""
    var createdAt: Date = Date()

    // Hệ thống
    var architecture: CPUArchitecture = .i386
    var cpuModel: CPUModel = .pentium3
    var cpuCores: Int = 1
    var ramMB: Int = 128
    var executionMode: ExecutionMode = .jit
    var enableFPU: Bool = true
    var enableSSE: Bool = false

    // Lưu trữ
    var iso: MediaFile?
    var diskFileName: String?
    var diskSizeGB: Int = 8
    var bootOrder: [BootDevice] = [.cdrom, .disk, .floppy]

    // Màn hình
    var graphics: GraphicsAdapter = .vbe
    var vramMB: Int = 8
    var resolution: Resolution = .r800x600
    var integerScaling: Bool = false

    // Thiết bị
    var networkMode: NetworkMode = .nat
    var networkCard: NetworkCard = .rtl8139
    var soundCard: SoundCard = .sb16
    var usbTablet: Bool = true

    // Nâng cao
    var biosFileName: String? = nil
    var enableDebugLog: Bool = false
    var jitCacheMB: Int = 32

    // Giới hạn tham khảo cho UI.
    static let ramRange = 4...1024
    static let coreRange = 1...4

    /// Thiếu gì thì không khởi động được.
    var startIssues: [String] {
        var issues: [String] = []
        if !architecture.isImplemented {
            issues.append("Kiến trúc \(architecture.rawValue) chưa được hỗ trợ.")
        }
        if iso == nil && diskFileName == nil {
            issues.append("Chưa có ISO hoặc ổ cứng để khởi động.")
        }
        if let iso = iso, !iso.isBootable, diskFileName == nil {
            issues.append("ISO không có boot record (El Torito) và chưa có ổ cứng.")
        }
        return issues
    }
}
