import SwiftUI
import UniformTypeIdentifiers

struct VMDetailView: View {
    @EnvironmentObject private var store: VMStore
    let vmID: UUID

    @State private var showISOPicker = false
    @State private var showSettings = false
    @State private var running: VMConfig?
    @State private var importing = false
    @State private var errorMessage: String?

    private var vm: VMConfig? { store.vms.first { $0.id == vmID } }

    var body: some View {
        Group {
            if let vm = vm {
                content(vm)
            } else {
                Text("Máy ảo không còn tồn tại.").foregroundColor(.secondary)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder
    private func content(_ vm: VMConfig) -> some View {
        List {
            header(vm)
            bootSection(vm)
            storageSection(vm)
            summarySection(vm)
        }
        .listStyle(.insetGrouped)
        .navigationTitle(vm.name)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button { showSettings = true } label: {
                    Image(systemName: "gearshape")
                }
                .accessibilityLabel("Cài đặt máy ảo")
            }
        }
        .sheet(isPresented: $showSettings) {
            VMSettingsView(original: vm)
                .environmentObject(store)
        }
        .fullScreenCover(item: $running) { cfg in
            RunView(config: cfg)
                .environmentObject(store)
        }
        .fileImporter(isPresented: $showISOPicker,
                      allowedContentTypes: Self.isoTypes,
                      allowsMultipleSelection: false) { result in
            handleISO(result, vm: vm)
        }
        .alert("Lỗi", isPresented: Binding(get: { errorMessage != nil },
                                           set: { if !$0 { errorMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    // MARK: Sections

    private func header(_ vm: VMConfig) -> some View {
        Section {
            VStack(spacing: 12) {
                Image(systemName: "desktopcomputer")
                    .font(.system(size: 44))
                    .foregroundColor(.accentColor)
                Text(vm.name).font(.title2.bold())

                let issues = vm.startIssues
                Button {
                    running = vm
                } label: {
                    Label("Khởi động", systemImage: "play.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .disabled(!issues.isEmpty)

                ForEach(issues, id: \.self) { issue in
                    Label(issue, systemImage: "exclamationmark.triangle.fill")
                        .font(.footnote)
                        .foregroundColor(.orange)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(.vertical, 6)
        }
    }

    private func bootSection(_ vm: VMConfig) -> some View {
        Section(header: Text("Đĩa CD / ISO"),
                footer: Text("ISO được sao chép vào bộ nhớ của app. Có thể nhập từ Files, iCloud Drive hoặc thư mục UraEmu trong Files.")) {
            if let iso = vm.iso {
                HStack(spacing: 12) {
                    Image(systemName: "opticaldisc").font(.title2)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(iso.displayName).lineLimit(1)
                        Text(bytes(iso.sizeBytes) + (iso.volumeLabel.map { " · \($0)" } ?? ""))
                            .font(.caption).foregroundColor(.secondary)
                    }
                    Spacer()
                    Label(iso.isBootable ? "Boot được" : "Không boot",
                          systemImage: iso.isBootable ? "checkmark.seal.fill" : "xmark.seal.fill")
                        .labelStyle(.iconOnly)
                        .foregroundColor(iso.isBootable ? .green : .orange)
                }
                Button("Đổi ISO…") { showISOPicker = true }
                Button("Rút đĩa", role: .destructive) {
                    _ = store.ejectISO(from: vm)
                }
            } else {
                Button {
                    showISOPicker = true
                } label: {
                    if importing {
                        HStack { ProgressView(); Text("Đang nhập ISO…") }
                    } else {
                        Label("Nhập file ISO…", systemImage: "square.and.arrow.down")
                    }
                }
                .disabled(importing)
            }
        }
    }

    private func storageSection(_ vm: VMConfig) -> some View {
        Section(header: Text("Ổ cứng ảo")) {
            if let url = store.diskURL(for: vm) {
                HStack {
                    Image(systemName: "internaldrive").font(.title2)
                    VStack(alignment: .leading) {
                        Text("disk.img")
                        Text("\(vm.diskSizeGB) GB · raw (sparse)")
                            .font(.caption).foregroundColor(.secondary)
                    }
                    Spacer()
                    Text(bytes(allocatedSize(url)))
                        .font(.caption).foregroundColor(.secondary)
                }
                Button("Xoá ổ cứng", role: .destructive) {
                    _ = store.removeDisk(from: vm)
                }
            } else {
                Menu {
                    ForEach([2, 4, 8, 16, 32, 64], id: \.self) { gb in
                        Button("\(gb) GB") { createDisk(vm, gb: gb) }
                    }
                } label: {
                    Label("Tạo ổ cứng…", systemImage: "plus.circle")
                }
            }
        }
    }

    private func summarySection(_ vm: VMConfig) -> some View {
        Section(header: Text("Cấu hình")) {
            row("Kiến trúc", vm.architecture.title)
            row("CPU", "\(vm.cpuModel.rawValue) × \(vm.cpuCores)")
            row("RAM", "\(vm.ramMB) MB")
            row("Thực thi", vm.executionMode == .jit ? "JIT" : "Interpreter")
            row("Màn hình", "\(vm.graphics.rawValue) · \(vm.resolution.rawValue)")
            row("Mạng", vm.networkMode == .none ? "Tắt" : "\(vm.networkMode.rawValue) · \(vm.networkCard.rawValue)")
            row("Âm thanh", vm.soundCard.rawValue)
            row("Thứ tự boot", vm.bootOrder.map { $0.title }.joined(separator: " → "))
        }
    }

    private func row(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(value).foregroundColor(.secondary).multilineTextAlignment(.trailing)
        }
    }

    // MARK: Actions

    private static var isoTypes: [UTType] {
        var types: [UTType] = []
        if let iso = UTType(filenameExtension: "iso") { types.append(iso) }
        if let img = UTType(filenameExtension: "img") { types.append(img) }
        types.append(.data)
        return types
    }

    private func handleISO(_ result: Result<[URL], Error>, vm: VMConfig) {
        switch result {
        case .failure(let error):
            errorMessage = error.localizedDescription
        case .success(let urls):
            guard let url = urls.first else { return }
            importing = true
            Task {
                do {
                    _ = try await store.importISO(from: url, into: vm)
                } catch {
                    errorMessage = error.localizedDescription
                }
                importing = false
            }
        }
    }

    private func createDisk(_ vm: VMConfig, gb: Int) {
        var cfg = vm
        cfg.diskSizeGB = gb
        do {
            _ = try store.createDisk(for: cfg)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func bytes(_ n: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: n, countStyle: .file)
    }

    /// Dung lượng thực tế đang chiếm (file sparse).
    private func allocatedSize(_ url: URL) -> Int64 {
        let v = try? url.resourceValues(forKeys: [.totalFileAllocatedSizeKey])
        return Int64(v?.totalFileAllocatedSize ?? 0)
    }
}
