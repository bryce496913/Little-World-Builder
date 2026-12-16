import ARKit
import RealityKit
import UIKit

enum PlacementTargetSource: Equatable {
    case placedObject
    case arPlane
}

struct PlacementTarget {
    let worldPosition: SIMD3<Float>
    let worldTransform: simd_float4x4
    let surfaceNormal: SIMD3<Float>
    let source: PlacementTargetSource
    let supportingObjectID: UUID?
    var isWaterSurface: Bool = false
    /// The exact runtime deck surface of an opted-in structure, never its railings or bounds.
    var isDeckSurface: Bool = false
}

enum PlacementQueryPurpose: Equatable {
    case newAsset
    case savedWorldRoot
}

/// Pure policy shared by RealityKit hit handling and unit tests.
enum PlacementTargetPolicy {
    /// Surfaces within about 48 degrees of world up are considered useful horizontal supports.
    static let minimumUpwardNormalDot: Float = 0.67

    struct ObjectCandidate {
        let position: SIMD3<Float>
        let normal: SIMD3<Float>
        let worldTransform: simd_float4x4
        let instanceID: UUID
        let category: ModelCategory?
        let placementRole: PlacementRole?
        var isWaterSurface: Bool = false
        var supportsPlacedAssets: Bool = false
        var isDeckSurface: Bool = false
    }

    static func isWaterSupport(category: ModelCategory?, placementRole: PlacementRole?) -> Bool {
        category == .water && placementRole == .water
    }

    static func targetsWater(role: PlacementRole?, snap: SnapBehavior?) -> Bool {
        role == .vehicle && snap == .water
    }

    /// A structure offers its deck only when the catalog opts it in (currently the Dock alone).
    static func isStructureSupport(placementRole: PlacementRole?, supportsPlacedAssets: Bool) -> Bool {
        placementRole == .structure && supportsPlacedAssets
    }

    /// Ground-snapping props may stand on a deck. Islands, water, boats, and other structures
    /// may not: this is not general stacking.
    static func targetsStructureDeck(role: PlacementRole?, snap: SnapBehavior?) -> Bool {
        guard snap == .ground, let role else { return false }
        let deckProps: [PlacementRole] = [.decor, .tree, .plant, .creature, .misc]
        return deckProps.contains(role)
    }

    static func isSupportCapable(category: ModelCategory?, placementRole: PlacementRole?,
                                 pendingRole: PlacementRole? = nil, pendingSnap: SnapBehavior? = nil,
                                 supportsPlacedAssets: Bool = false) -> Bool {
        (category == .land && placementRole == .base)
            || (isWaterSupport(category: category, placementRole: placementRole)
                && targetsWater(role: pendingRole, snap: pendingSnap))
            || (isStructureSupport(placementRole: placementRole, supportsPlacedAssets: supportsPlacedAssets)
                && targetsStructureDeck(role: pendingRole, snap: pendingSnap))
    }

    static func objectTarget(from candidate: ObjectCandidate?, pendingRole: PlacementRole? = nil,
                             pendingSnap: SnapBehavior? = nil) -> PlacementTarget? {
        guard let candidate,
              isSupportCapable(category: candidate.category, placementRole: candidate.placementRole,
                               pendingRole: pendingRole, pendingSnap: pendingSnap,
                               supportsPlacedAssets: candidate.supportsPlacedAssets),
              (!isWaterSupport(category: candidate.category, placementRole: candidate.placementRole) || candidate.isWaterSurface),
              (!isStructureSupport(placementRole: candidate.placementRole, supportsPlacedAssets: candidate.supportsPlacedAssets)
                || candidate.isDeckSurface),
              candidate.position.allFinite, candidate.normal.allFinite else { return nil }
        let length = simd_length(candidate.normal)
        guard length.isFinite, length > 0 else { return nil }
        let normal = candidate.normal / length
        guard simd_dot(normal, SIMD3<Float>(0, 1, 0)) >= minimumUpwardNormalDot else { return nil }
        return PlacementTarget(worldPosition: candidate.position,
                               worldTransform: candidate.worldTransform,
                               surfaceNormal: normal,
                               source: .placedObject,
                               supportingObjectID: candidate.instanceID, isWaterSurface: candidate.isWaterSurface,
                               isDeckSurface: candidate.isDeckSurface)
    }

    static func select(purpose: PlacementQueryPurpose = .newAsset,
                       objectCandidate: ObjectCandidate?,
                       planeTarget: PlacementTarget?, pendingRole: PlacementRole? = nil,
                       pendingSnap: SnapBehavior? = nil) -> PlacementTarget? {
        guard purpose == .newAsset else { return planeTarget }
        return objectTarget(from: objectCandidate, pendingRole: pendingRole, pendingSnap: pendingSnap) ?? planeTarget
    }
}

/// Marker for transient presentation entities that must never resolve to a placed object.
struct NonSelectableComponent: Component {}

enum PlacedObjectResolver {
    /// Walks from rendered child geometry to its registered root and verifies active-world ownership.
    static func registeredRoot(from hitEntity: Entity, buildRoot: Entity?) -> (entity: Entity, component: LocalModelComponent)? {
        guard let buildRoot else { return nil }
        var current: Entity? = hitEntity
        while let entity = current, entity !== buildRoot {
            if !entity.isEnabled || entity.components[NonSelectableComponent.self] != nil { return nil }
            if let component = entity.components[LocalModelComponent.self] as? LocalModelComponent {
                var ancestor = entity.parent
                while let candidate = ancestor {
                    if candidate === buildRoot { return (entity, component) }
                    ancestor = candidate.parent
                }
                return nil
            }
            current = entity.parent
        }
        return nil
    }
}

private extension SIMD3 where Scalar == Float {
    var allFinite: Bool { x.isFinite && y.isFinite && z.isFinite }
}

final class NativePlacementManager {
#if DEBUG
    private(set) var heightDiagnostics: PlacementHeightDiagnostics?
#endif
    private let indicator = PlacementIndicatorEntity()
    private(set) var placementTarget: PlacementTarget?

    var latestPlacementTransform: simd_float4x4? { placementTarget?.worldTransform }
    var isPlacementAvailable: Bool { placementTarget != nil }

    func install(in arView: ARView) {
        let anchor = AnchorEntity(world: SIMD3<Float>(0, 0, 0))
        anchor.name = "native-placement-indicator-anchor"
        anchor.addChild(indicator)
        arView.scene.addAnchor(anchor)
        indicator.isEnabled = false
    }

    func update(in arView: ARView,
                isPlacementActive: Bool,
                alignment: ARRaycastQuery.TargetAlignment,
                purpose: PlacementQueryPurpose,
                models: [Model], pendingModel: Model?, worldManager: WorldManager) {
#if DEBUG
        heightDiagnostics = nil
#endif
        guard isPlacementActive else { clearTarget(); return }

        let center = CGPoint(x: arView.bounds.midX, y: arView.bounds.midY)
        let objectCandidate = purpose == .newAsset
            ? placedObjectCandidate(at: center, in: arView, models: models, pendingModel: pendingModel, worldManager: worldManager)
            : nil
        let planeTarget = realWorldPlaneTarget(at: center, in: arView, alignment: alignment)
        placementTarget = PlacementTargetPolicy.select(purpose: purpose,
                                                       objectCandidate: objectCandidate,
                                                       planeTarget: planeTarget, pendingRole: pendingModel?.placementRole,
                                                       pendingSnap: pendingModel?.snapBehavior)

        guard let placementTarget else { clearTarget(); return }
#if DEBUG
        if heightDiagnostics == nil { heightDiagnostics = PlacementHeightDiagnostics() }
        heightDiagnostics?.hitWorldPosition = placementTarget.worldPosition
        heightDiagnostics?.hitWorldNormal = placementTarget.surfaceNormal
#endif
        indicator.transform.matrix = placementTarget.worldTransform
        indicator.isEnabled = true
    }

    /// Water's visible guide follows the captured resolved contact, including Grid and user height.
    func updateIndicator(worldTransform: simd_float4x4?) {
        guard let worldTransform else { indicator.isEnabled = false; return }
        indicator.transform.matrix = worldTransform
        indicator.isEnabled = true
    }

    /// Resolves a mesh hit to the one registered placed-object root, never to the child itself.
    static func registeredRoot(from hitEntity: Entity) -> (entity: Entity, component: LocalModelComponent)? {
        var current: Entity? = hitEntity
        while let entity = current {
            if let component = entity.components[LocalModelComponent.self] as? LocalModelComponent {
                return (entity, component)
            }
            current = entity.parent
        }
        return nil
    }

    private func placedObjectCandidate(at point: CGPoint, in arView: ARView, models: [Model],
                                       pendingModel: Model?, worldManager: WorldManager) -> PlacementTargetPolicy.ObjectCandidate? {
        let hits = arView.hitTest(point, query: .all).map {
            PlacementSurfaceHit(entity: $0.entity, position: $0.position, normal: $0.normal, distance: $0.distance)
        }
        guard let candidate = Self.objectCandidate(from: hits, models: models, pendingModel: pendingModel,
                                                   worldManager: worldManager, cameraPosition: arView.cameraTransform.translation) else { return nil }
#if DEBUG
        if let support = worldManager.entity(for: candidate.instanceID) {
            let bounds = support.visualBounds(relativeTo: support.parent)
            heightDiagnostics = PlacementHeightDiagnostics(supportingAssetID: models.first { $0.id == (support.components[LocalModelComponent.self] as? LocalModelComponent)?.catalogAssetID }?.id,
                                                           collisionWorldPosition: candidate.position, collisionWorldNormal: candidate.normal,
                                                           supportingBoundsY: [bounds.min.y, bounds.max.y])
        }
#endif
        return candidate
    }

    /// Distance order is authoritative. Only decoration on a ready water tile (for a boat) or on a
    /// ready opted-in deck (for a ground prop) is skipped; foreground land, including a rejected
    /// side face, still blocks water or a deck behind it.
    static func objectCandidate(from hits: [PlacementSurfaceHit], models: [Model], pendingModel: Model?,
                                worldManager: WorldManager, cameraPosition: SIMD3<Float>) -> PlacementTargetPolicy.ObjectCandidate? {
        for hit in hits.sorted(by: { $0.distance < $1.distance }) {
            guard let resolved = PlacedObjectResolver.registeredRoot(from: hit.entity, buildRoot: worldManager.buildRoot),
                  resolved.entity.parent === worldManager.buildRoot,
                  worldManager.entity(for: resolved.component.instanceID) === resolved.entity,
                  let model = models.first(where: { $0.id == resolved.component.catalogAssetID }) else { continue }
            let water = PlacementTargetPolicy.isWaterSupport(category: model.category, placementRole: model.placementRole)
            let land = PlacementTargetPolicy.isSupportCapable(category: model.category, placementRole: model.placementRole)
            let deck = PlacementTargetPolicy.isStructureSupport(placementRole: model.placementRole,
                                                                supportsPlacedAssets: model.supportsPlacedAssets)
                && PlacementTargetPolicy.targetsStructureDeck(role: pendingModel?.placementRole, snap: pendingModel?.snapBehavior)
            guard land || deck || (water && PlacementTargetPolicy.targetsWater(role: pendingModel?.placementRole, snap: pendingModel?.snapBehavior)) else { return nil }
            guard let ready = resolved.entity.components[PlacementSupportCollision.self] as? PlacementSupportCollision,
                  ready.isReady else {
                // Unready foreground land or a deck must not reveal anything behind it.
                if land || deck { return nil }
                continue
            }
            if water {
                // Convex selection collisions, underside, wave crests and bubbles are not waterline hits.
                guard let prepared = resolved.entity.components[WaterPlacementSurface.self] as? WaterPlacementSurface,
                      prepared.preparationID == ready.preparationID,
                      let surface = hit.entity.components[WaterSurfaceHitComponent.self] as? WaterSurfaceHitComponent,
                      surface.preparationID == ready.preparationID,
                      simd_dot(hit.normal, hit.position - cameraPosition) < 0 else { continue }
            }
            if deck {
                // Railings, posts, crates, supports and the underside are not deck hits. They
                // must not mask the deck behind them, and they never become supports themselves.
                guard let prepared = resolved.entity.components[DeckPlacementSurface.self] as? DeckPlacementSurface,
                      prepared.preparationID == ready.preparationID,
                      let surface = hit.entity.components[DeckSurfaceHitComponent.self] as? DeckSurfaceHitComponent,
                      surface.preparationID == ready.preparationID,
                      simd_dot(hit.normal, hit.position - cameraPosition) < 0 else { continue }
            }
            let candidate = PlacementTargetPolicy.ObjectCandidate(position: hit.position, normal: hit.normal,
                                                                  worldTransform: translatedMatrix(hit.position),
                                                                  instanceID: resolved.component.instanceID,
                                                                  category: model.category, placementRole: model.placementRole,
                                                                  isWaterSurface: water, supportsPlacedAssets: model.supportsPlacedAssets,
                                                                  isDeckSurface: deck)
            // Stop at foreground geometry even if the normal or metadata makes it ineligible.
            return PlacementTargetPolicy.objectTarget(from: candidate, pendingRole: pendingModel?.placementRole,
                                                       pendingSnap: pendingModel?.snapBehavior) == nil ? nil : candidate
        }
        return nil
    }

    private static func translatedMatrix(_ position: SIMD3<Float>) -> simd_float4x4 {
        var transform = matrix_identity_float4x4
        transform.columns.3 = SIMD4<Float>(position, 1)
        return transform
    }

    private func realWorldPlaneTarget(at point: CGPoint, in arView: ARView, alignment: ARRaycastQuery.TargetAlignment) -> PlacementTarget? {
        guard let query = arView.makeRaycastQuery(from: point, allowing: .estimatedPlane, alignment: alignment),
              let result = arView.session.raycast(query).first else { return nil }
        let position = SIMD3<Float>(result.worldTransform.columns.3.x,
                                    result.worldTransform.columns.3.y,
                                    result.worldTransform.columns.3.z)
        let normal = SIMD3<Float>(result.worldTransform.columns.1.x,
                                  result.worldTransform.columns.1.y,
                                  result.worldTransform.columns.1.z)
        guard position.allFinite, normal.allFinite, simd_length(normal) > 0 else { return nil }
        return PlacementTarget(worldPosition: position,
                               worldTransform: result.worldTransform,
                               surfaceNormal: simd_normalize(normal),
                               source: .arPlane,
                               supportingObjectID: nil)
    }

    private func clearTarget() {
        placementTarget = nil
        indicator.isEnabled = false
    }
}

final class PlacementIndicatorEntity: Entity, HasModel {
    required init() {
        super.init()
        let mesh = MeshResource.generatePlane(width: 0.18, depth: 0.18)
        let material = SimpleMaterial(color: UIColor.systemTeal.withAlphaComponent(0.65), roughness: 0.35, isMetallic: false)
        self.model = ModelComponent(mesh: mesh, materials: [material])
        self.name = "native-placement-indicator"
    }
}

/// Ephemeral rendering only: these entities have no collisions and are never registered as world assets.
final class GridVisualController {
    private let grid = Entity()
    private let footprintMarker = ModelEntity()
    private let assetOutline = Entity()
    private let temporaryAnchor = AnchorEntity(world: SIMD3<Float>(0, 0, 0))
    private var renderedSettings: GridSettings?
    private var renderedFootprintDimensions: SIMD2<Float>?
    private var renderedOutlineDimensions: SIMD2<Float>?

    init() {
        grid.name = "build-grid-overlay"
        footprintMarker.name = "temporary-grid-footprint-marker"
        assetOutline.name = "temporary-asset-size-outline"
        temporaryAnchor.name = "temporary-grid-preview-anchor"
    }

    func showGrid(settings: GridSettings, root: Entity?, candidateWorldTransform: simd_float4x4, in arView: ARView) {
        if renderedSettings != settings { rebuildGrid(settings: settings); renderedSettings = settings }
        if let root {
            if grid.parent !== root { grid.removeFromParent(); root.addChild(grid) }
            grid.transform = .identity
            temporaryAnchor.removeFromParent()
        } else {
            if temporaryAnchor.scene == nil { arView.scene.addAnchor(temporaryAnchor) }
            temporaryAnchor.transform.matrix = candidateWorldTransform
            if grid.parent !== temporaryAnchor { grid.removeFromParent(); temporaryAnchor.addChild(grid) }
            grid.transform = .identity
        }
        grid.isEnabled = true
    }

    func showPreview(result: GridSnapResult, settings: GridSettings, visualBounds: SIMD2<Float>?, footprint: GridFootprint, showsFootprint: Bool,
                     root: Entity?, rootWorldTransform: simd_float4x4, in arView: ARView) {
        if showsFootprint, let dimensions = GuideGeometry.gridMarkerDimensions(footprint: footprint, cellSizeMeters: settings.cellSizeMeters) {
            if renderedFootprintDimensions != dimensions {
                footprintMarker.model = ModelComponent(mesh: .generatePlane(width: dimensions.x, depth: dimensions.y), materials: [UnlitMaterial(color: UIColor.systemGreen.withAlphaComponent(0.24))])
                renderedFootprintDimensions = dimensions
            }
            footprintMarker.isEnabled = true
        } else { footprintMarker.isEnabled = false }
        rebuildAssetOutline(dimensions: visualBounds)
        let previewEntities = [footprintMarker, assetOutline]
        if let root {
            for entity in previewEntities where entity.parent !== root { entity.removeFromParent(); root.addChild(entity) }
        } else {
            if temporaryAnchor.scene == nil { arView.scene.addAnchor(temporaryAnchor) }
            temporaryAnchor.transform.matrix = rootWorldTransform
            for entity in previewEntities where entity.parent !== temporaryAnchor { entity.removeFromParent(); temporaryAnchor.addChild(entity) }
        }
        footprintMarker.transform = result.transform
        footprintMarker.scale = .one
        footprintMarker.position.y += 0.002
        assetOutline.transform = result.transform
        assetOutline.position.y += 0.004
    }

    func hideGrid() { grid.isEnabled = false; temporaryAnchor.removeFromParent() }
    func hidePreview() { footprintMarker.isEnabled = false; assetOutline.isEnabled = false }

    private func rebuildAssetOutline(dimensions: SIMD2<Float>?) {
        if renderedOutlineDimensions == dimensions { assetOutline.isEnabled = dimensions != nil; return }
        for child in assetOutline.children { child.removeFromParent() }
        guard let dimensions, GuideGeometry.validVisualDimensions(dimensions) else {
            renderedOutlineDimensions = nil; assetOutline.isEnabled = false; return
        }
        let thickness = max(min(dimensions.x, dimensions.y) * 0.012, 0.0012)
        let material = UnlitMaterial(color: UIColor.systemYellow.withAlphaComponent(0.82))
        let horizontal = MeshResource.generateBox(size: [dimensions.x, 0.0008, thickness])
        let vertical = MeshResource.generateBox(size: [thickness, 0.0008, dimensions.y])
        for z in [-dimensions.y / 2, dimensions.y / 2] {
            let edge = ModelEntity(mesh: horizontal, materials: [material]); edge.position.z = z; assetOutline.addChild(edge)
        }
        for x in [-dimensions.x / 2, dimensions.x / 2] {
            let edge = ModelEntity(mesh: vertical, materials: [material]); edge.position.x = x; assetOutline.addChild(edge)
        }
        renderedOutlineDimensions = dimensions
        assetOutline.isEnabled = true
    }

    private func rebuildGrid(settings: GridSettings) {
        for child in grid.children { child.removeFromParent() }
        let radius = settings.visibleRadiusInCells
        let extent = Float(radius * 2) * settings.cellSizeMeters
        let thickness = max(settings.cellSizeMeters * 0.012, 0.0008)
        for index in -radius...radius {
            let coordinate = Float(index) * settings.cellSizeMeters
            let color = index == 0 ? UIColor.systemTeal.withAlphaComponent(0.78) : UIColor.white.withAlphaComponent(0.34)
            let material = UnlitMaterial(color: color)
            let xLine = ModelEntity(mesh: .generateBox(size: [thickness, 0.0005, extent]), materials: [material])
            xLine.position.x = coordinate
            let zLine = ModelEntity(mesh: .generateBox(size: [extent, 0.0005, thickness]), materials: [material])
            zLine.position.z = coordinate
            grid.addChild(xLine); grid.addChild(zLine)
        }
    }
}

#if DEBUG
/// Captured with the guide solution; logging occurs once on confirmation, never every frame.
struct PlacementHeightDiagnostics {
    var supportingAssetID: String?
    var collisionWorldPosition: SIMD3<Float>?
    var collisionWorldNormal: SIMD3<Float>?
    var collisionLocalPosition: SIMD3<Float>?
    var supportingBoundsY: SIMD2<Float>?
    var hitWorldPosition: SIMD3<Float> = .zero
    var hitWorldNormal: SIMD3<Float> = .zero
    var hitLocalPosition: SIMD3<Float> = .zero
    var pendingHeightOffset: Float = 0

    func log(solution: PendingPlacementSolution, preparedMinimumY: Float?, placed: Entity, buildRoot: Entity) {
        let bottom = placed.visualBounds(relativeTo: buildRoot).min.y
        print("PLACEMENT_HEIGHT asset=\(solution.selectedAssetID) support=\(supportingAssetID ?? "none") source=\(solution.targetSource) " +
              "collisionWorld=\(String(describing: collisionWorldPosition)) collisionWorldY=\(String(describing: collisionWorldPosition?.y)) collisionNormal=\(String(describing: collisionWorldNormal)) " +
              "surfaceWorld=\(hitWorldPosition) surfaceWorldY=\(hitWorldPosition.y) normal=\(hitWorldNormal) " +
              "collisionLocal=\(String(describing: collisionLocalPosition)) hitLocal=\(hitLocalPosition) supportBoundsLocalY=\(String(describing: supportingBoundsY)) " +
              "resolvedLocalY=\(solution.rootLocalTransform.translation.y) offset=\(pendingHeightOffset) " +
              "preparedMinY=\(String(describing: preparedMinimumY)) registeredRootLocalY=\(placed.position.y) visibleBottomLocalY=\(bottom)")
    }
}
#endif

/// Transient readiness only; no support relationship or saved-world schema field is introduced.
struct PlacementSupportCollision: Component {
    let preparationID: UUID
    var isReady: Bool
}

/// Conversion runs once at placement/restore. Accurate shapes are retained by CollisionComponent.
enum PlacementCollisionGeometry {
    static func prepare(_ entity: Entity, category: ModelCategory, role: PlacementRole, supportsPlacedAssets: Bool = false) {
        entity.generateCollisionShapes(recursive: true)
        let water = PlacementTargetPolicy.isWaterSupport(category: category, placementRole: role)
        let deck = PlacementTargetPolicy.isStructureSupport(placementRole: role, supportsPlacedAssets: supportsPlacedAssets)
        guard water || deck || PlacementTargetPolicy.isSupportCapable(category: category, placementRole: role) else { return }
        let id = UUID()
        entity.components.set(PlacementSupportCollision(preparationID: id, isReady: false))
        Task { @MainActor [weak entity] in
            guard let entity else { return }
            _ = await prepareSupport(entity, preparationID: id, water: water, deck: deck)
        }
    }

    @MainActor
    @discardableResult
    static func prepareSupport(_ root: Entity, preparationID: UUID = UUID(), water: Bool = false, deck: Bool = false) async -> Bool {
        if root.components[PlacementSupportCollision.self] == nil {
            root.components.set(PlacementSupportCollision(preparationID: preparationID, isReady: false))
        }
        guard (root.components[PlacementSupportCollision.self] as? PlacementSupportCollision)?.preparationID == preparationID,
              let parent = root.parent else { return false }
        var nodes: [Entity] = []
        @MainActor func collect(_ entity: Entity) {
            guard entity.isEnabled, entity.components[NonSelectableComponent.self] == nil,
                  entity.components[WaterSurfaceHitComponent.self] == nil,
                  entity.components[DeckSurfaceHitComponent.self] == nil else { return }
            nodes.append(entity)
            for child in entity.children { collect(child) }
        }
        collect(root)
        var replacements: [(Entity, ShapeResource)] = []
        do {
            if water {
                return try await prepareWater(root, nodes: nodes, parent: parent, preparationID: preparationID)
            }
            if deck {
                return try await prepareDeck(root, nodes: nodes, parent: parent, preparationID: preparationID)
            }
            for entity in nodes {
                if let model = entity.components[ModelComponent.self] as? ModelComponent,
                   model.mesh.contents.models.contains(where: { $0.parts.contains(where: { ($0.triangleIndices?.count ?? 0) >= 3 }) }) {
                    let shape = try await ShapeResource.generateStaticMesh(from: model.mesh)
                    replacements.append((entity, shape))
                }
            }
            guard !replacements.isEmpty, root.parent === parent,
                  (root.components[PlacementSupportCollision.self] as? PlacementSupportCollision)?.preparationID == preparationID else { return false }
            // Commit all native triangle shapes before allowing the root to become a target.
            for entity in nodes { entity.components.remove(CollisionComponent.self) }
            for (entity, shape) in replacements { entity.components.set(CollisionComponent(shapes: [shape])) }
            root.components.set(PlacementSupportCollision(preparationID: preparationID, isReady: true))
            return true
        } catch {
            print("Placement Surface Error: native mesh collision preparation failed for \(root.name): \(error.localizedDescription)")
            return false
        }
    }

    @MainActor
    private static func rootLocalTriangles(_ root: Entity, nodes: [Entity]) -> [WaterSurfaceGeometry.Triangle] {
        var triangles: [WaterSurfaceGeometry.Triangle] = []
        for node in nodes {
            guard let model = node.components[ModelComponent.self] as? ModelComponent else { continue }
            let contents = model.mesh.contents
            for instance in contents.instances {
                guard let mesh = contents.models[instance.model] else { continue }
                let matrix = node.transformMatrix(relativeTo: root) * instance.transform
                for part in mesh.parts {
                    guard let indices = part.triangleIndices?.elements else { continue }
                    let points = part.positions.elements.map { position -> SIMD3<Float> in
                        let p = matrix * SIMD4<Float>(position, 1)
                        return SIMD3(p.x, p.y, p.z)
                    }
                    for offset in stride(from: 0, to: indices.count - indices.count % 3, by: 3) {
                        let ids = [Int(indices[offset]), Int(indices[offset + 1]), Int(indices[offset + 2])]
                        guard ids.allSatisfy({ points.indices.contains($0) }) else { continue }
                        triangles.append(.init(a: points[ids[0]], b: points[ids[1]], c: points[ids[2]]))
                    }
                }
            }
        }
        return triangles
    }

    @MainActor
    private static func prepareWater(_ root: Entity, nodes: [Entity], parent: Entity, preparationID: UUID) async throws -> Bool {
        let triangles = rootLocalTriangles(root, nodes: nodes)
        guard let geometry = WaterSurfaceGeometry.select(from: triangles) else {
            print("Placement Surface Error: no supported water sheets in \(root.name)")
            return false
        }
        let points = geometry.triangles.flatMap { [$0.a, $0.b, $0.c] }
        var descriptor = MeshDescriptor(name: "water-placement-surface")
        descriptor.positions = MeshBuffers.Positions(points)
        descriptor.primitives = .triangles(points.indices.map { UInt32($0) })
        let mesh = try MeshResource.generate(from: [descriptor])
        let shape = try await ShapeResource.generateStaticMesh(from: mesh)
        guard root.parent === parent,
              (root.components[PlacementSupportCollision.self] as? PlacementSupportCollision)?.preparationID == preparationID else { return false }
        for child in root.children where child.components[WaterSurfaceHitComponent.self] != nil { child.removeFromParent() }
        let surface = Entity()
        surface.name = "water-placement-surface"
        surface.components.set(WaterSurfaceHitComponent(preparationID: preparationID))
        surface.components.set(CollisionComponent(shapes: [shape]))
        root.addChild(surface)
        root.components.set(WaterPlacementSurface(preparationID: preparationID, geometry: geometry))
        root.components.set(PlacementSupportCollision(preparationID: preparationID, isReady: true))
        return true
    }

    /// The deck helper is a separate, unrendered child built from the structure's own plank tops.
    /// The structure's selection collisions are kept; they are never deck supports.
    @MainActor
    private static func prepareDeck(_ root: Entity, nodes: [Entity], parent: Entity, preparationID: UUID) async throws -> Bool {
        guard let geometry = DeckSurfaceGeometry.select(from: rootLocalTriangles(root, nodes: nodes)) else {
            // Fail closed: no broad collider or bounds-top substitute.
            print("Placement Surface Error: no identifiable deck in \(root.name); deck placement stays disabled")
            return false
        }
        let points = geometry.triangles.flatMap { [$0.a, $0.b, $0.c] }
        var descriptor = MeshDescriptor(name: "deck-placement-surface")
        descriptor.positions = MeshBuffers.Positions(points)
        descriptor.primitives = .triangles(points.indices.map { UInt32($0) })
        let mesh = try MeshResource.generate(from: [descriptor])
        let shape = try await ShapeResource.generateStaticMesh(from: mesh)
        guard root.parent === parent,
              (root.components[PlacementSupportCollision.self] as? PlacementSupportCollision)?.preparationID == preparationID else { return false }
        for child in root.children where child.components[DeckSurfaceHitComponent.self] != nil { child.removeFromParent() }
        let surface = Entity()
        surface.name = "deck-placement-surface"
        surface.components.set(DeckSurfaceHitComponent(preparationID: preparationID))
        surface.components.set(CollisionComponent(shapes: [shape]))
        root.addChild(surface)
        root.components.set(DeckPlacementSurface(preparationID: preparationID, geometry: geometry))
        root.components.set(PlacementSupportCollision(preparationID: preparationID, isReady: true))
        return true
    }

}

/// An ordered native collision result, separated from ARView for policy regression tests.
struct PlacementSurfaceHit {
    let entity: Entity
    let position: SIMD3<Float>
    let normal: SIMD3<Float>
    let distance: Float
}

/// The helper has no rendering and covers only selected source triangles, never a bounds plane.
struct WaterSurfaceHitComponent: Component { let preparationID: UUID }
struct WaterPlacementSurface: Component {
    let preparationID: UUID
    let geometry: WaterSurfaceGeometry
}

/// Rebuilt on placement/restore, not serialized. Geometry is in the water root's authored local frame.
struct WaterSurfaceGeometry {
    struct Triangle {
        let a: SIMD3<Float>
        let b: SIMD3<Float>
        let c: SIMD3<Float>
    }
    let triangles: [Triangle]

    /// The seven current tiles have broad horizontal rest-pose sheets. Reject small decorative
    /// facets and the lowest broad sheet (underside), retaining actual triangulated outlines and
    /// higher pool sheets. Thresholds are relative to the mesh, independent of export units/scale.
    static func select(from triangles: [Triangle]) -> Self? {
        let points = triangles.flatMap { [$0.a, $0.b, $0.c] }
        guard let first = points.first, points.allSatisfy({ $0.allFinite }) else { return nil }
        var low = first, high = first
        for point in points { low = simd_min(low, point); high = simd_max(high, point) }
        let extent = high - low
        let span = max(extent.x, max(extent.y, extent.z))
        guard span.isFinite, span > 0 else { return nil }
        let tolerance = span * 0.00001
        var groups: [Int: (area: Float, triangles: [Triangle])] = [:]
        for triangle in triangles {
            let yMin = min(triangle.a.y, min(triangle.b.y, triangle.c.y))
            let yMax = max(triangle.a.y, max(triangle.b.y, triangle.c.y))
            let cross = simd_cross(triangle.b - triangle.a, triangle.c - triangle.a)
            let area = abs(cross.y) / 2
            guard yMax - yMin <= tolerance, area > span * span * 0.000000000001,
                  let key = Int(exactly: ((yMin - low.y) / tolerance).rounded()) else { continue }
            // Some authored underside/top sheets have inconsistent winding. Retained sheets are
            // always upward-facing collision triangles, without altering the visible source mesh.
            let upward = cross.y >= 0 ? triangle : Triangle(a: triangle.a, b: triangle.c, c: triangle.b)
            var group = groups[key] ?? (0, [])
            group.area += area; group.triangles.append(upward); groups[key] = group
        }
        guard let largestArea = groups.values.map({ $0.area }).max(), largestArea > 0 else { return nil }
        let broad = groups.keys.filter { (groups[$0]?.area ?? 0) >= largestArea * 0.20 }.sorted()
        // Fail closed for unsupported geometry; do not invent a waterline from visual bounds.
        guard broad.count >= 2 else { return nil }
        let bottom = groups[broad[0]]!.triangles
        let outline = boundary(of: bottom, tolerance: tolerance)
        let retained = broad.dropFirst().flatMap { key -> [Triangle] in
            let sheet = groups[key]!.triangles
            // The river has boolean wave cutouts in the top sheet. Fill those only when its
            // boundary contains EVERY exact underside outline edge; a smaller raised pool must
            // never expand to the tile's full footprint. The replacement stays within that outline.
            if !outline.isEmpty, groups[key]!.area < groups[broad[0]]!.area * 0.999,
               outline.isSubset(of: boundary(of: sheet, tolerance: tolerance)), let height = sheet.first?.a.y {
                return bottom.map { triangle in
                    Triangle(a: [triangle.a.x, height, triangle.a.z], b: [triangle.b.x, height, triangle.b.z],
                             c: [triangle.c.x, height, triangle.c.z])
                }
            }
            return sheet
        }
        return Self(triangles: retained)
    }

    private struct Vertex: Hashable, Comparable {
        let x: Int
        let z: Int
        static func < (lhs: Self, rhs: Self) -> Bool { lhs.x == rhs.x ? lhs.z < rhs.z : lhs.x < rhs.x }
    }
    private struct Edge: Hashable { let a: Vertex; let b: Vertex }

    private static func boundary(of triangles: [Triangle], tolerance: Float) -> Set<Edge> {
        var counts: [Edge: Int] = [:]
        for triangle in triangles {
            let vertices = [triangle.a, triangle.b, triangle.c].compactMap { point -> Vertex? in
                guard let x = Int(exactly: (point.x / tolerance).rounded()),
                      let z = Int(exactly: (point.z / tolerance).rounded()) else { return nil }
                return Vertex(x: x, z: z)
            }
            guard vertices.count == 3 else { return [] }
            for index in 0..<3 {
                let a = vertices[index], b = vertices[(index + 1) % 3]
                let edge = Edge(a: min(a, b), b: max(a, b))
                counts[edge, default: 0] += 1
            }
        }
        return Set(counts.filter { $0.value == 1 }.map { $0.key })
    }

    /// At the final snapped X/Z, intersect only these triangles in build-root-local space. The
    /// highest covered sheet is the visible surface here (e.g. a raised pool over a base sheet).
    func height(at point: SIMD2<Float>, supportToBuildRoot matrix: simd_float4x4) -> Float? {
        guard point.x.isFinite, point.y.isFinite else { return nil }
        func converted(_ position: SIMD3<Float>) -> SIMD3<Float> {
            let p = matrix * SIMD4<Float>(position, 1)
            return SIMD3(p.x, p.y, p.z)
        }
        var result: Float?
        for triangle in triangles {
            let a = converted(triangle.a), b = converted(triangle.b), c = converted(triangle.c)
            let normal = simd_cross(b - a, c - a), length = simd_length(normal)
            guard a.allFinite, b.allFinite, c.allFinite, length.isFinite, length > 0,
                  normal.y / length >= PlacementTargetPolicy.minimumUpwardNormalDot else { continue }
            let v0 = SIMD2(b.x - a.x, b.z - a.z), v1 = SIMD2(c.x - a.x, c.z - a.z)
            let delta = point - SIMD2(a.x, a.z)
            let denominator = v0.x * v1.y - v0.y * v1.x
            guard denominator.isFinite, denominator != 0 else { continue }
            let u = (delta.x * v1.y - delta.y * v1.x) / denominator
            let v = (v0.x * delta.y - v0.y * delta.x) / denominator
            guard u >= -0.00001, v >= -0.00001, u + v <= 1.00001 else { continue }
            let y = a.y + u * (b.y - a.y) + v * (c.y - a.y)
            guard y.isFinite else { continue }
            result = max(result ?? y, y)
        }
        return result
    }

    func resolving(_ contact: Transform, supportToBuildRoot matrix: simd_float4x4) -> Transform? {
        guard VerticalAdjustment.isFinite(contact),
              let y = height(at: [contact.translation.x, contact.translation.z], supportToBuildRoot: matrix) else { return nil }
        var resolved = contact
        resolved.translation.y = y
        return resolved
    }
}

/// A short-lived guide capture, never an object-to-object parent or persistent support relation.
struct WaterPlacementSnapshot {
    let instanceID: UUID
    let preparationID: UUID
    let supportTransform: simd_float4x4

    func isCurrent(_ entity: Entity) -> Bool {
        guard let surface = entity.components[WaterPlacementSurface.self] as? WaterPlacementSurface,
              surface.preparationID == preparationID else { return false }
        let current = entity.transform.matrix
        return current.columns.0 == supportTransform.columns.0 && current.columns.1 == supportTransform.columns.1
            && current.columns.2 == supportTransform.columns.2 && current.columns.3 == supportTransform.columns.3
    }
}

/// Unrendered deck helper and its geometry, rebuilt on placement/restore and never serialized.
struct DeckSurfaceHitComponent: Component { let preparationID: UUID }
struct DeckPlacementSurface: Component {
    let preparationID: UUID
    let geometry: DeckSurfaceGeometry
}

/// The walkable top of an opted-in structure, in the structure root's authored local frame.
///
/// The deck is the single upward-facing horizontal sheet that clearly dominates the model: at
/// least twice the area of any other upward sheet, and at least a quarter of the model's
/// horizontal footprint. On the Dock these are the plank tops. Railings, posts, crates and the
/// frame lie at other heights, and undersides face down, so none is selected. Narrow plank
/// gaps are closed on a fine raster of the sheet itself. The outer edge stays within half a
/// raster cell of the planks, and larger holes (where fixtures stand) remain holes. If no
/// sheet qualifies, selection fails and the structure offers no deck.
struct DeckSurfaceGeometry {
    typealias Triangle = WaterSurfaceGeometry.Triangle
    /// Upward, horizontal, at `deckHeight`, covering only the (gap-closed) plank tops.
    let triangles: [Triangle]
    let deckHeight: Float

    static let rasterCellsAlongDeck = 256
    /// Gaps up to about 2 × this many cells (under 2% of the deck's length) are closed.
    static let gapClosingCells = 2

    static func select(from triangles: [Triangle]) -> Self? {
        let points = triangles.flatMap { [$0.a, $0.b, $0.c] }
        guard let first = points.first, points.allSatisfy({ $0.x.isFinite && $0.y.isFinite && $0.z.isFinite }) else { return nil }
        var low = first, high = first
        for point in points { low = simd_min(low, point); high = simd_max(high, point) }
        let extent = high - low
        let span = max(extent.x, max(extent.y, extent.z))
        guard span.isFinite, span > 0 else { return nil }
        let tolerance = span * 0.00001
        var groups: [Int: (area: Float, triangles: [Triangle])] = [:]
        for triangle in triangles {
            let yMin = min(triangle.a.y, min(triangle.b.y, triangle.c.y))
            let yMax = max(triangle.a.y, max(triangle.b.y, triangle.c.y))
            // Authored winding decides facing: undersides and downward faces are excluded.
            let area = simd_cross(triangle.b - triangle.a, triangle.c - triangle.a).y / 2
            guard yMax - yMin <= tolerance, area > span * span * 0.000000000001,
                  let key = Int(exactly: ((yMin - low.y) / tolerance).rounded()) else { continue }
            var group = groups[key] ?? (0, [])
            group.area += area; group.triangles.append(triangle); groups[key] = group
        }
        let ranked = groups.sorted { $0.value.area > $1.value.area }
        guard let deck = ranked.first, deck.value.area > 0,
              deck.value.area >= 2 * (ranked.dropFirst().first?.value.area ?? 0),
              deck.value.area >= 0.25 * extent.x * extent.z else { return nil }
        let sheet = deck.value.triangles
        let height = sheet.flatMap { [$0.a.y, $0.b.y, $0.c.y] }.reduce(0, +) / Float(sheet.count * 3)

        var deckLow = SIMD2<Float>(sheet[0].a.x, sheet[0].a.z), deckHigh = deckLow
        for triangle in sheet {
            for p in [triangle.a, triangle.b, triangle.c] {
                deckLow = simd_min(deckLow, [p.x, p.z]); deckHigh = simd_max(deckHigh, [p.x, p.z])
            }
        }
        let size = deckHigh - deckLow
        let cell = max(size.x, size.y) / Float(rasterCellsAlongDeck)
        guard cell.isFinite, cell > 0 else { return nil }
        let columns = max(1, Int((size.x / cell).rounded(.up))), rows = max(1, Int((size.y / cell).rounded(.up)))
        var covered = [Bool](repeating: false, count: columns * rows)
        for triangle in sheet {
            let a = SIMD2<Float>(triangle.a.x, triangle.a.z), b = SIMD2<Float>(triangle.b.x, triangle.b.z), c = SIMD2<Float>(triangle.c.x, triangle.c.z)
            let v0 = b - a, v1 = c - a
            let denominator = v0.x * v1.y - v0.y * v1.x
            guard denominator != 0 else { continue }
            let lo = simd_min(a, simd_min(b, c)) - deckLow, hi = simd_max(a, simd_max(b, c)) - deckLow
            let x0 = max(0, Int(lo.x / cell)), x1 = min(columns - 1, Int(hi.x / cell))
            let z0 = max(0, Int(lo.y / cell)), z1 = min(rows - 1, Int(hi.y / cell))
            guard x0 <= x1, z0 <= z1 else { continue }
            for row in z0...z1 {
                for column in x0...x1 {
                    let delta = deckLow + SIMD2(Float(column) + 0.5, Float(row) + 0.5) * cell - a
                    let u = (delta.x * v1.y - delta.y * v1.x) / denominator
                    let v = (v0.x * delta.y - v0.y * delta.x) / denominator
                    if u >= -0.00001, v >= -0.00001, u + v <= 1.00001 { covered[row * columns + column] = true }
                }
            }
        }
        // Morphological closing (dilate, then erode) fills plank gaps but not fixture holes.
        func morph(_ input: [Bool], dilate: Bool) -> [Bool] {
            let k = gapClosingCells
            var output = input
            for row in 0..<rows {
                for column in 0..<columns {
                    var any = false, all = true
                    for dz in -k...k {
                        for dx in -k...k {
                            let r = row + dz, c = column + dx
                            let value = r >= 0 && r < rows && c >= 0 && c < columns && input[r * columns + c]
                            any = any || value; all = all && value
                        }
                    }
                    output[row * columns + column] = dilate ? any : (input[row * columns + column] || all)
                }
            }
            return output
        }
        let closed = morph(morph(covered, dilate: true), dilate: false)
        var result: [Triangle] = []
        for row in 0..<rows {
            var column = 0
            while column < columns {
                guard closed[row * columns + column] else { column += 1; continue }
                let start = column
                while column < columns, closed[row * columns + column] { column += 1 }
                let x0 = deckLow.x + Float(start) * cell, x1 = deckLow.x + Float(column) * cell
                let z0 = deckLow.y + Float(row) * cell, z1 = deckLow.y + Float(row + 1) * cell
                let a = SIMD3<Float>(x0, height, z0), b = SIMD3<Float>(x0, height, z1)
                let c = SIMD3<Float>(x1, height, z0), d = SIMD3<Float>(x1, height, z1)
                result += [Triangle(a: a, b: b, c: c), Triangle(a: c, b: b, c: d)]
            }
        }
        guard !result.isEmpty else { return nil }
        return Self(triangles: result, deckHeight: height)
    }

    /// Deck height at a build-root-local X/Z (the final snapped point in Grid), or nil off the deck.
    func height(at point: SIMD2<Float>, supportToBuildRoot matrix: simd_float4x4) -> Float? {
        WaterSurfaceGeometry(triangles: triangles).height(at: point, supportToBuildRoot: matrix)
    }

    func resolving(_ contact: Transform, supportToBuildRoot matrix: simd_float4x4) -> Transform? {
        WaterSurfaceGeometry(triangles: triangles).resolving(contact, supportToBuildRoot: matrix)
    }
}

/// A short-lived guide capture of the supporting Dock, never a parent or persistent relation.
struct DeckPlacementSnapshot {
    let instanceID: UUID
    let preparationID: UUID
    let supportTransform: simd_float4x4

    func isCurrent(_ entity: Entity) -> Bool {
        guard let surface = entity.components[DeckPlacementSurface.self] as? DeckPlacementSurface,
              surface.preparationID == preparationID else { return false }
        let current = entity.transform.matrix
        return current.columns.0 == supportTransform.columns.0 && current.columns.1 == supportTransform.columns.1
            && current.columns.2 == supportTransform.columns.2 && current.columns.3 == supportTransform.columns.3
    }
}
