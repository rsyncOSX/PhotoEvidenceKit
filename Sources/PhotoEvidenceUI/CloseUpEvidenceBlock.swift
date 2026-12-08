import SwiftUI
import PhotoEvidenceContracts

/// Badge shown in the card header beside Current/Reference.
struct CloseUpEvidenceBadge: View {
    let evidence: CloseUpFrameEvidence

    var body: some View {
        if let badge = evidence.badge {
            Text(verbatim: badge)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(color)
                .lineLimit(1)
                .help(badge)
        }
    }

    private var color: Color {
        switch evidence.badgeTone {
        case .recommended: .green
        case .secondary: .blue
        case .manual: .orange
        case .neutral: .secondary
        }
    }
}

/// Compact host-owned measurement rows, provenance and explanation.
struct CloseUpEvidenceBlock: View {
    let evidence: CloseUpFrameEvidence

    var body: some View {
        if !evidence.lines.isEmpty || evidence.provenance != nil || !evidence.explanation.isEmpty {
            VStack(alignment: .leading, spacing: 3) {
                ForEach(evidence.lines) { line in
                    HStack(spacing: 4) {
                        Text(verbatim: line.title).foregroundStyle(.secondary)
                        Spacer(minLength: 6)
                        if let symbol = line.state.symbolName {
                            Image(systemName: symbol).foregroundStyle(.secondary).imageScale(.small)
                        }
                        Text(verbatim: line.displayText)
                            .monospacedDigit()
                            .foregroundStyle(line.state == .available ? .primary : .secondary)
                            .lineLimit(1)
                    }
                    .help(line.help.isEmpty ? line.displayText : line.help)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(line.title): \(line.displayText)")
                    .accessibilityHint(line.help)
                }
                if let provenance = evidence.provenance {
                    Label {
                        Text(verbatim: provenance).lineLimit(1)
                    } icon: {
                        Image(systemName: "info.circle")
                    }
                    .foregroundStyle(.secondary)
                    .help(evidence.provenanceHelp.isEmpty ? provenance : evidence.provenanceHelp)
                    .accessibilityHint(evidence.provenanceHelp)
                }
                if !evidence.explanation.isEmpty {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Why").fontWeight(.semibold)
                        ForEach(Array(evidence.explanation.enumerated()), id: \.offset) { _, sentence in
                            Text(verbatim: sentence).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(.top, 2)
                    .accessibilityElement(children: .combine)
                }
            }
            .font(.caption2)
            .padding(6)
            .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 6))
        }
    }
}
