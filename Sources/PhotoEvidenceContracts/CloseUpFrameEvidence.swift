import Foundation

/// Whether a host-supplied measurement can be shown, and if not, why.
public enum CloseUpEvidenceState: String, Equatable, Sendable {
    case available
    /// Never measured, or the input (for example AF metadata) does not exist.
    case missing
    /// The host is still producing the value.
    case loading
    case failed
    /// The value was produced under settings or a file revision that no longer apply.
    case stale
    /// The value exists but cannot be compared with the other frames shown.
    case withheld

    /// SF Symbol for non-available states; nil when the value is shown as is.
    public var symbolName: String? {
        switch self {
        case .available: nil
        case .missing: "minus.circle"
        case .loading: "hourglass"
        case .failed: "exclamationmark.triangle"
        case .stale: "clock.arrow.circlepath"
        case .withheld: "eye.slash"
        }
    }
}

/// One host-owned measurement row on a Close-up card. PhotoEvidenceKit only
/// formats and displays it; it never computes, ranks or rates.
public struct CloseUpEvidenceLine: Identifiable, Equatable, Sendable {
    public var id: String { title }
    public let title: String
    /// Short value, for example "85%". Ignored unless the state is available.
    public let value: String
    /// Short qualifier after the value, or the reason when not available.
    public let detail: String
    public let state: CloseUpEvidenceState
    /// Source and region details, shown as help text.
    public let help: String

    public init(title: String, value: String = "", detail: String = "",
                state: CloseUpEvidenceState = .available, help: String = "") {
        self.title = title
        self.value = value
        self.detail = detail
        self.state = state
        self.help = help
    }

    /// The single line shown beside the title.
    public var displayText: String {
        guard state == .available else {
            return detail.isEmpty ? state.fallbackText : detail
        }
        switch (value.isEmpty, detail.isEmpty) {
        case (false, false): return "\(value) · \(detail)"
        case (false, true): return value
        case (true, false): return detail
        case (true, true): return "—"
        }
    }
}

private extension CloseUpEvidenceState {
    var fallbackText: String {
        switch self {
        case .available: "—"
        case .missing: "Not available"
        case .loading: "Measuring…"
        case .failed: "Measurement failed"
        case .stale: "Out of date"
        case .withheld: "Not comparable"
        }
    }
}

/// Host-owned evidence for one Close-up card: a badge, a few measurement rows,
/// a provenance line and optional explanation lines.
public struct CloseUpFrameEvidence: Equatable, Sendable {
    public enum BadgeTone: String, Equatable, Sendable {
        case recommended, secondary, manual, neutral
    }

    public let badge: String?
    public let badgeTone: BadgeTone
    public let lines: [CloseUpEvidenceLine]
    /// One short line naming where the values come from.
    public let provenance: String?
    public let provenanceHelp: String
    /// Short sentences explaining a recommendation; empty hides the block.
    public let explanation: [String]
    /// Short text shown while the measurements are folded away, for example
    /// "100% · #1 of 2". Nil shows the first measurement line instead.
    public let summary: String?

    /// Whether there is anything to unfold besides the badge.
    public var hasDetails: Bool { !lines.isEmpty || provenance != nil || !explanation.isEmpty }
    public var collapsedSummary: String { summary ?? lines.first?.displayText ?? "" }

    public init(badge: String? = nil, badgeTone: BadgeTone = .neutral, lines: [CloseUpEvidenceLine] = [],
                provenance: String? = nil, provenanceHelp: String = "", explanation: [String] = [],
                summary: String? = nil) {
        self.badge = badge
        self.badgeTone = badgeTone
        self.lines = lines
        self.provenance = provenance
        self.provenanceHelp = provenanceHelp
        self.explanation = explanation
        self.summary = summary
    }
}
