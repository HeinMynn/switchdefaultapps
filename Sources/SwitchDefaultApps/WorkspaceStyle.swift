import AppKit
import SwiftUI

enum WorkspaceStyle {
    static let accent = Color(nsColor: NSColor(name: nil) { appearance in
        if appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua {
            return NSColor(srgbRed: 0.33, green: 0.79, blue: 0.74, alpha: 1)
        }
        return NSColor(srgbRed: 0.04, green: 0.41, blue: 0.38, alpha: 1)
    })
    static let onAccent = Color(nsColor: NSColor(name: nil) { appearance in
        if appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua {
            return NSColor(srgbRed: 0.03, green: 0.17, blue: 0.16, alpha: 1)
        }
        return .white
    })
    static let canvas = Color(nsColor: .windowBackgroundColor)
    static let surface = Color(nsColor: .controlBackgroundColor)
    static let border = Color(nsColor: .separatorColor).opacity(0.48)
}

struct WorkspaceIcon: View {
    let symbol: String
    let size: CGFloat

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.43, weight: .medium))
            .foregroundStyle(WorkspaceStyle.accent)
            .frame(width: size, height: size)
            .background(WorkspaceStyle.accent.opacity(0.10), in: RoundedRectangle(cornerRadius: size * 0.27))
            .accessibilityHidden(true)
    }
}

extension View {
    func workspaceCard(selected: Bool = false) -> some View {
        background(WorkspaceStyle.surface, in: RoundedRectangle(cornerRadius: 10))
            .overlay {
                RoundedRectangle(cornerRadius: 10)
                    .strokeBorder(selected ? WorkspaceStyle.accent : WorkspaceStyle.border)
                    .allowsHitTesting(false)
            }
    }
}

extension Association {
    var symbol: String {
        switch self {
        case .scheme("https"), .scheme("http"): "globe"
        case .scheme("mailto"): "envelope"
        case .scheme: "link"
        case .contentType: "doc"
        }
    }
}
