# Host integration contract

## Inputs and identity

Supply ordered `CloseUpFrame` values. A frame's URL is its canonical, stable source
identity; its string revision must survive app restarts and change on source
replacement/edit/orientation-affecting changes. A catalog session UUID is not a
source revision. The current API is file-oriented; hosts with database or network
identities should resolve those to stable source URLs or propose an explicit ID
extension before changing identity semantics.

Metadata/fingerprint reads and image decoding belong off the main actor under
host-managed access leases. A URL is not a permission grant. When the host source
changes, supply an updated frame revision; the model invalidates its dependent
region/view state. Handle moved-file identity deliberately: this initial version
treats a new canonical URL as a different source.

`CloseUpPanel` receives selected frames plus an optional current ID. Pinning retains
one frame outside subsequent selections without changing the host's selection.
The reference is shown once, first, and is session-only. The optional activation
callback receives an explicit frame, is offered for selected inputs, and must be
validated against authoritative host selection. No ratings or winners are inferred.

## Coordinate and rendering rules

All regions use orientation-normalized image coordinates, origin top-left, x right
and y down. The host must apply rotation/mirroring exactly once before calling
`CloseUpRasterizer`; using image dimensions without the orientation transform is
insufficient. Masks, AF overlays and other future evidence need the same contract.

Implement `CloseUpRendering` with an async, Sendable service. Capture the requested
source revision, acquire access, check source identity/fingerprint before and after
loading, then run `CloseUpRasterizer.render` off the UI actor. Supply the actual
source label. The returned crop and overview are independent raster buffers, not
slices that retain an entire decoded source. The panel's artifacts are capped at
1216 pixels per longest edge (304 points × maximum display scale 4); custom request
sizes require a separate caller budget. Decoder/source cache limits remain host-owned.

Fit region varies magnification. Source pixels uses zoom as points per source
pixel, independent of backing scale. At zoom 1, a 280-source-pixel span occupies
280 display points. The backing scale controls raster output resolution, not that
ratio. `CloseUpCropGeometry` supplies the exact sampled/overlay bounds and pan math
for both renderer and view, including portrait letterboxing and edge clipping.

## Render-source switching

File identity/revision and rendering identity are separate. Supply an immutable
`CloseUpRenderSource` per frame URL through the panel's `renderSources` argument.
Its kind distinguishes original images, embedded previews and developed RAW;
backendID identifies the host pipeline, and revision identifies every setting that
can change the pixels (including bit depth, development, crop and pipeline version).
Changing only this descriptor triggers a new crop request while preserving the
canonical manual region and its stored record. Selected candidates and a retained
reference can have distinct descriptors, but should follow an explicit host policy.

`CloseUpRequest.renderSource` participates in equality/task invalidation. The
renderer must return it as `CloseUpRender.renderSource`. A mismatched result is
rejected, and source changes clear old artifacts while new work is pending.
Generation checks also reject a late result from an earlier source/settings request.
The `.unspecified` default supports existing clients with one fixed pipeline.

Keep source-to-render geometry explicit. `CloseUpCoordinateTransform` maps
canonical normalized coordinates into the developed output; identity is the default.
Pass it to `CloseUpRasterizer.render`. The returned transform is used by the overlay,
manual-region inverse mapping and pan calculations. Crop/rotation metadata must
match the exact decoded image/settings snapshot, not the latest mutable UI settings.
A region excluded by the developed crop produces a visible unavailable-region error;
the engine does not silently move the selection to unrelated pixels.

For source-pixel inspection, supply native decoded output rather than a fit-sized
screen preview. Its dimensions describe the actual developed output, including any
crop. Hosts must bound native decode concurrency/cache memory separately from the
small crop artifacts. Source failure must not silently substitute an embedded JPG
under a developed-RAW descriptor.

## Linked inspection

Manual region choices are always independent. `CloseUpViewport` is temporary zoom
and offset around each chosen region; offsets are region-relative, not global
image coordinates. Linking uses the current frame's viewport as an initial anchor,
then applies inspection changes to the working set and reference. New candidates
inherit the shared viewport. Unlink keeps each view where it is. Reset view resets
one view, or all linked views; Reset all views resets the working set. Reset region
changes and saves only the selected frame's manual region.

Linked movement is a viewing convenience, not optical registration or subject
matching. Subjects must still be chosen/corrected independently in moving bursts.

## Persistence

Inject a `CloseUpRegionStoring` object into the model. This is a main-actor,
preference-sized synchronous boundary: use cached/hydrated storage, not synchronous
large file I/O. It exchanges versioned `CloseUpRegionRecord` values bound to URL
and source revision. The model restores a record only if schema, source and revision
match. The host adapter owns the physical store, permissions and migrations.

Each region change saves a small normalized record; a reset saves the default
region deliberately. Pin state, zoom and pan are session state and are not stored.
Failures remain visible, retain unsaved records across selection changes and can
be retried. A host with asynchronous transactional storage should provide a hydrated
adapter with explicit write-through guarantees or extend the contract rather than
pretend an uncommitted background save succeeded. This initial contract is designed
for app preferences, not a database transaction system.

Never store source images, security-scoped grants, AI caches or photographer rating
state in the region record. The app's existing decision repository stays authoritative.

## Lifecycle

The host owns one `CloseUpModel` per review session and one suitably bounded renderer.
The panel reconciles frame updates; programmatic clients call `updateFrames` before
editing regions. Closing a panel releases card artifacts/cancels its view tasks but
can preserve the host-owned model and pin. App relaunch creates a new model and
restores regions through the store. Navigation does not require retaining decoded
images. Provider cancellation is advisory; card generation checks prevent a late
result from replacing the currently requested evidence.

## Host evidence

`CloseUpPanel(evidence:)` takes an optional `[URL: CloseUpFrameEvidence]` keyed by
frame ID. Each card then shows a badge beside Current/Reference, a few one-line
`CloseUpEvidenceLine` rows, one provenance line and optional explanation lines.
The host computes every value, decides comparability and writes every string;
the package only formats and displays. A row that is missing, loading, failed,
stale or withheld shows its reason and a symbol instead of the value. Put source
and region details in `help` to keep the card short. The default is empty, which
shows nothing.
