# Changelog

## Unreleased

- Put the crop first on Close-up cards, edge to edge, with the overview as an inset.
  Scoring and region controls fold away and remember their state; reference, show-image
  and reset-view actions move to a menu; scale and linking move to the panel header.
- Add an optional `CloseUpFrameEvidence.summary` shown while scoring is folded.
- Add an optional host evidence slot to Close-up cards: `CloseUpFrameEvidence`
  (badge, measurement lines with available/missing/loading/failed/stale/withheld
  states, provenance and explanation) passed through `CloseUpPanel(evidence:)`.
  The default is empty, so existing hosts are unchanged.
- Add per-frame render-source/settings revisions and result-identity validation.
- Map canonical saved regions through developed crop/straightening transforms.
- Refresh pinned-reference metadata without adding it to host selection.

- Extract manual Close-ups into independent Contracts, Engine and UI products.
- Add retained reference pinning/replacement, relative linked pan/zoom and resets.
- Add source-revision-bound region storage and visible persistence retry.
- Include a public-API-only synthetic demo and standalone tests.
