import SwiftUI

struct TargetCard: View {
    let item: FolderItem
    let mode: RouteMode
    let active: Bool

    var body: some View {
        if #available(macOS 26.0, *) {
            label.glassEffect(.regular, in: shape)
        } else {
            label.background(.regularMaterial, in: shape)
        }
    }

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: 18) }

    private var label: some View {
        HStack(spacing: 11) {
            Image(systemName: active ? "checkmark.circle.fill" : "folder.fill")
                .font(.title2)
                .foregroundStyle(item.status == .available ? Color.accentColor : Color.secondary)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 3) {
                Text(item.displayName).font(.headline).lineLimit(1)
                Text(item.record.lastKnownPath ?? "路径未知")
                    .font(.caption).foregroundStyle(.secondary)
                    .lineLimit(1).truncationMode(.middle)
            }
            Spacer(minLength: 0)
            Text(item.status == .available ? mode.rawValue + "到" : item.status.rawValue)
                .font(.caption.bold()).fixedSize()
        }
        .padding(.horizontal, 14)
        .frame(width: 310, height: 64)
        .background(active ? Color.accentColor.opacity(0.18) : .clear, in: shape)
        .overlay(shape.strokeBorder(active ? Color.accentColor : .clear, lineWidth: 2))
    }
}
