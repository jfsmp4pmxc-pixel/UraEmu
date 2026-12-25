import SwiftUI
import UniformTypeIdentifiers

/// Màn hình chạy VM: framebuffer, thanh điều khiển, bàn phím, log.
struct RunView: View {
    @EnvironmentObject private var store: VMStore
    @Environment(\.presentationMode) private var presentation

    let config: VMConfig

    @State private var session: VMSession?
    @State private var keyboardVisible = false
    @State private var showLog = false
    @State private var showCDPicker = false
    @State private var ctrlHeld = false
    @State private var altHeld = false
    @State private var shiftHeld = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if let session = session {
                RunContent(session: session,
                           config: config,
                           keyboardVisible: $keyboardVisible,
                           showLog: $showLog,
                           showCDPicker: $showCDPicker,
                           ctrlHeld: $ctrlHeld,
                           altHeld: $altHeld,
                           shiftHeld: $shiftHeld,
                           onClose: close,
                           onCD: changeCD)
            } else {
                ProgressView().tint(.white)
            }
        }
        .statusBar(hidden: true)
        .onAppear {
            guard session == nil else { return }
            let s = VMSession(config: config,
                              isoURL: store.isoURL(for: config),
                              diskURL: store.diskURL(for: config))
            session = s
            s.start()
        }
    }

    private func close() {
        session?.stop()
        presentation.wrappedValue.dismiss()
    }

    private func changeCD(_ result: Result<[URL], Error>) {
        guard case .success(let urls) = result, let url = urls.first else { return }
        let didAccess = url.startAccessingSecurityScopedResource()
        defer { if didAccess { url.stopAccessingSecurityScopedResource() } }
        // Core sẽ tự mở file; tạm thời chỉ báo URL (core cần giữ security scope khi mở).
        session?.changeCD(url: url)
    }
}

private struct RunContent: View {
    @ObservedObject var session: VMSession
    let config: VMConfig
    @Binding var keyboardVisible: Bool
    @Binding var showLog: Bool
    @Binding var showCDPicker: Bool
    @Binding var ctrlHeld: Bool
    @Binding var altHeld: Bool
    @Binding var shiftHeld: Bool
    let onClose: () -> Void
    let onCD: (Result<[URL], Error>) -> Void

    @State private var lastDrag: CGSize = .zero
    @State private var confirmClose = false

    var body: some View {
        VStack(spacing: 0) {
            topBar
            ZStack {
                FramebufferView(frame: session.frame,
                                integerScaling: config.integerScaling,
                                keyboardVisible: keyboardVisible,
                                onKey: { session.key($0, pressed: $1) })
                    .gesture(pointerGesture)
                if session.state == .paused {
                    Text("TẠM DỪNG")
                        .font(.headline)
                        .padding(10)
                        .background(Color.black.opacity(0.6))
                        .foregroundColor(.white)
                        .cornerRadius(8)
                }
            }
            if keyboardVisible { keyBar }
        }
        .sheet(isPresented: $showLog) { LogSheet(lines: session.logLines) }
        .fileImporter(isPresented: $showCDPicker,
                      allowedContentTypes: [UTType(filenameExtension: "iso") ?? .data, .data],
                      allowsMultipleSelection: false,
                      onCompletion: onCD)
        .confirmationDialog("Tắt máy ảo?", isPresented: $confirmClose, titleVisibility: .visible) {
            Button("Tắt máy", role: .destructive, action: onClose)
            Button("Tiếp tục", role: .cancel) {}
        }
    }

    // MARK: Thanh điều khiển

    private var topBar: some View {
        HStack(spacing: 18) {
            Button { confirmClose = true } label: { Image(systemName: "xmark") }
                .accessibilityLabel("Tắt máy ảo")

            Text(config.name).font(.subheadline).lineLimit(1)
            Text(session.state.title).font(.caption).foregroundColor(.gray)

            Spacer()

            Button {
                session.state == .paused ? session.resume() : session.pause()
            } label: {
                Image(systemName: session.state == .paused ? "play.fill" : "pause.fill")
            }
            .accessibilityLabel(session.state == .paused ? "Tiếp tục" : "Tạm dừng")

            Button { session.reset() } label: { Image(systemName: "arrow.counterclockwise") }
                .accessibilityLabel("Reset")

            Menu {
                Button { showCDPicker = true } label: { Label("Đổi CD…", systemImage: "opticaldisc") }
                Button { session.changeCD(url: nil) } label: { Label("Rút CD", systemImage: "eject") }
                Button { showLog = true } label: { Label("Xem log", systemImage: "text.alignleft") }
            } label: {
                Image(systemName: "ellipsis.circle")
            }

            Button { keyboardVisible.toggle() } label: {
                Image(systemName: keyboardVisible ? "keyboard.chevron.compact.down" : "keyboard")
            }
            .accessibilityLabel("Bàn phím")
        }
        .font(.title3)
        .foregroundColor(.white)
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(Color(white: 0.12))
    }

    // MARK: Thanh phím đặc biệt

    private var keyBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                keyButton("Esc") { tap(Scancodes.esc) }
                keyButton("Tab") { tap(Scancodes.tab) }
                modifier("Ctrl", Scancodes.ctrl, $ctrlHeld)
                modifier("Alt", Scancodes.alt, $altHeld)
                modifier("Shift", Scancodes.shift, $shiftHeld)
                keyButton("↑") { tap(Scancodes.up) }
                keyButton("↓") { tap(Scancodes.down) }
                keyButton("←") { tap(Scancodes.left) }
                keyButton("→") { tap(Scancodes.right) }
                ForEach(1...12, id: \.self) { n in
                    keyButton("F\(n)") { tap(Scancodes.function(n)) }
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
        }
        .background(Color(white: 0.12))
    }

    private func keyButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.footnote.weight(.semibold))
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Color(white: 0.28))
                .foregroundColor(.white)
                .cornerRadius(6)
        }
    }

    private func modifier(_ title: String, _ code: UInt8, _ held: Binding<Bool>) -> some View {
        Button {
            held.wrappedValue.toggle()
            session.key(code, pressed: held.wrappedValue)
        } label: {
            Text(title)
                .font(.footnote.weight(.semibold))
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(held.wrappedValue ? Color.accentColor : Color(white: 0.28))
                .foregroundColor(.white)
                .cornerRadius(6)
        }
    }

    private func tap(_ code: UInt8) {
        session.key(code, pressed: true)
        session.key(code, pressed: false)
    }

    // MARK: Chuột (touchpad)

    private var pointerGesture: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                let dx = Int(value.translation.width - lastDrag.width)
                let dy = Int(value.translation.height - lastDrag.height)
                lastDrag = value.translation
                if dx != 0 || dy != 0 { session.mouse(dx: dx, dy: dy, buttons: 0) }
            }
            .onEnded { value in
                // Chạm ngắn gần như không di chuyển = click trái.
                if abs(value.translation.width) < 4, abs(value.translation.height) < 4 {
                    session.mouse(dx: 0, dy: 0, buttons: 1)
                    session.mouse(dx: 0, dy: 0, buttons: 0)
                }
                lastDrag = .zero
            }
    }
}

private struct LogSheet: View {
    let lines: [String]
    @Environment(\.presentationMode) private var presentation

    var body: some View {
        NavigationView {
            ScrollView {
                Text(lines.isEmpty ? "(chưa có log)" : lines.joined(separator: "\n"))
                    .font(.system(.footnote, design: .monospaced))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
                    .textSelection(.enabled)
            }
            .navigationTitle("Log")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Xong") { presentation.wrappedValue.dismiss() }
                }
            }
        }
    }
}
