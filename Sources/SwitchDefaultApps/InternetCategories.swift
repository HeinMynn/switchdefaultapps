import SwiftUI

enum InternetWebProtocol: String, CaseIterable {
    case https
    case http
}

enum InternetCategory: String, CaseIterable, Identifiable {
    case email = "Email"
    case ftp = "FTP"
    case messaging = "Instant Messaging"
    case news = "News"
    case rss = "RSS"
    case web = "Web Browser"

    var id: Self { self }

    func association(webProtocol: InternetWebProtocol) -> Association {
        switch self {
        case .email: .scheme("mailto")
        case .ftp: .scheme("ftp")
        case .messaging: .scheme("im")
        case .news: .scheme("news")
        case .rss: .scheme("rss")
        case .web: .scheme(webProtocol.rawValue)
        }
    }

    var symbol: String {
        switch self {
        case .email: "envelope"
        case .ftp: "folder"
        case .messaging: "bubble.left.and.bubble.right"
        case .news: "newspaper"
        case .rss: "dot.radiowaves.left.and.right"
        case .web: "globe"
        }
    }
}

struct InternetCategories: View {
    @Binding var selection: InternetCategory

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Internet")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
                .padding(12)
            Divider()
            List(InternetCategory.allCases, selection: Binding(
                get: { Optional(selection) },
                set: { if let category = $0 { selection = category } }
            )) { category in
                HStack(spacing: 9) {
                    WorkspaceIcon(symbol: category.symbol, size: 29)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(category.rawValue)
                        Text(category == .web ? "HTTPS · HTTP" : category.association(webProtocol: .https).detail)
                            .font(.caption.monospaced())
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 4)
                .tag(category)
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
        }
        .background(WorkspaceStyle.canvas)
    }
}
