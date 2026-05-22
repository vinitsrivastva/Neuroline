import SwiftUI

// MARK: - Memory Capsule Card
// A thought capsule in the memory stream

struct MemoryCapsule: View {
    let thought: Thought
    let linkedCount: Int

    var body: some View {
        HStack(alignment: .top, spacing: NeurolineMemoryOS.Spacing.md) {
            // Memory thread rail with node
            MemoryThreadRail()
            
            // Capsule content
            VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.sm) {
                // Header: type and time
                HStack(spacing: NeurolineMemoryOS.Spacing.sm) {
                    ThoughtTypeChip(type: thought.type)
                    
                    Spacer()
                    
                    Text(timestamp.text)
                        .font(NeurolineMemoryOS.Typography.micro())
                    .foregroundStyle(
                        timestamp.isOverdue
                            ? Color(red: 0.78, green: 0.36, blue: 0.36)
                            : NeurolineMemoryOS.Colors.textTertiary
                    )
                        .textCase(.uppercase)
                        .kerning(0.8)
                }
                
                // Thought preview
                Text(thought.content)
                    .font(NeurolineMemoryOS.Typography.cardTitle())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                    .lineSpacing(3)
                    .lineLimit(3)
                    .multilineTextAlignment(.leading)
                
                // Footer: tags and linked count
                if !thought.tags.isEmpty || linkedCount > 0 {
                    HStack(spacing: NeurolineMemoryOS.Spacing.sm) {
                        if !thought.tags.isEmpty {
                            MemoryTagRow(tags: thought.tags, maxVisible: 2)
                        }
                        
                        Spacer()
                        
                        if linkedCount > 0 {
                            LinkedMemoryIndicator(count: linkedCount)
                        }
                    }
                    .padding(.top, 2)
                }
            }
            .padding(NeurolineMemoryOS.Spacing.lg)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(capsuleCardBackground)
            .overlay(
                RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous)
                    .strokeBorder(ThoughtTypeCardStyle.borderGradient(for: thought.type), lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous))
            .shadow(
                color: ThoughtTypeCardStyle.shadowColor(for: thought.type),
                radius: NeurolineMemoryOS.Elevation.card().1,
                x: 0,
                y: NeurolineMemoryOS.Elevation.card().3
            )
        }
        .padding(.vertical, 4)
    }
    
    private var timestamp: ThoughtScheduleFormatter.TimestampDisplay {
        ThoughtScheduleFormatter.capsuleTimestamp(for: thought)
    }

    private var capsuleCardBackground: some View {
        ZStack {
            RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous)
                .fill(NeurolineMemoryOS.Gradients.glassShimmer)
            RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous)
                .fill(ThoughtTypeCardStyle.typeTint(for: thought.type))
        }
    }
}

// MARK: - Memory Thread Rail
// Vertical rail with node and connecting line

struct MemoryThreadRail: View {
    @State private var pulse: CGFloat = 1.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    
    var body: some View {
        VStack(spacing: 0) {
            // Memory node + expanding ring wave on every row (off when Reduce Motion is on)
            ZStack {
                if !reduceMotion {
                    Circle()
                        .stroke(NeurolineMemoryOS.Colors.neuralViolet.opacity(0.30), lineWidth: 1.5)
                        .frame(width: 18, height: 18)
                        .scaleEffect(pulse)
                        .opacity(max(0, 2.0 - pulse))
                }

                Circle()
                    .fill(NeurolineMemoryOS.Gradients.memoryOrb)
                    .frame(width: 10, height: 10)
                    .shadow(
                        color: NeurolineMemoryOS.Colors.neuralViolet.opacity(0.40),
                        radius: 4,
                        x: 0,
                        y: 0
                    )
            }
            .frame(width: 20, height: 24)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeOut(duration: 1.8).repeatForever(autoreverses: false)) {
                    pulse = 1.8
                }
            }
            
            // Connecting thread
            Rectangle()
                .fill(
                    LinearGradient(
                        colors: [
                            NeurolineMemoryOS.Colors.memoryThread,
                            NeurolineMemoryOS.Colors.memoryThread.opacity(0.3)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: 2)
        }
    }
}

// MARK: - Thought Type Chip

struct ThoughtTypeChip: View {
    let type: ThoughtType

    private var accent: Color { ThoughtTypeCardStyle.accentColor(for: type) }
    
    var body: some View {
        Text(typeLabel)
            .font(NeurolineMemoryOS.Typography.micro())
            .foregroundStyle(accent)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(accent.opacity(type == .reminder ? 0.10 : 0.09))
            .clipShape(Capsule())
    }
    
    private var typeLabel: String {
        switch type {
        case .thought: return "thought"
        case .reflection: return "reflection"
        case .reminder: return "reminder"
        case .idea: return "idea"
        case .decision: return "decision"
        case .intention: return "intention"
        }
    }
}

// MARK: - Memory Tag Row

struct MemoryTagRow: View {
    let tags: [String]
    let maxVisible: Int
    
    var body: some View {
        HStack(spacing: 6) {
            ForEach(visibleTags, id: \.self) { tag in
                Text("#\(tag)")
                    .font(NeurolineMemoryOS.Typography.micro())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
            }
            
            if remainingCount > 0 {
                Text("+\(remainingCount)")
                    .font(NeurolineMemoryOS.Typography.micro())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
            }
        }
    }
    
    private var visibleTags: [String] {
        Array(tags.prefix(maxVisible))
    }
    
    private var remainingCount: Int {
        max(0, tags.count - maxVisible)
    }
}

// MARK: - Linked Memory Indicator

struct LinkedMemoryIndicator: View {
    let count: Int
    
    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "link")
                .font(.neurolineRounded(9, weight: .semibold))
            Text(countText)
                .font(NeurolineMemoryOS.Typography.micro())
        }
        .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(NeurolineMemoryOS.Colors.surfaceTinted)
        .clipShape(Capsule())
    }
    
    private var countText: String {
        count == 1 ? "1 linked" : "\(count) linked"
    }
}

// MARK: - Memory Stream Search Field

struct MemorySearchField: View {
    @Binding var searchText: String
    let onClear: () -> Void
    
    var body: some View {
        HStack(spacing: NeurolineMemoryOS.Spacing.sm) {
            Image(systemName: "magnifyingglass")
                .font(.neurolineRounded(14, weight: .semibold))
                .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
            
            TextField("Search your memories", text: $searchText)
                .font(NeurolineMemoryOS.Typography.body())
                .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            
            if !searchText.isEmpty {
                Button(action: onClear) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.neurolineRounded(15, weight: .semibold))
                        .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary.opacity(0.7))
                }
                .buttonStyle(.plain)
                .transition(.scale.combined(with: .opacity))
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(NeurolineMemoryOS.Colors.surfaceElevated)
        .overlay(
            RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.md, style: .continuous)
                .strokeBorder(NeurolineMemoryOS.Colors.borderSubtle, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.md, style: .continuous))
        .shadow(
            color: NeurolineMemoryOS.Elevation.card().0,
            radius: NeurolineMemoryOS.Elevation.card().1,
            x: NeurolineMemoryOS.Elevation.card().2,
            y: NeurolineMemoryOS.Elevation.card().3
        )
        .animation(NeurolineMemoryOS.Motion.spring, value: searchText.isEmpty)
    }
}

// MARK: - Memory Stream Empty State

struct MemoryStreamEmptyState: View {
    @State private var breathe = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let onImport: (() -> Void)?
    
    var body: some View {
        VStack(spacing: NeurolineMemoryOS.Spacing.xl) {
            // Memory orb
            ZStack {
                // Outer glow rings
                if !reduceMotion {
                    ForEach(0..<2, id: \.self) { index in
                        Circle()
                            .stroke(
                                NeurolineMemoryOS.Colors.neuralViolet.opacity(0.2),
                                lineWidth: 2
                            )
                            .frame(width: 90 + CGFloat(index * 20), height: 90 + CGFloat(index * 20))
                            .scaleEffect(breathe ? 1.08 : 0.95)
                            .opacity(breathe ? 0.3 : 0.6)
                            .animation(
                                .easeInOut(duration: 2.5)
                                .repeatForever(autoreverses: true)
                                .delay(Double(index) * 0.3),
                                value: breathe
                            )
                    }
                }
                
                // Core orb
                Circle()
                    .fill(NeurolineMemoryOS.Gradients.memoryOrb)
                    .frame(width: 70, height: 70)
                    .shadow(
                        color: NeurolineMemoryOS.Elevation.memoryGlow().0,
                        radius: NeurolineMemoryOS.Elevation.memoryGlow().1,
                        x: 0,
                        y: 0
                    )
                    .scaleEffect(breathe ? 1.03 : 1.0)
                    .animation(
                        reduceMotion ? .none : .easeInOut(duration: 2.5).repeatForever(autoreverses: true),
                        value: breathe
                    )
            }
            .frame(height: 140)
            .onAppear {
                if !reduceMotion {
                    breathe = true
                }
            }
            
            // Content
            VStack(spacing: NeurolineMemoryOS.Spacing.md) {
                Text("Your memory starts here")
                    .font(NeurolineMemoryOS.Typography.sectionTitle())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                
                Text("Capture a thought, import old notes, or speak what's on your mind.")
                    .font(NeurolineMemoryOS.Typography.body())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(2)
                
                if let onImport {
                    Button(action: onImport) {
                        HStack(spacing: 6) {
                            Image(systemName: "square.and.arrow.down")
                                .font(.neurolineRounded(12, weight: .semibold))
                            Text("Import old notes")
                                .font(NeurolineMemoryOS.Typography.caption())
                        }
                        .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(NeurolineMemoryOS.Colors.neuralViolet.opacity(0.1))
                        .clipShape(Capsule())
                    }
                    .buttonStyle(MemoryButtonStyle())
                    .padding(.top, NeurolineMemoryOS.Spacing.sm)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(NeurolineMemoryOS.Spacing.xl)
    }
}

// MARK: - Memory Button Style

struct MemoryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1.0)
            .animation(NeurolineMemoryOS.Motion.spring, value: configuration.isPressed)
    }
}

// MARK: - Loading Memory Skeleton

struct LoadingMemorySkeleton: View {
    @State private var shimmer = false
    
    var body: some View {
        HStack(alignment: .top, spacing: NeurolineMemoryOS.Spacing.md) {
            // Node skeleton
            Circle()
                .fill(NeurolineMemoryOS.Colors.borderSubtle)
                .frame(width: 10, height: 10)
                .padding(.top, 8)
            
            // Card skeleton
            VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.sm) {
                HStack {
                    RoundedRectangle(cornerRadius: 10)
                        .fill(NeurolineMemoryOS.Colors.borderSubtle)
                        .frame(width: 70, height: 22)
                    Spacer()
                    RoundedRectangle(cornerRadius: 4)
                        .fill(NeurolineMemoryOS.Colors.borderSubtle)
                        .frame(width: 50, height: 12)
                }
                
                VStack(alignment: .leading, spacing: 6) {
                    RoundedRectangle(cornerRadius: 4)
                        .fill(NeurolineMemoryOS.Colors.borderSubtle)
                        .frame(height: 14)
                    RoundedRectangle(cornerRadius: 4)
                        .fill(NeurolineMemoryOS.Colors.borderSubtle)
                        .frame(width: 180, height: 14)
                }
                
                HStack(spacing: 6) {
                    RoundedRectangle(cornerRadius: 10)
                        .fill(NeurolineMemoryOS.Colors.borderSubtle)
                        .frame(width: 50, height: 16)
                    RoundedRectangle(cornerRadius: 10)
                        .fill(NeurolineMemoryOS.Colors.borderSubtle)
                        .frame(width: 60, height: 16)
                }
            }
            .padding(NeurolineMemoryOS.Spacing.lg)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous)
                        .fill(NeurolineMemoryOS.Gradients.glassShimmer)
                    RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous)
                        .fill(ThoughtTypeCardStyle.typeTint(for: .thought))
                }
            )
            .overlay(
                RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous)
                    .strokeBorder(ThoughtTypeCardStyle.borderGradient(for: .thought), lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous))
        }
        .padding(.vertical, 4)
        .opacity(shimmer ? 0.5 : 1.0)
        .animation(.easeInOut(duration: 1.2).repeatForever(autoreverses: true), value: shimmer)
        .onAppear {
            shimmer = true
        }
    }
}
