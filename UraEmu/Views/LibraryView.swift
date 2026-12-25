import SwiftUI

struct LibraryView: View {
    @EnvironmentObject private var store: VMStore
    @State private var pendingDelete: VMConfig?

    var body: some View {
        NavigationView {
            Group {
                if store.vms.isEmpty {
                    emptyState
                } else {
                    list
                }
            }
            .navigationTitle("UraEmu")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        store.create()
                    } label: {
                        Image(systemName: "plus")
                    }
                    .accessibilityLabel("Tạo máy ảo")
                }
            }
            Text("Chọn một máy ảo")
                .foregroundColor(.secondary)
        }
        .navigationViewStyle(.stack)
        .alert(item: $pendingDelete) { vm in
            Alert(
                title: Text("Xoá \(vm.name)?"),
                message: Text("Toàn bộ ISO và ổ cứng của máy ảo này sẽ bị xoá."),
                primaryButton: .destructive(Text("Xoá")) { store.delete(vm) },
                secondaryButton: .cancel(Text("Huỷ"))
            )
        }
    }

    private var list: some View {
        List {
            ForEach(store.vms) { vm in
                NavigationLink(destination: VMDetailView(vmID: vm.id)) {
                    VMRow(vm: vm)
                }
                .contextMenu {
                    Button { store.duplicate(vm) } label: {
                        Label("Nhân bản", systemImage: "doc.on.doc")
                    }
                    Button(role: .destructive) { pendingDelete = vm } label: {
                        Label("Xoá", systemImage: "trash")
                    }
                }
            }
            .onDelete { offsets in
                if let i = offsets.first { pendingDelete = store.vms[i] }
            }
        }
        .listStyle(.insetGrouped)
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "desktopcomputer")
                .font(.system(size: 56))
                .foregroundColor(.secondary)
            Text("Chưa có máy ảo nào")
                .font(.title3.bold())
            Text("Tạo máy ảo, nhập file ISO rồi khởi động.")
                .foregroundColor(.secondary)
            Button {
                store.create()
            } label: {
                Label("Tạo máy ảo", systemImage: "plus")
                    .padding(.horizontal, 8)
            }
            .buttonStyle(.borderedProminent)
        }
        .padding()
    }
}

private struct VMRow: View {
    let vm: VMConfig

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: vm.iso != nil ? "opticaldisc" : "desktopcomputer")
                .font(.title2)
                .frame(width: 36)
                .foregroundColor(.accentColor)
            VStack(alignment: .leading, spacing: 2) {
                Text(vm.name).font(.headline)
                Text("\(vm.architecture.rawValue) · \(vm.cpuModel.rawValue) · \(vm.ramMB) MB")
                    .font(.caption)
                    .foregroundColor(.secondary)
                if let iso = vm.iso {
                    Text(iso.displayName)
                        .font(.caption2)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
            }
        }
        .padding(.vertical, 2)
    }
}
