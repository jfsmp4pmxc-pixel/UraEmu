import Foundation

/// Đọc nhanh header ISO9660 để biết nhãn volume và ISO có boot được không (El Torito).
enum ISOInspector {
    struct Info {
        var volumeLabel: String?
        var isISO9660: Bool
        var isBootable: Bool
    }

    private static let sector = 2048

    static func inspect(url: URL) -> Info {
        guard let handle = try? FileHandle(forReadingFrom: url) else {
            return Info(volumeLabel: nil, isISO9660: false, isBootable: false)
        }
        defer { try? handle.close() }

        // Primary Volume Descriptor ở sector 16.
        let pvd = read(handle, sectorIndex: 16)
        guard pvd.count >= sector,
              pvd[0] == 1,
              String(decoding: pvd[1..<6], as: UTF8.self) == "CD001" else {
            return Info(volumeLabel: nil, isISO9660: false, isBootable: false)
        }
        let label = String(decoding: pvd[40..<72], as: UTF8.self)
            .trimmingCharacters(in: .whitespaces)

        // Quét các volume descriptor để tìm Boot Record (type 0).
        var bootable = false
        var index = 16
        while index < 16 + 16 {
            let d = read(handle, sectorIndex: index)
            guard d.count >= 7 else { break }
            let type = d[0]
            let ident = String(decoding: d[1..<6], as: UTF8.self)
            guard ident == "CD001" else { break }
            if type == 0 {
                let spec = String(decoding: d[7..<39], as: UTF8.self)
                if spec.hasPrefix("EL TORITO SPECIFICATION") { bootable = true }
            }
            if type == 255 { break } // Terminator
            index += 1
        }

        return Info(volumeLabel: label.isEmpty ? nil : label,
                    isISO9660: true,
                    isBootable: bootable)
    }

    private static func read(_ handle: FileHandle, sectorIndex: Int) -> Data {
        do {
            try handle.seek(toOffset: UInt64(sectorIndex * sector))
            return try handle.read(upToCount: sector) ?? Data()
        } catch {
            return Data()
        }
    }
}
