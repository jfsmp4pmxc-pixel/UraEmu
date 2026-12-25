import SwiftUI

struct VMSettingsView: View {
    @EnvironmentObject private var store: VMStore
    @Environment(\.presentationMode) private var presentation

    @State private var draft: VMConfig

    init(original: VMConfig) {
        _draft = State(initialValue: original)
    }

    var body: some View {
        NavigationView {
            Form {
                generalSection
                systemSection
                bootOrderSection
                displaySection
                devicesSection
                advancedSection
            }
            .navigationTitle("Cài đặt VM")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Huỷ") { presentation.wrappedValue.dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Lưu") {
                        store.save(draft)
                        presentation.wrappedValue.dismiss()
                    }
                    .disabled(draft.name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
        .navigationViewStyle(.stack)
    }

    // MARK: Sections

    private var generalSection: some View {
        Section(header: Text("Chung")) {
            TextField("Tên máy ảo", text: $draft.name)
            TextField("Ghi chú", text: $draft.notes)
        }
    }

    private var systemSection: some View {
        Section(header: Text("Hệ thống"),
                footer: Text("Chỉ i386 có core chạy được ở thời điểm hiện tại. JIT cần quyền thực thi bộ nhớ động, một số cách cài app có thể không cấp.")) {
            Picker("Kiến trúc", selection: $draft.architecture) {
                ForEach(CPUArchitecture.allCases) { arch in
                    Text(arch.isImplemented ? arch.title : "\(arch.title) — chưa hỗ trợ").tag(arch)
                }
            }
            Picker("Mẫu CPU", selection: $draft.cpuModel) {
                ForEach(CPUModel.allCases) { Text($0.rawValue).tag($0) }
            }
            Stepper("Số nhân: \(draft.cpuCores)", value: $draft.cpuCores, in: VMConfig.coreRange)

            VStack(alignment: .leading) {
                HStack {
                    Text("RAM")
                    Spacer()
                    Text("\(draft.ramMB) MB").foregroundColor(.secondary)
                }
                Slider(value: ramBinding, in: 0...8, step: 1)
                Text("Từ 4 MB đến 1024 MB (nấc theo lũy thừa của 2)")
                    .font(.caption2).foregroundColor(.secondary)
            }

            Picker("Chế độ thực thi", selection: $draft.executionMode) {
                ForEach(ExecutionMode.allCases) { Text($0.title).tag($0) }
            }
            Toggle("FPU (x87)", isOn: $draft.enableFPU)
            Toggle("SSE", isOn: $draft.enableSSE)
        }
    }

    private var bootOrderSection: some View {
        Section(header: Text("Thứ tự khởi động"),
                footer: Text("Kéo để sắp xếp.")) {
            ForEach(draft.bootOrder) { device in
                Label(device.title, systemImage: device.symbol)
            }
            .onMove { from, to in
                draft.bootOrder.move(fromOffsets: from, toOffset: to)
            }
        }
        .environment(\.editMode, .constant(.active))
    }

    private var displaySection: some View {
        Section(header: Text("Màn hình")) {
            Picker("Card đồ hoạ", selection: $draft.graphics) {
                ForEach(GraphicsAdapter.allCases) { Text($0.rawValue).tag($0) }
            }
            Picker("Độ phân giải", selection: $draft.resolution) {
                ForEach(Resolution.allCases) { Text($0.rawValue).tag($0) }
            }
            Picker("VRAM", selection: $draft.vramMB) {
                ForEach([2, 4, 8, 16, 32], id: \.self) { Text("\($0) MB").tag($0) }
            }
            Toggle("Scale nguyên (pixel sắc nét)", isOn: $draft.integerScaling)
        }
    }

    private var devicesSection: some View {
        Section(header: Text("Thiết bị")) {
            Picker("Mạng", selection: $draft.networkMode) {
                ForEach(NetworkMode.allCases) { Text($0.rawValue).tag($0) }
            }
            if draft.networkMode != .none {
                Picker("Card mạng", selection: $draft.networkCard) {
                    ForEach(NetworkCard.allCases) { Text($0.rawValue).tag($0) }
                }
            }
            Picker("Âm thanh", selection: $draft.soundCard) {
                ForEach(SoundCard.allCases) { Text($0.rawValue).tag($0) }
            }
            Toggle("Chuột USB tablet (con trỏ tuyệt đối)", isOn: $draft.usbTablet)
        }
    }

    private var advancedSection: some View {
        Section(header: Text("Nâng cao")) {
            if draft.executionMode == .jit {
                Stepper("JIT cache: \(draft.jitCacheMB) MB",
                        value: $draft.jitCacheMB, in: 8...256, step: 8)
            }
            Toggle("Ghi log debug", isOn: $draft.enableDebugLog)
        }
    }

    // MARK: RAM slider

    /// Slider 0...8 ↔ 4, 8, 16, …, 1024 MB.
    private var ramBinding: Binding<Double> {
        Binding(
            get: {
                let v = Double(max(draft.ramMB, 4))
                return max(0, min(8, (log2(v) - 2).rounded()))
            },
            set: { draft.ramMB = 4 << Int($0) }
        )
    }
}
