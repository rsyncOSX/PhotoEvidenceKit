import PhotoEvidenceContracts
import Testing

@Suite("Close-up evidence lines")
struct CloseUpEvidenceTests {
    @Test func availableLineJoinsValueAndDetail() {
        #expect(CloseUpEvidenceLine(title: "Sharpness", value: "85%", detail: "AF area").displayText == "85% · AF area")
        #expect(CloseUpEvidenceLine(title: "Sharpness", value: "85%").displayText == "85%")
        #expect(CloseUpEvidenceLine(title: "AF point", detail: "Not recorded").displayText == "Not recorded")
        #expect(CloseUpEvidenceLine(title: "Empty").displayText == "—")
    }

    @Test func unavailableLineShowsReasonNotValue() {
        let line = CloseUpEvidenceLine(title: "Sharpness", value: "85%", detail: "Frames are from different bursts",
                                       state: .withheld)
        #expect(line.displayText == "Frames are from different bursts")
        #expect(line.state.symbolName == "eye.slash")
    }

    @Test(arguments: [
        (CloseUpEvidenceState.missing, "Not available"), (.loading, "Measuring…"),
        (.failed, "Measurement failed"), (.stale, "Out of date"), (.withheld, "Not comparable")
    ])
    func unavailableLineWithoutReasonHasFallback(state: CloseUpEvidenceState, text: String) {
        let line = CloseUpEvidenceLine(title: "Value", value: "1", state: state)
        #expect(line.displayText == text)
        #expect(line.state.symbolName != nil)
    }

    @Test func availableStateHasNoSymbol() {
        #expect(CloseUpEvidenceState.available.symbolName == nil)
    }

    @Test func collapsedSummaryPrefersHostText() {
        let line = CloseUpEvidenceLine(title: "Sharpness", value: "85%", detail: "outline")
        #expect(CloseUpFrameEvidence(lines: [line], summary: "85% · #2 of 3").collapsedSummary == "85% · #2 of 3")
        #expect(CloseUpFrameEvidence(lines: [line]).collapsedSummary == "85% · outline")
        #expect(CloseUpFrameEvidence(badge: "Your pick").collapsedSummary.isEmpty)
    }

    @Test func badgeAloneHasNothingToUnfold() {
        #expect(!CloseUpFrameEvidence(badge: "Your pick").hasDetails)
        #expect(CloseUpFrameEvidence(explanation: ["Sharpest frame."]).hasDetails)
    }
}
