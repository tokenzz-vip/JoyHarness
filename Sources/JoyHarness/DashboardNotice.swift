import SwiftUI

struct DashboardNotice: Identifiable {
    enum Level: String {
        case success, information, warning, error

        var title: String {
            switch self {
            case .success: "操作完成"
            case .information: "提示"
            case .warning: "需要处理"
            case .error: "操作失败"
            }
        }

        var autoDismissAfter: TimeInterval? {
            switch self {
            case .success: 3
            case .information: 5
            case .warning, .error: nil
            }
        }

        var symbol: String {
            switch self {
            case .success: "checkmark.circle"
            case .information: "info.circle"
            case .warning: "exclamationmark.triangle"
            case .error: "xmark.octagon"
            }
        }

        func tint(in palette: AppColorPalette) -> Color {
            switch self {
            case .success: SettingsStyle.Status.success
            case .information: palette.selectionTint
            case .warning: SettingsStyle.Status.warning
            case .error: SettingsStyle.Status.error
            }
        }
    }

    enum Issue: Equatable {
        case configurationSave, login, export, importFile, recovery, clipboard
        case profileLimit, lastProfile, duplicateHarness(String)
        case macroLimit, macroName(UUID), macroSteps(UUID)
        case phraseDeletion(UUID), phraseUndo(UUID)
    }

    let id = UUID()
    let level: Level
    let detail: String
    let issue: Issue?
    let resolvedWhen: (@MainActor (DashboardModel) -> Bool)?
}

struct DashboardNoticeView: View {
    @Environment(\.appColorMode) private var colorMode
    let notice: DashboardNotice
    var inline = false
    let dismiss: () -> Void

    var body: some View {
        let message = inline
            ? AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 8))
            : AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
        HStack(alignment: inline ? .center : .top, spacing: 10) {
            Image(systemName: notice.level.symbol)
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(notice.level.tint(in: colorMode.palette))
                .frame(width: 20)
                .padding(.top, inline ? 0 : 2)
                .accessibilityHidden(true)
            message {
                Text(notice.level.title)
                    .font(.system(size: 13, weight: .semibold))
                    .fixedSize()
                    .accessibilityAddTraits(.isHeader)
                Text(notice.detail)
                    .font(SettingsStyle.Typography.body)
                    .foregroundStyle(SettingsStyle.secondaryLabel)
                    .textSelection(.enabled)
                    .lineLimit(4)
                    .help(notice.detail)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Button(action: dismiss) {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 26, height: 24)
                    .contentShape(Rectangle())
            }
            .buttonStyle(SettingsInlineButtonStyle())
            .help("关闭提示")
            .accessibilityLabel("关闭\(notice.level.title)")
        }
        .padding(.leading, 14)
        .padding(.trailing, 8)
        .padding(.vertical, inline ? 6 : 10)
        .frame(maxWidth: inline ? .infinity : 420)
        .background(SettingsStyle.panelBackground, in: RoundedRectangle(cornerRadius: 12))
        .overlay {
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(SettingsStyle.workspaceDivider)
                .allowsHitTesting(false)
        }
        .shadow(color: .black.opacity(inline ? 0 : 0.10), radius: 6, y: 2)
        .accessibilityElement(children: .contain)
    }
}
