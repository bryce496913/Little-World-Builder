//
//  PlacementSettings.swift
//  AR Test
//
//  Created by Bryce on 6/07/21.
//

import Combine
import ARKit
import RealityKit

struct PendingPlacementSolution {
    static let maximumAge: TimeInterval = 1

    let id: UUID
    let selectedAssetID: String
    let rawWorldTransform: simd_float4x4
    let rootLocalTransform: Transform
    let targetSource: PlacementTargetSource
    let supportingObjectID: UUID?
    let capturedSurfaceHeight: Float
    let gridCoordinateX: Int?
    let gridCoordinateZ: Int?
    let isValid: Bool
    let capturedAt: Date
    var waterSupportSnapshot: WaterPlacementSnapshot? = nil
    var deckSupportSnapshot: DeckPlacementSnapshot? = nil
    var preparedModelID: UUID? = nil
    var preparedRootTransform: Transform? = nil
#if DEBUG
    var heightDiagnostics: PlacementHeightDiagnostics? = nil
#endif

    func canConfirm(assetID: String, now: Date = Date()) -> Bool {
        let columns = [rawWorldTransform.columns.0, rawWorldTransform.columns.1, rawWorldTransform.columns.2, rawWorldTransform.columns.3]
        return isValid && selectedAssetID == assetID && capturedSurfaceHeight.isFinite
            && VerticalAdjustment.isFinite(rootLocalTransform)
            && columns.allSatisfy { $0.x.isFinite && $0.y.isFinite && $0.z.isFinite && $0.w.isFinite }
            && now.timeIntervalSince(capturedAt) >= 0 && now.timeIntervalSince(capturedAt) <= Self.maximumAge
    }
}

struct ConfirmedPlacement {
    let model: Model
    let solution: PendingPlacementSolution
}

final class PlacementSettings: ObservableObject {

    /// The single source of truth for placement behavior in the AR builder.
    @Published var placementMode: PlacementMode = .free
    @Published var gridSettings: GridSettings = .default
    @Published private(set) var requestedQuarterTurns: Int = 0
    /// Transient, build-root-local Y adjustment for the asset currently being positioned.
    @Published private(set) var pendingHeightOffsetMeters: Float = 0
    private(set) var pendingPlacementSolution: PendingPlacementSolution?

    private var modelSelectionRequestID: UUID?

    func beginModelSelection() -> UUID {
        let id = UUID()
        modelSelectionRequestID = id
        return id
    }

    func isModelSelectionCurrent(_ id: UUID) -> Bool { modelSelectionRequestID == id }
    func cancelModelSelection() { modelSelectionRequestID = nil }

    @discardableResult
    func completeModelSelection(_ model: Model, requestID: UUID) -> Bool {
        guard isModelSelectionCurrent(requestID) else { return false }
        selectedModel = model
        return true
    }

    // When the user selects a model in BrowseView, this property is set.
    @Published var selectedModel: Model? {
        willSet(newValue) {
            cancelModelSelection()
            print("Setting selectedModel to \(String(describing: newValue?.name))")
            if selectedModel?.id != newValue?.id { resetPendingHeight() }
        }
    }

    @Published var isPlacementAvailable: Bool = false
    @Published var placementStatusMessage: String = "Scan a surface"

    //  This property retains a record of placed models in the scene. The last element in the array is the most recently placed model.
    @Published var recentlyPlaced: [Model] = []

    // This property will keep track of all the content that has been confirmed for placement in the scene.
    var modelConfirmedForPlacement: [ConfirmedPlacement] = []

    // This property retains the cancellable object for our SceneEvents.Update subscriber.
    var sceneObserver: Cancellable?

    func setPlacementMode(_ mode: PlacementMode) {
        guard placementMode != mode else { return }
        print("Placement mode changed from \(placementMode.rawValue) to \(mode.rawValue)")
        placementMode = mode
    }

    func rotatePending(clockwise: Bool) {
        requestedQuarterTurns = (requestedQuarterTurns + (clockwise ? 1 : 3)) % 4
    }

    func resetPendingRotation() {
        requestedQuarterTurns = 0
        pendingPlacementSolution = nil
    }

    @discardableResult
    func adjustPendingHeight(_ direction: VerticalAdjustmentDirection) -> Bool {
        guard selectedModel != nil,
              let adjusted = VerticalAdjustment.applying(direction, to: pendingHeightOffsetMeters) else { return false }
        pendingHeightOffsetMeters = adjusted
        pendingPlacementSolution = nil
        return true
    }

    func resetPendingHeight() {
        guard pendingHeightOffsetMeters != 0 || pendingPlacementSolution != nil else { return }
        pendingHeightOffsetMeters = 0
        pendingPlacementSolution = nil
    }

    func transformByApplyingPendingHeight(to baseTransform: Transform) -> Transform? {
        VerticalAdjustment.applying(offset: pendingHeightOffsetMeters, to: baseTransform)
    }

    func publish(_ solution: PendingPlacementSolution?) { pendingPlacementSolution = solution }

    func capturePlacement(for model: Model, now: Date = Date()) -> ConfirmedPlacement? {
        guard selectedModel?.id == model.id, let solution = pendingPlacementSolution,
              solution.canConfirm(assetID: model.id, now: now) else { return nil }
        return ConfirmedPlacement(model: model, solution: solution)
    }
}

enum PlacementMode: String, Codable, Equatable { case free, grid }

struct GridSettings: Codable, Equatable {
    static let `default` = GridSettings(cellSizeMeters: 0.10, rotationStepDegrees: 90, visibleRadiusInCells: 10)
    private static let maximumRadius = 50

    var cellSizeMeters: Float
    var rotationStepDegrees: Float
    var visibleRadiusInCells: Int

    init(cellSizeMeters: Float, rotationStepDegrees: Float, visibleRadiusInCells: Int) {
        self.cellSizeMeters = cellSizeMeters.isFinite && cellSizeMeters > 0 ? cellSizeMeters : Self.default.cellSizeMeters
        // This first implementation intentionally supports quarter turns only; arbitrary angles
        // would require a different footprint model.
        self.rotationStepDegrees = rotationStepDegrees.isFinite && abs(rotationStepDegrees - 90) < 0.0001 ? rotationStepDegrees : Self.default.rotationStepDegrees
        self.visibleRadiusInCells = (1...Self.maximumRadius).contains(visibleRadiusInCells) ? visibleRadiusInCells : Self.default.visibleRadiusInCells
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        self.init(cellSizeMeters: (try? values.decode(Float.self, forKey: .cellSizeMeters)) ?? Self.default.cellSizeMeters,
                  rotationStepDegrees: (try? values.decode(Float.self, forKey: .rotationStepDegrees)) ?? Self.default.rotationStepDegrees,
                  visibleRadiusInCells: (try? values.decode(Int.self, forKey: .visibleRadiusInCells)) ?? Self.default.visibleRadiusInCells)
    }
}

struct GridSnapResult {
    let transform: Transform
    let effectiveFootprint: GridFootprint
    let gridCoordinateX: Int
    let gridCoordinateZ: Int
}

enum GuideGeometry {
    static func gridMarkerDimensions(footprint: GridFootprint, cellSizeMeters: Float) -> SIMD2<Float>? {
        guard footprint.isValid, cellSizeMeters.isFinite, cellSizeMeters > 0 else { return nil }
        return [Float(footprint.width) * cellSizeMeters, Float(footprint.depth) * cellSizeMeters]
    }

    static func validVisualDimensions(_ dimensions: SIMD2<Float>) -> Bool {
        dimensions.x.isFinite && dimensions.y.isFinite && dimensions.x > 0 && dimensions.y > 0
    }

    static func scaledVisualDimensions(_ dimensions: SIMD2<Float>, scale: SIMD3<Float>) -> SIMD2<Float>? {
        let result = SIMD2<Float>(dimensions.x * abs(scale.x), dimensions.y * abs(scale.z))
        return validVisualDimensions(result) ? result : nil
    }

    /// Dimensions presented along the grid axes after a quarter-turn yaw. Rendering keeps the
    /// oriented rectangle at its true size and rotates its parent rather than inflating an AABB.
    static func presentedDimensions(_ dimensions: SIMD2<Float>, quarterTurns: Int) -> SIMD2<Float> {
        abs(quarterTurns).isMultiple(of: 2) ? dimensions : [dimensions.y, dimensions.x]
    }
}

enum GridSnapResolver {
    /// Snaps on the build-root-local X/Z plane. Even footprints use a half-cell phase.
    static func resolve(rawLocalTransform: Transform, footprint: GridFootprint, snapBehavior: SnapBehavior,
                        settings: GridSettings, requestedQuarterTurns: Int) -> GridSnapResult? {
        guard footprint.isValid, VerticalAdjustment.isFinite(rawLocalTransform) else { return nil }
        if snapBehavior == .free {
            return GridSnapResult(transform: rawLocalTransform, effectiveFootprint: footprint, gridCoordinateX: 0, gridCoordinateZ: 0)
        }
        let turns = ((requestedQuarterTurns % 4) + 4) % 4
        let effective = turns.isMultiple(of: 2) ? footprint : GridFootprint(width: footprint.depth, depth: footprint.width)
        let cell = settings.cellSizeMeters
        guard cell.isFinite, cell > 0 else { return nil }
        func snap(_ value: Float, dimension: Int) -> (Float, Int)? {
            let offset = dimension.isMultiple(of: 2) ? cell / 2 : 0
            guard let coordinate = Int(exactly: ((value - offset) / cell).rounded()) else { return nil }
            return (Float(coordinate) * cell + offset, coordinate)
        }
        guard let x = snap(rawLocalTransform.translation.x, dimension: effective.width),
              let z = snap(rawLocalTransform.translation.z, dimension: effective.depth) else { return nil }
        var result = rawLocalTransform
        // Target height is already expressed in build-root-local space. Ground and water use the
        // selected support height just like floating assets; only X/Z and yaw are grid-resolved.
        result.translation = [x.0, rawLocalTransform.translation.y, z.0]
        let yaw = Float(turns) * settings.rotationStepDegrees * .pi / 180
        result.rotation = simd_quatf(angle: yaw, axis: [0, 1, 0])
        return result.translation.allFinite ? GridSnapResult(transform: result, effectiveFootprint: effective, gridCoordinateX: x.1, gridCoordinateZ: z.1) : nil
    }
}

private extension SIMD3 where Scalar == Float {
    var allFinite: Bool { x.isFinite && y.isFinite && z.isFinite }
}
