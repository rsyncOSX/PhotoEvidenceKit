import SwiftUI
import PhotoEvidenceContracts
import PhotoEvidenceEngine

/// Embeddable comparison panel. Host owns files, selection, image access and
/// durable decisions. No inference or rating changes are initiated by this view.
@MainActor public struct CloseUpPanel: View {
    private let frames: [CloseUpFrame]
    private let currentFrameID: URL?
    private let renderSources: [URL: CloseUpRenderSource]
    private let afPoints: [URL: CloseUpAFPointAvailability]
    private let evidence: [URL: CloseUpFrameEvidence]
    private let model: CloseUpModel
    private let renderer: any CloseUpRendering
    private let onActivate: ((CloseUpFrame) -> Void)?
    private let onUseAFPoint: ((CloseUpFrame) -> Void)?
    private let onClose: () -> Void

    public init(frames: [CloseUpFrame], currentFrameID: URL? = nil, model: CloseUpModel,
                renderer: any CloseUpRendering, renderSources: [URL: CloseUpRenderSource] = [:],
                afPoints: [URL: CloseUpAFPointAvailability] = [:],
                evidence: [URL: CloseUpFrameEvidence] = [:],
                onActivate: ((CloseUpFrame) -> Void)? = nil,
                onUseAFPoint: ((CloseUpFrame) -> Void)? = nil, onClose: @escaping () -> Void) {
        self.afPoints = afPoints
        self.evidence = evidence
        self.renderSources = renderSources
        self.frames = frames
        self.currentFrameID = currentFrameID
        self.model = model
        self.renderer = renderer
        self.onUseAFPoint = onUseAFPoint
        self.onActivate = onActivate
        self.onClose = onClose
    }

    public var body: some View {
        VStack(spacing: 0) {
            CloseUpPanelHeader(model: model, currentFrameID: currentFrameID, onClose: onClose)
            if let failure = model.persistenceFailure {
                CloseUpPersistenceBanner(failure: failure, onRetry: model.retrySaving)
            }
            Divider()
            if model.comparisonFrames.isEmpty {
                ContentUnavailableView("Select images", systemImage: "rectangle.stack",
                    description: Text("Select one or more images to inspect them here."))
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(model.comparisonFrames) { frame in
                            CloseUpCard(frame: frame,
                                isReference: frame.id == model.reference?.id,
                                isCurrent: frame.id == currentFrameID,
                                hasReference: model.reference != nil,
                                region: Binding(get: { model.region(for: frame.id) },
                                                set: { model.setRegion($0, for: frame.id) }),
                                viewport: Binding(get: { model.viewport(for: frame.id) },
                                                  set: { model.setViewport($0, for: frame.id) }),
                                mode: model.mode, renderSource: renderSources[frame.id] ?? .unspecified, renderer: renderer,
                                onPin: { model.pin(frame) }, onUnpin: model.unpin,
                                afPoint: afPoints[frame.id],
                                evidence: evidence[frame.id],
                                usesAFPoint: Binding(get: { model.usesAFPoint }, set: { enabled in
                                    model.usesAFPoint = enabled
                                    if enabled { onUseAFPoint?(frame) }
                                }),
                                onResetRegion: { model.resetRegion(frame.id) },
                                onResetView: { model.resetViewport(frame.id) },
                                onResetAllViews: model.comparisonFrames.count > 1 ? { model.resetViews() } : nil,
                                onActivate: frames.contains(where: { $0.id == frame.id })
                                    ? onActivate.map { activate in { activate(frame) } } : nil)
                        }
                    }
                }
            }
        }
        .frame(width: CloseUpLayout.panelWidth)
        .background(.background)
        .onChange(of: afPoints, initial: true) { _, points in model.updateAFPoints(points) }
        .onChange(of: frames, initial: true) { _, updated in model.updateFrames(updated) }
    }
}

private enum CloseUpLayout {
    static let panelWidth: CGFloat = 304
    /// Edge to edge and 3:2, so a landscape frame fills the crop without bars.
    static let cropSize = CGSize(width: panelWidth, height: 203)
    static let overviewLimit = CGSize(width: 96, height: 72)
}

private struct CloseUpPanelHeader: View {
    @Bindable var model: CloseUpModel
    let currentFrameID: URL?
    let onClose: () -> Void
    var body: some View {
        HStack(spacing: 8) {
            Text("Close-ups").font(.headline).lineLimit(1).fixedSize()
            Text(model.comparisonFrames.count, format: .number).foregroundStyle(.secondary)
            Spacer(minLength: 0)
            Picker("Inspection scale", selection: $model.mode) {
                Text("Fit").tag(CloseUpScaleMode.fitRegion)
                Text("Pixels").tag(CloseUpScaleMode.sourcePixels)
            }
            .pickerStyle(.segmented).labelsHidden().fixedSize()
            .help(model.mode == .fitRegion ? "Fit region: magnification varies with region size"
                                           : "Source pixels: zoom sets points per source pixel")
            Toggle("Link", isOn: Binding(get: { model.isLinked },
                set: { model.setLinked($0, around: currentFrameID) }))
                .toggleStyle(.button)
                .fixedSize()
                .help("Link pan and zoom around each image's own region")
                .accessibilityLabel("Link pan and zoom")
            Button("Close Close-ups", systemImage: "xmark", action: onClose).labelStyle(.iconOnly)
        }
        .controlSize(.small)
        .padding(.horizontal, 12).padding(.vertical, 10)
    }
}

private struct CloseUpPersistenceBanner: View {
    let failure: String
    let onRetry: () -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Label("Region storage needs attention", systemImage: "exclamationmark.triangle")
            Text(verbatim: failure)
            Button("Retry saving regions", action: onRetry)
        }.font(.caption).padding(10)
    }
}

private struct CloseUpLoadKey: Equatable {
    let request: CloseUpRequest
    let retry: Int
}

private struct CloseUpCard: View {
    let frame: CloseUpFrame
    let isReference: Bool
    let isCurrent: Bool
    let hasReference: Bool
    @Binding var region: CloseUpRegion
    @Binding var viewport: CloseUpViewport
    let mode: CloseUpScaleMode
    let renderSource: CloseUpRenderSource
    let renderer: any CloseUpRendering
    let onPin: () -> Void
    let onUnpin: () -> Void
    let afPoint: CloseUpAFPointAvailability?
    let evidence: CloseUpFrameEvidence?
    @Binding var usesAFPoint: Bool
    let onResetRegion: () -> Void
    let onResetView: () -> Void
    /// Nil when this is the only frame shown.
    let onResetAllViews: (() -> Void)?
    let onActivate: (() -> Void)?
    @Environment(\.displayScale) private var displayScale
    @State private var model = CloseUpCardModel()
    @State private var retry = 0
    @State private var panAnchor: CloseUpViewport?
    // Shared by every card and remembered between sessions.
    @AppStorage("PhotoEvidenceKit.closeUps.scoringExpanded") private var scoringExpanded = false
    @AppStorage("PhotoEvidenceKit.closeUps.regionExpanded") private var regionExpanded = false

    private var request: CloseUpRequest {
        CloseUpRequest(frame: frame, region: region, mode: mode,
                       displayScale: displayScale, viewport: viewport,
                       viewportSize: CloseUpLayout.cropSize, renderSource: renderSource)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            crop
                .overlay(alignment: .bottomTrailing) { overview.padding(8) }
            VStack(alignment: .leading, spacing: 8) {
                titleRow
                if let failure = model.failure {
                    Text(verbatim: failure).font(.caption).foregroundStyle(.secondary)
                    Button("Retry image") { retry += 1 }.controlSize(.small)
                }
                zoomRow
            }
            .padding(.horizontal, 12).padding(.vertical, 9)
            if let evidence, evidence.hasDetails {
                Divider()
                CloseUpDisclosure(title: "Scoring", summary: evidence.collapsedSummary, isExpanded: $scoringExpanded) {
                    CloseUpEvidenceBlock(evidence: evidence)
                }
            }
            Divider()
            CloseUpDisclosure(title: "Region", summary: regionSummary, isExpanded: $regionExpanded) {
                regionControls
            }
            Rectangle().fill(.black.opacity(0.35)).frame(height: 8)
        }
        .task(id: CloseUpLoadKey(request: request, retry: retry)) { await model.load(request, using: renderer) }
        .onDisappear { model.release() }
    }

    private var regionSummary: String {
        let size = region.normalized.fraction.formatted(.percent.precision(.fractionLength(0)))
        let followsAFPoint = usesAFPoint && afPoint?.target(for: frame) != nil
        return "\(followsAFPoint ? "AF point" : "Manual") · \(size)"
    }

    private var titleRow: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 8) {
                Text(frame.name).font(.caption.weight(.semibold)).lineLimit(1).help(frame.name)
                Spacer(minLength: 0)
                Menu {
                    if isReference { Button("Unpin reference", action: onUnpin) }
                    else { Button(hasReference ? "Replace reference" : "Pin reference", action: onPin) }
                    if let onActivate { Button("Show image", action: onActivate) }
                    Divider()
                    Button("Reset view", action: onResetView)
                    if let onResetAllViews { Button("Reset all views", action: onResetAllViews) }
                } label: {
                    Image(systemName: "ellipsis")
                }
                .menuIndicator(.hidden)
                .controlSize(.small)
                .fixedSize()
                .help("Reference, show image and reset view")
                .accessibilityLabel("Actions for \(frame.name)")
            }
            HStack(spacing: 6) {
                if isReference { Text("Reference").foregroundStyle(.blue).fontWeight(.semibold) }
                if isCurrent { Text("Current").fontWeight(.semibold) }
                if !isReference && !isCurrent { Text("Selected").foregroundStyle(.secondary) }
                if let evidence { CloseUpEvidenceBadge(evidence: evidence) }
            }.font(.caption2)
        }
    }

    private var zoomRow: some View {
        HStack {
            Text("Zoom").font(.caption)
            Slider(value: $viewport.zoom, in: 0.25 ... 8)
                .controlSize(.small)
                .accessibilityLabel("Inspection zoom for \(frame.name)")
                .simultaneousGesture(TapGesture(count: 2).onEnded { viewport.zoom = CloseUpViewport().zoom })
                .help("Double-click to reset zoom to 1×")
            Text(viewport.normalized.zoom.formatted(.number.precision(.fractionLength(2))) + "×")
                .font(.caption.monospacedDigit()).frame(width: 44, alignment: .trailing)
        }
    }

    private var regionControls: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Size").font(.caption)
                Slider(value: $region.fraction, in: 0.05 ... 1)
                    .controlSize(.small)
                    .accessibilityLabel("Manual region size for \(frame.name)")
                    .simultaneousGesture(TapGesture(count: 2).onEnded { region.fraction = CloseUpRegion().fraction })
                    .help("Double-click to reset region size to 25%")
                Button("Reset", action: onResetRegion).controlSize(.small)
                    .help("Reset region position and size")
                    .accessibilityLabel("Reset region for \(frame.name)")
            }
            if let afPoint {
                Toggle("Use AF point", isOn: $usesAFPoint)
                    .toggleStyle(.button)
                    .controlSize(.small)
                    .disabled(!usesAFPoint && afPoint.target(for: frame) == nil)
                    .help(afPoint.explanation(for: frame))
                    .accessibilityLabel("Use AF point for \(frame.name)")
                    .accessibilityHint(afPoint.explanation(for: frame))
                if afPoint.target(for: frame) == nil {
                    Text(verbatim: afPoint.explanation(for: frame))
                        .font(.caption2).foregroundStyle(.secondary)
                }
            }
            if let render = model.render {
                Text("\(render.sourceLabel) · \(render.sourceWidth) × \(render.sourceHeight)")
                    .font(.caption2).foregroundStyle(.secondary)
            }
        }
    }

    private var crop: some View {
        ZStack {
            Rectangle().fill(.black)
            if let render = model.render {
                if mode == .sourcePixels {
                    // Source pixels map to device pixels, so divide by the scale for points.
                    Image(decorative: render.crop, scale: 1).resizable()
                        .frame(width: render.displayedBounds.width * Double(render.sourceWidth) * viewport.normalized.zoom / displayScale,
                               height: render.displayedBounds.height * Double(render.sourceHeight) * viewport.normalized.zoom / displayScale)
                } else {
                    Image(decorative: render.crop, scale: displayScale).resizable().scaledToFit()
                }
            } else if model.isLoading {
                ProgressView().tint(.white)
            } else { Image(systemName: "photo").foregroundStyle(.secondary) }
        }
        .frame(width: CloseUpLayout.cropSize.width, height: CloseUpLayout.cropSize.height).clipped().contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance: 3).onChanged { value in
            guard let render = model.render else { return }
            if panAnchor == nil { panAnchor = viewport }
            guard let initial = panAnchor else { return }
            let initialRequest = CloseUpRequest(frame: frame, region: region, mode: mode,
                displayScale: displayScale, viewport: initial,
                viewportSize: CloseUpLayout.cropSize, renderSource: renderSource)
            viewport = CloseUpCropGeometry.pannedViewport(initial, translation: value.translation,
                request: initialRequest, sourceWidth: render.sourceWidth, sourceHeight: render.sourceHeight,
                sourceToRenderTransform: render.sourceToRenderTransform)
        }.onEnded { _ in panAnchor = nil })
        .overlay(alignment: .topTrailing) {
            if model.isLoading, model.render != nil { ProgressView().controlSize(.small).padding(8) }
        }
        .focusable()
        .onMoveCommand { direction in
            var updated = viewport.normalized
            switch direction {
            case .left: updated.offset.x -= 0.05
            case .right: updated.offset.x += 0.05
            case .up: updated.offset.y -= 0.05
            case .down: updated.offset.y += 0.05
            @unknown default: return
            }
            viewport = updated.normalized
        }
        .help("Drag to pan, or Tab to the crop and use arrow keys")
        .accessibilityLabel("Inspection crop for \(frame.name)")
        .accessibilityHint("Drag to pan the inspection, or focus the crop and use arrow keys. Use the zoom slider to adjust magnification.")
    }

    @ViewBuilder private var overview: some View {
        if let render = model.render {
            let displayed = CloseUpCropGeometry.normalizedBounds(for: request,
                width: render.sourceWidth, height: render.sourceHeight,
                sourceToRenderTransform: render.sourceToRenderTransform)
            CloseUpOverview(image: render.overview, bounds: displayed) { center in
                guard let desired = render.sourceToRenderTransform.inversePoint(center),
                      let previous = render.sourceToRenderTransform.inversePoint(CGPoint(x: displayed.midX, y: displayed.midY)) else { return }
                region.center = CGPoint(x: region.center.x + desired.x - previous.x,
                                        y: region.center.y + desired.y - previous.y)
            }
        }
    }
}

/// A full-width row that opens in place. The summary stays visible either way.
private struct CloseUpDisclosure<Content: View>: View {
    let title: LocalizedStringKey
    let summary: String
    @Binding var isExpanded: Bool
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button { isExpanded.toggle() } label: {
                HStack(spacing: 7) {
                    Image(systemName: "chevron.right")
                        .imageScale(.small).foregroundStyle(.secondary)
                        .rotationEffect(.degrees(isExpanded ? 90 : 0))
                        .frame(width: 8)
                    Text(title)
                    Spacer(minLength: 8)
                    Text(verbatim: summary).monospacedDigit().foregroundStyle(.secondary).lineLimit(1)
                }
                .font(.caption)
                .padding(.horizontal, 12).padding(.vertical, 7)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityAddTraits(.isButton)
            .accessibilityLabel(Text(title))
            .accessibilityValue("\(summary), \(isExpanded ? "expanded" : "collapsed")")
            .accessibilityAction { isExpanded.toggle() }
            if isExpanded {
                content.padding(.horizontal, 12).padding(.bottom, 10)
            }
        }
    }
}

private struct CloseUpOverview: View {
    let image: CGImage
    let bounds: CGRect
    let onCenter: (CGPoint) -> Void
    @State private var dragAnchor: CGPoint?

    var body: some View {
        let limit = CloseUpLayout.overviewLimit
        let scale = min(limit.width / Double(image.width), limit.height / Double(image.height))
        let size = CGSize(width: Double(image.width) * scale, height: Double(image.height) * scale)
        ZStack(alignment: .topLeading) {
            Image(decorative: image, scale: 1).resizable().frame(width: size.width, height: size.height)
            Rectangle().stroke(.blue, lineWidth: 2)
                .frame(width: bounds.width * size.width, height: bounds.height * size.height)
                .offset(x: bounds.minX * size.width, y: bounds.minY * size.height)
        }
        .frame(width: size.width, height: size.height)
        .contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance: 0)
            .onChanged { value in
                guard size.width > 0, size.height > 0 else { return }
                if dragAnchor == nil {
                    let start = CGPoint(x: value.startLocation.x / size.width,
                                        y: value.startLocation.y / size.height)
                    // Preserve the grab offset when dragging inside the region.
                    // Clicking elsewhere centers the region under the pointer.
                    dragAnchor = bounds.contains(start)
                        ? CGPoint(x: bounds.midX, y: bounds.midY) : start
                }
                guard let anchor = dragAnchor else { return }
                onCenter(CGPoint(
                    x: min(1, max(0, anchor.x + value.translation.width / size.width)),
                    y: min(1, max(0, anchor.y + value.translation.height / size.height))))
            }
            .onEnded { _ in dragAnchor = nil })
        .clipShape(.rect(cornerRadius: 4))
        .overlay {
            RoundedRectangle(cornerRadius: 4).stroke(.white.opacity(0.6), lineWidth: 1).allowsHitTesting(false)
        }
        .shadow(color: .black.opacity(0.5), radius: 3, y: 1)
        .help("Click or drag to choose the region")
        .accessibilityLabel("Manual region overview")
        .accessibilityHint("Click or drag to move the region.")
    }
}
