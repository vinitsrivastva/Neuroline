import SwiftUI
import SafariServices

enum LegalDocumentType: String, Identifiable {
    case privacyPolicy
    case termsOfService
    case legalAttribution

    var id: String { rawValue }

    var title: String {
        switch self {
        case .privacyPolicy:
            return "Privacy Policy"
        case .termsOfService:
            return "Terms of Service"
        case .legalAttribution:
            return "Legal & Attribution"
        }
    }
}

enum AppLegalLinks {
    static let privacyPolicy = "https://neuroline.app/privacy-policy"
    static let termsOfService = "https://neuroline.app/terms-conditions"
    static let legalAttribution = "https://neuroline.app/legal"

    static func url(for type: LegalDocumentType) -> URL? {
        let raw: String
        switch type {
        case .privacyPolicy:
            raw = privacyPolicy
        case .termsOfService:
            raw = termsOfService
        case .legalAttribution:
            raw = legalAttribution
        }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        guard let url = URL(string: trimmed), let scheme = url.scheme?.lowercased() else { return nil }
        guard scheme == "https" || scheme == "http" else { return nil }
        return url
    }
}

struct SafariView: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> SFSafariViewController {
        let controller = SFSafariViewController(url: url)
        controller.dismissButtonStyle = .close
        return controller
    }

    func updateUIViewController(_ uiViewController: SFSafariViewController, context: Context) {}
}

struct LegalWebViewSheet: View {
    let documentType: LegalDocumentType
    let onClose: () -> Void

    var body: some View {
        NavigationStack {
            Group {
                if let url = AppLegalLinks.url(for: documentType) {
                    SafariView(url: url)
                        .ignoresSafeArea()
                } else {
                    VStack(spacing: NeurolineMemoryOS.Spacing.md) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.neurolineRounded(18, weight: .semibold))
                            .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                        Text("Unable to open this document right now.")
                            .font(NeurolineMemoryOS.Typography.body())
                            .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                            .multilineTextAlignment(.center)
                    }
                    .padding(NeurolineMemoryOS.Spacing.xl)
                }
            }
            .navigationTitle(documentType.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done", action: onClose)
                }
            }
        }
    }
}
