import Combine
import SwiftUI
import UIKit

struct MemoryToast: Identifiable, Equatable {
    enum Kind: Equatable {
        case success
        case error
    }

    let id = UUID()
    let message: String
    let kind: Kind
}

@MainActor
final class MemoryToastCenter: ObservableObject {
    static let shared = MemoryToastCenter()

    @Published private(set) var toast: MemoryToast?

    private var dismissTask: Task<Void, Never>?

    func showSuccess(_ message: String = "Saved to memory.") {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        show(MemoryToast(message: message, kind: .success))
    }

    func showError(_ message: String) {
        UINotificationFeedbackGenerator().notificationOccurred(.warning)
        show(MemoryToast(message: message, kind: .error))
    }

    func dismiss() {
        dismissTask?.cancel()
        dismissTask = nil
        withAnimation(.easeOut(duration: 0.22)) {
            toast = nil
        }
    }

    private func show(_ toast: MemoryToast) {
        dismissTask?.cancel()
        withAnimation(.spring(response: 0.42, dampingFraction: 0.86)) {
            self.toast = toast
        }
        dismissTask = Task {
            try? await Task.sleep(nanoseconds: 2_800_000_000)
            guard !Task.isCancelled else { return }
            if self.toast?.id == toast.id {
                dismiss()
            }
        }
    }
}

struct MemoryToastOverlay: View {
    @ObservedObject private var center = MemoryToastCenter.shared

    var body: some View {
        VStack {
            if let toast = center.toast {
                toastBanner(toast)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
        .padding(.top, 12)
        .animation(.spring(response: 0.42, dampingFraction: 0.86), value: center.toast)
        .allowsHitTesting(false)
        .accessibilityElement(children: .combine)
    }

    private func toastBanner(_ toast: MemoryToast) -> some View {
        HStack(spacing: NeurolineMemoryOS.Spacing.sm) {
            ZStack {
                Circle()
                    .fill(
                        toast.kind == .success
                            ? NeurolineMemoryOS.Colors.neuralViolet.opacity(0.14)
                            : Color.orange.opacity(0.14)
                    )
                    .frame(width: 34, height: 34)
                Image(systemName: toast.kind == .success ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                    .font(.neurolineRounded(16, weight: .semibold))
                    .foregroundStyle(toast.kind == .success ? NeurolineMemoryOS.Colors.neuralViolet : Color.orange)
            }
            Text(toast.message)
                .font(NeurolineMemoryOS.Typography.bodyMedium())
                .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, NeurolineMemoryOS.Spacing.lg)
        .padding(.vertical, NeurolineMemoryOS.Spacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.lg, style: .continuous)
                .fill(NeurolineMemoryOS.Colors.surfaceElevated.opacity(0.98))
                .shadow(color: .black.opacity(0.08), radius: 20, x: 0, y: 8)
        )
        .overlay(
            RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.lg, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: toast.kind == .success
                            ? [
                                NeurolineMemoryOS.Colors.neuralViolet.opacity(0.45),
                                NeurolineMemoryOS.Colors.memoryBlue.opacity(0.25)
                            ]
                            : [Color.orange.opacity(0.4), NeurolineMemoryOS.Colors.border],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
        )
    }
}

extension View {
    func memoryToastOverlay() -> some View {
        overlay(alignment: .top) {
            MemoryToastOverlay()
        }
    }
}
