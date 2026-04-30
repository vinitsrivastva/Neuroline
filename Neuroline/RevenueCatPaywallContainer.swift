import SwiftUI
#if canImport(RevenueCatUI)
import RevenueCatUI
#endif

struct RevenueCatPaywallContainer: View {
    var onDismiss: () -> Void

    var body: some View {
        #if canImport(RevenueCatUI)
        NavigationStack {
            PaywallView()
                .navigationTitle("Neuroline Pro")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Done", action: onDismiss)
                    }
                }
        }
        #else
        VStack(spacing: 16) {
            Text("RevenueCat Paywall unavailable")
                .font(NeurolineMemoryOS.Typography.sectionTitle())
            Text("Install RevenueCatUI via Swift Package Manager to present the paywall.")
                .font(NeurolineMemoryOS.Typography.body())
                .multilineTextAlignment(.center)
                .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
            Button("Done", action: onDismiss)
                .font(NeurolineMemoryOS.Typography.bodyMedium())
        }
        .padding(24)
        #endif
    }
}
