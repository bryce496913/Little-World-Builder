import XCTest
import Combine
import UIKit
import simd
import RealityKit
@testable import Little_World_Builder

final class Little_World_BuilderTests: XCTestCase {
    private func registeredObject(id: String, name: String, in manager: WorldManager, root: Entity) -> (UUID, ModelEntity) {
        let entry = AssetManifestEntry(id: id, fileName: "\(id).usdz", displayName: name, category: id == "tree" ? .trees : (id == "whale" ? .creatures : .land), thumbnailFileName: "\(id).png", defaultScale: 1, rotationXDegrees: 0, placementRole: id == "tree" ? .tree : (id == "whale" ? .creature : .base), gridFootprint: .init(width: 1, depth: 1), snapBehavior: .ground)
        let model = Model(entry: entry, assetURL: URL(fileURLWithPath: entry.fileName))
        let entity = ModelEntity(mesh: .generateBox(size: 0.1)); root.addChild(entity)
        let instanceID = UUID(); manager.register(entity, model: model, instanceID: instanceID)
        return (instanceID, entity)
    }

    private func activeManager() -> (WorldManager, Entity) {
        let manager = WorldManager(); let root = Entity()
        let anchor = AnchorEntity(); anchor.addChild(root); manager.activate(anchor: anchor, buildRoot: root)
        return (manager, root)
    }

    func testRootAndChildMeshResolveToRegisteredBuildRootObject() throws {
        let (manager, buildRoot) = activeManager()
        let (id, root) = registeredObject(id: "tree", name: "Tree", in: manager, root: buildRoot)
        let child = ModelEntity(mesh: .generateBox(size: 0.02)); root.addChild(child)
        XCTAssertTrue(try XCTUnwrap(PlacedObjectResolver.registeredRoot(from: root, buildRoot: buildRoot)).entity === root)
        let childResult = try XCTUnwrap(PlacedObjectResolver.registeredRoot(from: child, buildRoot: buildRoot))
        XCTAssertTrue(childResult.entity === root); XCTAssertEqual(childResult.component.instanceID, id)
    }

    func testTreeIslandAndWhaleAreSelectedByStableIdentity() {
        let (manager, root) = activeManager()
        for (asset, name) in [("tree", "Tree"), ("floating_island", "Floating Island"), ("whale", "Whale")] {
            let (id, _) = registeredObject(id: asset, name: name, in: manager, root: root)
            XCTAssertTrue(manager.select(instanceID: id))
            XCTAssertEqual(manager.interactionState.selection, .init(instanceID: id, catalogAssetID: asset))
        }
    }

    func testTemporaryGridAndSelectionOutlinesAreIgnored() {
        let (_, root) = activeManager()
        for name in ["temporary-placement-guide", "build-grid-overlay", "selection-outline"] {
            let visual = Entity(); visual.name = name; visual.components.set(NonSelectableComponent()); root.addChild(visual)
            XCTAssertNil(PlacedObjectResolver.registeredRoot(from: visual, buildRoot: root))
        }
    }

    func testEntityOutsideBuildRootIsIgnored() {
        let (manager, root) = activeManager()
        let otherRoot = Entity()
        let (_, entity) = registeredObject(id: "tree", name: "Tree", in: manager, root: otherRoot)
        XCTAssertNil(PlacedObjectResolver.registeredRoot(from: entity, buildRoot: root))
    }

    func testSelectionSwitchEmptyTapAndPlacementTransitions() {
        let (manager, root) = activeManager()
        let (first, _) = registeredObject(id: "tree", name: "Tree", in: manager, root: root)
        let (second, _) = registeredObject(id: "whale", name: "Whale", in: manager, root: root)
        XCTAssertTrue(manager.select(instanceID: first)); XCTAssertTrue(manager.select(instanceID: second))
        XCTAssertEqual(manager.interactionState.selection?.instanceID, second)
        manager.clearSelection(); XCTAssertEqual(manager.interactionState, .browse)
        XCTAssertTrue(manager.select(instanceID: first)); manager.beginPlacingAsset(catalogAssetID: "whale")
        XCTAssertEqual(manager.interactionState, .placingAsset(catalogAssetID: "whale")); XCTAssertNil(manager.interactionState.selection)
    }

    func testDeleteSelectedRemovesOnlySelectionAndClearsEdit() {
        let (manager, root) = activeManager()
        let (selected, selectedEntity) = registeredObject(id: "tree", name: "Tree", in: manager, root: root)
        let (other, otherEntity) = registeredObject(id: "whale", name: "Whale", in: manager, root: root)
        manager.select(instanceID: selected)
        XCTAssertTrue(manager.removeSelected()); XCTAssertNil(selectedEntity.parent)
        XCTAssertNotNil(otherEntity.parent); XCTAssertNotNil(manager.record(for: other)); XCTAssertEqual(manager.interactionState, .browse)
        XCTAssertFalse(manager.removeSelected())
    }

    func testWorldResetClearsSelection() {
        let (manager, root) = activeManager()
        let (id, _) = registeredObject(id: "tree", name: "Tree", in: manager, root: root)
        manager.select(instanceID: id); manager.resetActiveWorld()
        XCTAssertEqual(manager.interactionState, .browse); XCTAssertNil(manager.entity(for: id)); XCTAssertNil(manager.buildRoot)
    }

    func testRotationAndScaleAffectOnlySelectedRootAndNeverChildLocalTransform() {
        let (manager, root) = activeManager()
        let (selectedID, selected) = registeredObject(id: "whale", name: "Whale", in: manager, root: root)
        let (_, other) = registeredObject(id: "tree", name: "Tree", in: manager, root: root)
        let child = Entity(); child.position = [0.02, 0.03, 0.04]; selected.addChild(child)
        let childBefore = child.transform; let otherBefore = other.transform
        manager.select(instanceID: selectedID)
        selected.transform = SelectionTransformEditor.rotated(selected.transform, radians: .pi / 4)
        selected.transform = SelectionTransformEditor.scaled(selected.transform, factor: 1.5)
        XCTAssertEqual(selected.scale, SIMD3<Float>(repeating: 1.5)); XCTAssertNotEqual(selected.orientation.vector, SIMD4<Float>(0, 0, 0, 1))
        XCTAssertEqual(other.position, otherBefore.translation); XCTAssertEqual(other.scale, otherBefore.scale); XCTAssertEqual(other.orientation.vector, otherBefore.rotation.vector)
        XCTAssertEqual(child.position, childBefore.translation); XCTAssertEqual(child.scale, childBefore.scale); XCTAssertEqual(child.orientation.vector, childBefore.rotation.vector)
    }

    func testVerticalAdjustmentUsesExactStepsAndHandlesSignedHeights() throws {
        var transform = Transform(translation: [1, -0.03, 3])
        transform = try XCTUnwrap(VerticalAdjustment.applying(.raise, to: transform))
        XCTAssertEqual(transform.translation.y, -0.01, accuracy: 0.000001)
        transform = try XCTUnwrap(VerticalAdjustment.applying(.raise, to: transform))
        XCTAssertEqual(transform.translation.y, 0.01, accuracy: 0.000001)
        transform.translation.y = 0.03
        transform = try XCTUnwrap(VerticalAdjustment.applying(.lower, to: transform))
        XCTAssertEqual(transform.translation.y, 0.01, accuracy: 0.000001)
        XCTAssertEqual(VerticalAdjustmentConfiguration.stepMeters, 0.02)
    }

    func testHeightAdjustmentChangesOnlySelectedRootYAndPreservesTransformAndChildren() throws {
        let (manager, root) = activeManager()
        let (selectedID, selected) = registeredObject(id: "tree", name: "Tree", in: manager, root: root)
        let (_, other) = registeredObject(id: "whale", name: "Whale", in: manager, root: root)
        let child = Entity(); child.transform = Transform(scale: [0.2, 0.3, 0.4], rotation: simd_quatf(angle: 0.4, axis: [1, 0, 0]), translation: [4, 5, 6]); selected.addChild(child)
        selected.transform = Transform(scale: [0.7, 0.8, 0.9], rotation: simd_quatf(angle: 0.6, axis: [0, 1, 0]), translation: [1, 2, 3])
        let selectedBefore = selected.transform; let childBefore = child.transform; let otherBefore = other.transform

        XCTAssertTrue(manager.select(instanceID: selectedID))
        XCTAssertTrue(manager.adjustSelectedHeight(.raise))
        XCTAssertEqual(selected.position.x, 1, accuracy: 0.000001)
        XCTAssertEqual(selected.position.y, 2.02, accuracy: 0.000001)
        XCTAssertEqual(selected.position.z, 3, accuracy: 0.000001)
        XCTAssertEqual(selected.orientation.vector, selectedBefore.rotation.vector)
        XCTAssertEqual(selected.scale, selectedBefore.scale)
        XCTAssertEqual(child.position, childBefore.translation)
        XCTAssertEqual(child.orientation.vector, childBefore.rotation.vector)
        XCTAssertEqual(child.scale, childBefore.scale)
        XCTAssertEqual(other.position, otherBefore.translation)
        XCTAssertEqual(other.orientation.vector, otherBefore.rotation.vector)
        XCTAssertEqual(other.scale, otherBefore.scale)
        XCTAssertTrue(child.parent === selected)
        XCTAssertTrue(selected.parent === root)
    }

    func testOneStepHeightUndoPreservesCurrentRotationAndScale() {
        let (manager, root) = activeManager()
        let (id, selected) = registeredObject(id: "tree", name: "Tree", in: manager, root: root)
        selected.position = [1, 0.4, 3]
        manager.select(instanceID: id)
        XCTAssertTrue(manager.adjustSelectedHeight(.lower))
        selected.orientation = simd_quatf(angle: 0.8, axis: [0, 1, 0])
        selected.scale = [1.2, 1.3, 1.4]
        let rotation = selected.orientation; let scale = selected.scale
        XCTAssertTrue(manager.undoSelectedHeightAdjustment())
        XCTAssertEqual(selected.position.y, 0.4, accuracy: 0.000001)
        XCTAssertEqual(selected.orientation.vector, rotation.vector)
        XCTAssertEqual(selected.scale, scale)
        XCTAssertFalse(manager.heightAdjustmentState.canUndo)
        XCTAssertFalse(manager.undoSelectedHeightAdjustment())
    }

    func testSelectingAnotherEntityAndWorldResetClearHeightUndo() {
        let (manager, root) = activeManager()
        let (first, _) = registeredObject(id: "tree", name: "Tree", in: manager, root: root)
        let (second, _) = registeredObject(id: "whale", name: "Whale", in: manager, root: root)
        manager.select(instanceID: first); manager.adjustSelectedHeight(.raise)
        XCTAssertTrue(manager.heightAdjustmentState.canUndo)
        manager.select(instanceID: second)
        XCTAssertFalse(manager.heightAdjustmentState.canUndo)
        manager.adjustSelectedHeight(.lower); manager.resetActiveWorld()
        XCTAssertEqual(manager.heightAdjustmentState, .inactive)
    }

    func testInvalidHeightAndNonDirectRegisteredRootAreRejectedSafely() {
        let (manager, root) = activeManager()
        let (id, selected) = registeredObject(id: "tree", name: "Tree", in: manager, root: root)
        selected.position.y = .nan
        manager.select(instanceID: id)
        XCTAssertFalse(manager.heightAdjustmentState.canAdjust)
        XCTAssertFalse(manager.adjustSelectedHeight(.raise))
        XCTAssertTrue(selected.position.y.isNaN)

        selected.position.y = 0
        let intermediate = Entity(); root.addChild(intermediate); intermediate.addChild(selected)
        XCTAssertFalse(manager.adjustSelectedHeight(.raise))
        XCTAssertNil(manager.interactionState.selection)
    }

    func testAdjustedHeightRoundTripsThroughSchemaV2WithoutChangingScale() throws {
        let (manager, root) = activeManager()
        let (id, selected) = registeredObject(id: "tree", name: "Tree", in: manager, root: root)
        selected.transform = Transform(scale: [0.5, 0.5, 0.5], rotation: simd_quatf(angle: 0.3, axis: [0, 1, 0]), translation: [1, 0.11, 2])
        manager.select(instanceID: id); manager.adjustSelectedHeight(.raise)
        let world = try XCTUnwrap(ScenePersistenceHelper.makeWorld(from: manager))
        let decoded = try JSONDecoder().decode(SavedWorld.self, from: JSONEncoder().encode(world))
        let saved = try XCTUnwrap(decoded.placedAssets.first)
        XCTAssertEqual(decoded.schemaVersion, 2)
        XCTAssertEqual(saved.localTransform.position.y, 0.13, accuracy: 0.000001)
        XCTAssertEqual(saved.localTransform.scale, .init(x: 0.5, y: 0.5, z: 0.5))
        XCTAssertEqual(saved.localTransform.realityKitTransform.scale, selected.scale)
        XCTAssertEqual(saved.localTransform.realityKitTransform.rotation.vector, selected.orientation.vector)
    }

    func testPlacedRootTransformsSurviveFullSaveJSONRestoreAndRegistration() throws {
        let (sourceManager, sourceRoot) = activeManager()
        let specifications: [(String, String, SIMD3<Float>, Float, SIMD3<Float>)] = [
            ("island", "Island", [0.31, 0.00, -0.27], 0.17, [0.9, 1.1, 1.0]),
            ("tree", "Tree", [-0.14, 0.18, 0.33], -0.41, [0.55, 0.62, 0.58]),
            ("birds", "Birds", [0.22, 0.42, 0.11], 0.73, [1.2, 0.8, 1.1]),
            ("fish", "Fish", [-0.37, -0.06, -0.19], -0.29, [0.7, 0.75, 0.8])
        ]
        for (id, name, position, angle, scale) in specifications {
            let (_, entity) = registeredObject(id: id, name: name, in: sourceManager, root: sourceRoot)
            entity.transform = Transform(scale: scale,
                                         rotation: simd_quatf(angle: angle, axis: simd_normalize(SIMD3<Float>(1, 2, 3))),
                                         translation: position)
        }

        let encoded = try JSONEncoder().encode(try XCTUnwrap(ScenePersistenceHelper.makeWorld(from: sourceManager)))
        let decoded = try JSONDecoder().decode(SavedWorld.self, from: encoded)
        XCTAssertEqual(decoded.schemaVersion, 2)

        let (restoredManager, restoredRoot) = activeManager()
        for saved in decoded.placedAssets {
            let clone = ModelEntity(mesh: .generateBox(size: 0.1)).clone(recursive: true)
            restoredRoot.addChild(clone)
            clone.generateCollisionShapes(recursive: true)
            XCTAssertTrue(SavedPlacedAssetRestorer.apply(saved, to: clone, under: restoredRoot))
            let model = placementModel(id: saved.catalogAssetID)
            restoredManager.register(clone, model: model, instanceID: saved.id,
                                     displayName: saved.displayName, category: saved.category)

            XCTAssertTrue(clone.parent === restoredRoot)
            XCTAssertEqual(clone.position.x, saved.localTransform.position.x, accuracy: 0.000001)
            XCTAssertEqual(clone.position.y, saved.localTransform.position.y, accuracy: 0.000001)
            XCTAssertEqual(clone.position.z, saved.localTransform.position.z, accuracy: 0.000001)
            XCTAssertEqual(clone.orientation.vector, saved.localTransform.rotation.simd.vector)
            XCTAssertEqual(clone.scale, saved.localTransform.scale.simd)
            XCTAssertEqual(try XCTUnwrap(restoredManager.entity(for: saved.id)).position.y,
                           saved.localTransform.position.y, accuracy: 0.000001)
        }
        XCTAssertEqual(Set(decoded.placedAssets.map { $0.localTransform.position.y }), Set([0.00, 0.18, 0.42, -0.06]))
    }

    func testInitialPlacementSurfaceAndPendingHeightSurviveRestore() throws {
        let settings = PlacementSettings()
        settings.selectedModel = placementModel(id: "birds", snapBehavior: .floating)
        for _ in 0..<3 { XCTAssertTrue(settings.adjustPendingHeight(.raise)) }
        let placed = try XCTUnwrap(settings.transformByApplyingPendingHeight(to: Transform(translation: [0.12, 0.20, -0.35])))
        XCTAssertEqual(try saveAndRestoreY(placed), 0.26, accuracy: 0.000001)
    }

    func testPostPlacementEditedHeightSurvivesRestore() throws {
        var edited = Transform(translation: [-0.21, 0.18, 0.43])
        edited = try XCTUnwrap(VerticalAdjustment.applying(.raise, to: edited))
        edited = try XCTUnwrap(VerticalAdjustment.applying(.raise, to: edited))
        XCTAssertEqual(try saveAndRestoreY(edited), 0.22, accuracy: 0.000001)
    }

    private func saveAndRestoreY(_ transform: Transform) throws -> Float {
        let (manager, root) = activeManager()
        let (_, entity) = registeredObject(id: "tree", name: "Tree", in: manager, root: root)
        entity.transform = transform
        let data = try JSONEncoder().encode(try XCTUnwrap(ScenePersistenceHelper.makeWorld(from: manager)))
        let saved = try XCTUnwrap(JSONDecoder().decode(SavedWorld.self, from: data).placedAssets.first)
        let restoredRoot = Entity()
        let restored = ModelEntity(mesh: .generateBox(size: 0.1))
        restoredRoot.addChild(restored)
        restored.generateCollisionShapes(recursive: true)
        XCTAssertTrue(SavedPlacedAssetRestorer.apply(saved, to: restored, under: restoredRoot))
        return restored.position.y
    }
    private func objectCandidate(normal: SIMD3<Float> = [0, 1, 0],
                                 category: ModelCategory? = .land,
                                 role: PlacementRole? = .base,
                                 id: UUID = UUID(),
                                 position: SIMD3<Float> = [1, 2, 3]) -> PlacementTargetPolicy.ObjectCandidate {
        var transform = matrix_identity_float4x4
        transform.columns.3 = SIMD4(position, 1)
        return .init(position: position, normal: normal, worldTransform: transform,
                     instanceID: id, category: category, placementRole: role)
    }

    private func planeTarget(position: SIMD3<Float> = [4, 0, 5]) -> PlacementTarget {
        var transform = matrix_identity_float4x4
        transform.columns.3 = SIMD4(position, 1)
        return .init(worldPosition: position, worldTransform: transform, surfaceNormal: [0, 1, 0],
                     source: .arPlane, supportingObjectID: nil)
    }

    func testEligibleObjectTargetReportsSourceAndSupportingID() throws {
        let id = UUID()
        let target = try XCTUnwrap(PlacementTargetPolicy.select(objectCandidate: objectCandidate(id: id), planeTarget: planeTarget()))
        XCTAssertEqual(target.source, .placedObject)
        XCTAssertEqual(target.supportingObjectID, id)
        XCTAssertEqual(target.worldPosition, [1, 2, 3])
    }

    func testPlaneFallbackHasNoStaleSupportingID() throws {
        let noHit = try XCTUnwrap(PlacementTargetPolicy.select(objectCandidate: nil, planeTarget: planeTarget()))
        XCTAssertEqual(noHit.source, .arPlane)
        XCTAssertNil(noHit.supportingObjectID)

        let ineligible = try XCTUnwrap(PlacementTargetPolicy.select(
            objectCandidate: objectCandidate(category: .trees, role: .tree), planeTarget: planeTarget()))
        XCTAssertEqual(ineligible.source, .arPlane)
        XCTAssertNil(ineligible.supportingObjectID)
    }

    func testOnlyUpwardSupportCapableSurfacesAreAccepted() {
        XCTAssertEqual(PlacementTargetPolicy.minimumUpwardNormalDot, 0.67)
        let acceptedY = PlacementTargetPolicy.minimumUpwardNormalDot + 0.01
        let rejectedY = PlacementTargetPolicy.minimumUpwardNormalDot - 0.01
        XCTAssertNotNil(PlacementTargetPolicy.objectTarget(from: objectCandidate(normal: [sqrt(1 - acceptedY * acceptedY), acceptedY, 0])))
        XCTAssertNil(PlacementTargetPolicy.objectTarget(from: objectCandidate(normal: [sqrt(1 - rejectedY * rejectedY), rejectedY, 0])))
        XCTAssertNil(PlacementTargetPolicy.objectTarget(from: objectCandidate(normal: [1, 0.1, 0])))
        XCTAssertNil(PlacementTargetPolicy.objectTarget(from: objectCandidate(normal: [0, -1, 0])))
        XCTAssertNil(PlacementTargetPolicy.objectTarget(from: objectCandidate(category: .creatures, role: .creature)))
        XCTAssertNil(PlacementTargetPolicy.objectTarget(from: objectCandidate(category: .structures, role: .structure)))
    }

    func testInvalidObjectHitDataFallsBackToPlane() throws {
        let invalids = [
            objectCandidate(normal: .zero),
            objectCandidate(normal: [.nan, 1, 0]),
            objectCandidate(position: [.infinity, 0, 0])
        ]
        for candidate in invalids {
            let target = try XCTUnwrap(PlacementTargetPolicy.select(objectCandidate: candidate, planeTarget: planeTarget()))
            XCTAssertEqual(target.source, .arPlane)
            XCTAssertNil(target.supportingObjectID)
        }
    }

    func testChildMeshResolvesToRegisteredRootAndTemporaryEntitiesAreIgnored() throws {
        let id = UUID()
        let registeredRoot = Entity()
        registeredRoot.components.set(LocalModelComponent(instanceID: id, catalogAssetID: "floating_island", assetFileName: "floating_island.usdz"))
        let intermediate = Entity()
        let visibleChild = ModelEntity(mesh: .generateBox(size: 0.1))
        registeredRoot.addChild(intermediate)
        intermediate.addChild(visibleChild)

        let resolved = try XCTUnwrap(NativePlacementManager.registeredRoot(from: visibleChild))
        XCTAssertTrue(resolved.entity === registeredRoot)
        XCTAssertEqual(resolved.component.instanceID, id)

        let grid = Entity()
        let temporaryPreview = ModelEntity(mesh: .generatePlane(width: 0.1, depth: 0.1))
        grid.addChild(temporaryPreview)
        XCTAssertNil(NativePlacementManager.registeredRoot(from: temporaryPreview))
    }

    func testSavedWorldRootIgnoresObjectCandidateAndUsesPlaneOnly() throws {
        let plane = planeTarget()
        let target = try XCTUnwrap(PlacementTargetPolicy.select(purpose: .savedWorldRoot,
                                                                objectCandidate: objectCandidate(),
                                                                planeTarget: plane))
        XCTAssertEqual(target.source, .arPlane)
        XCTAssertNil(target.supportingObjectID)
        XCTAssertNil(PlacementTargetPolicy.select(purpose: .savedWorldRoot,
                                                  objectCandidate: objectCandidate(),
                                                  planeTarget: nil))
    }

    func testSettingIdenticalGridConfigurationDoesNotPublishAgain() {
        let manager = WorldManager()
        let configuration = SavedGridConfiguration(cellSizeMeters: 0.1, rotationStepDegrees: 90, wasEnabled: true)
        var publishCount = 0
        let subscription = manager.objectWillChange.sink { publishCount += 1 }

        manager.setGridConfiguration(configuration)
        manager.setGridConfiguration(configuration)
        manager.setGridConfiguration(configuration)

        XCTAssertEqual(manager.gridConfiguration, configuration)
        XCTAssertEqual(publishCount, 1)
        withExtendedLifetime(subscription) {}
    }

    func testSavedGridConfigurationEqualityIncludesPlacementMode() {
        let grid = SavedGridConfiguration(cellSizeMeters: 0.1, rotationStepDegrees: 90, wasEnabled: true)
        XCTAssertEqual(grid, grid)
        XCTAssertNotEqual(grid, SavedGridConfiguration(cellSizeMeters: 0.1, rotationStepDegrees: 90, wasEnabled: false))
    }

    func testPlacementModeCanSwitchToGridAndRemainSelected() {
        let settings = PlacementSettings()
        XCTAssertEqual(settings.placementMode, .free)

        settings.setPlacementMode(.grid)
        XCTAssertEqual(settings.placementMode, .grid)
        settings.setPlacementMode(.free)
        XCTAssertEqual(settings.placementMode, .free)
    }

    private func placementModel(id: String, snapBehavior: SnapBehavior = .ground) -> Model {
        let entry = AssetManifestEntry(id: id, fileName: "\(id).usdz", displayName: id,
                                       category: .trees, thumbnailFileName: "\(id).png", defaultScale: 1,
                                       rotationXDegrees: 0, placementRole: .tree,
                                       gridFootprint: .init(width: 1, depth: 1), snapBehavior: snapBehavior)
        return Model(entry: entry, assetURL: URL(fileURLWithPath: entry.fileName))
    }

    func testPendingHeightDefaultsStepsResetsAndRejectsNonFiniteValues() throws {
        let settings = PlacementSettings()
        XCTAssertEqual(settings.pendingHeightOffsetMeters, 0)
        settings.selectedModel = placementModel(id: "tree")
        XCTAssertTrue(settings.adjustPendingHeight(.raise))
        XCTAssertEqual(settings.pendingHeightOffsetMeters, 0.02, accuracy: 0.000001)
        XCTAssertTrue(settings.adjustPendingHeight(.lower))
        XCTAssertEqual(settings.pendingHeightOffsetMeters, 0, accuracy: 0.000001)
        settings.adjustPendingHeight(.lower)
        XCTAssertEqual(settings.pendingHeightOffsetMeters, -0.02, accuracy: 0.000001)
        settings.resetPendingHeight()
        XCTAssertEqual(settings.pendingHeightOffsetMeters, 0)
        XCTAssertNil(VerticalAdjustment.applying(offset: .nan, to: Transform()))
        XCTAssertNil(VerticalAdjustment.applying(.raise, to: Float.infinity))
    }

    func testPendingHeightIsRelativeToChangingSurfaceAndSurvivesModeChanges() throws {
        let settings = PlacementSettings()
        settings.selectedModel = placementModel(id: "birds", snapBehavior: .floating)
        for _ in 0..<3 { settings.adjustPendingHeight(.raise) }
        let island = try XCTUnwrap(settings.transformByApplyingPendingHeight(to: Transform(translation: [1, 0.20, 2])))
        XCTAssertEqual(island.translation.y, 0.26, accuracy: 0.000001)
        settings.setPlacementMode(.grid)
        let floor = try XCTUnwrap(settings.transformByApplyingPendingHeight(to: Transform(translation: [3, 0, 4])))
        XCTAssertEqual(floor.translation.y, 0.06, accuracy: 0.000001)
        XCTAssertEqual(settings.pendingHeightOffsetMeters, 0.06, accuracy: 0.000001)
    }

    func testDifferentAssetAndCancellationResetPendingHeight() {
        let settings = PlacementSettings()
        let tree = placementModel(id: "tree")
        settings.selectedModel = tree
        settings.adjustPendingHeight(.raise)
        settings.selectedModel = tree
        XCTAssertEqual(settings.pendingHeightOffsetMeters, 0.02, accuracy: 0.000001)
        settings.selectedModel = placementModel(id: "rock")
        XCTAssertEqual(settings.pendingHeightOffsetMeters, 0)
        settings.adjustPendingHeight(.lower)
        settings.selectedModel = nil
        XCTAssertEqual(settings.pendingHeightOffsetMeters, 0)
    }

    func testFinalPendingTransformIsSharedByPreviewAndConfirmationAndAppliedOnce() throws {
        let settings = PlacementSettings()
        let model = placementModel(id: "fish", snapBehavior: .free)
        settings.selectedModel = model
        settings.adjustPendingHeight(.lower)
        settings.adjustPendingHeight(.lower)
        let base = Transform(translation: [0.13, 0.5, -0.27])
        let final = try XCTUnwrap(settings.transformByApplyingPendingHeight(to: base))
        let solution = PendingPlacementSolution(id: UUID(), selectedAssetID: model.id,
                                                rawWorldTransform: matrix_identity_float4x4,
                                                rootLocalTransform: final, targetSource: .arPlane,
                                                supportingObjectID: nil, capturedSurfaceHeight: base.translation.y,
                                                gridCoordinateX: nil, gridCoordinateZ: nil, isValid: true, capturedAt: Date())
        settings.publish(solution)
        let confirmed = try XCTUnwrap(settings.capturePlacement(for: model))
        XCTAssertEqual(confirmed.solution.rootLocalTransform.translation, final.translation)
        XCTAssertEqual(final.translation.y, 0.46, accuracy: 0.000001)
        XCTAssertEqual(final.translation.x, base.translation.x)
        XCTAssertEqual(final.translation.z, base.translation.z)
    }

    func testFirstPlacementKeepsAnchorAtSurfaceAndStoresOffsetInAssetLocalY() throws {
        let settings = PlacementSettings()
        settings.selectedModel = placementModel(id: "birds", snapBehavior: .floating)
        for _ in 0..<5 { settings.adjustPendingHeight(.raise) }
        var nativeSurface = matrix_identity_float4x4
        nativeSurface.columns.3 = SIMD4(2, 1.25, -3, 1)
        let rootWorld = nativeSurface
        let baseLocal = Transform(matrix: try XCTUnwrap(WorldTransformMath.localMatrix(world: nativeSurface, rootWorld: rootWorld)))
        let assetLocal = try XCTUnwrap(settings.transformByApplyingPendingHeight(to: baseLocal))
        XCTAssertEqual(rootWorld.columns.3.y, nativeSurface.columns.3.y)
        XCTAssertEqual(assetLocal.translation.y, 0.10, accuracy: 0.000001)
    }

    func testFreeAssetAcceptsHeightWithoutXZOrYawSnapping() throws {
        let raw = Transform(scale: .one, rotation: simd_quatf(angle: 0.37, axis: [0, 1, 0]), translation: [0.13, 0.2, -0.27])
        let base = try XCTUnwrap(GridSnapResolver.resolve(rawLocalTransform: raw, footprint: .init(width: 2, depth: 1),
                                                         snapBehavior: .free, settings: .default, requestedQuarterTurns: 3))
        let adjusted = try XCTUnwrap(VerticalAdjustment.applying(offset: 0.02, to: base.transform))
        XCTAssertEqual(adjusted.translation, [0.13, 0.22, -0.27])
        XCTAssertEqual(adjusted.rotation.vector, raw.rotation.vector)
    }

    func testSettingIdenticalPlacementModeDoesNotPublishAgain() {
        let settings = PlacementSettings()
        var publishCount = 0
        let subscription = settings.objectWillChange.sink { publishCount += 1 }

        settings.setPlacementMode(.grid)
        settings.setPlacementMode(.grid)
        settings.setPlacementMode(.grid)

        XCTAssertEqual(settings.placementMode, .grid)
        XCTAssertEqual(publishCount, 1)
        withExtendedLifetime(subscription) {}
    }

    func testGridSettingsValidationFallsBackToSafeDefaults() throws {
        let malformed = "{\"cellSizeMeters\":-1,\"rotationStepDegrees\":45.5,\"visibleRadiusInCells\":999}".data(using: .utf8)!
        XCTAssertEqual(try JSONDecoder().decode(GridSettings.self, from: malformed), .default)
    }

    func testGridResolverUsesFootprintParityAndRotatedFootprint() throws {
        let raw = Transform(scale: .one, rotation: simd_quatf(angle: 0.3, axis: [0, 1, 0]), translation: [0.12, 0.7, 0.24])
        let result = try XCTUnwrap(GridSnapResolver.resolve(rawLocalTransform: raw, footprint: .init(width: 2, depth: 3), snapBehavior: .ground, settings: .default, requestedQuarterTurns: 1))
        XCTAssertEqual(result.effectiveFootprint, GridFootprint(width: 3, depth: 2))
        XCTAssertEqual(result.transform.translation.x, 0.1, accuracy: 0.0001)
        XCTAssertEqual(result.transform.translation.z, 0.25, accuracy: 0.0001)
        XCTAssertEqual(result.transform.translation.y, 0.7, accuracy: 0.0001)
    }

    func testGroundAndWaterPreserveSupportHeightWhileSnappingXZ() throws {
        let raw = Transform(scale: .one, rotation: simd_quatf(angle: 0.2, axis: [0, 1, 0]), translation: [0.14, 1.25, -0.16])
        for behavior in [SnapBehavior.ground, .water] {
            let result = try XCTUnwrap(GridSnapResolver.resolve(rawLocalTransform: raw, footprint: .init(width: 1, depth: 1), snapBehavior: behavior, settings: .default, requestedQuarterTurns: 0))
            XCTAssertEqual(result.transform.translation.x, 0.1, accuracy: 0.0001)
            XCTAssertEqual(result.transform.translation.y, 1.25, accuracy: 0.0001)
            XCTAssertEqual(result.transform.translation.z, -0.2, accuracy: 0.0001)
        }
    }

    func testObjectAndPlaneWorldHeightsConvertToRootLocalY() throws {
        var root = matrix_identity_float4x4
        root.columns.3 = SIMD4(5, 2, -3, 1)
        for (source, worldY, expectedY) in [(PlacementTargetSource.placedObject, Float(3.4), Float(1.4)), (.arPlane, Float(2), Float(0))] {
            var world = matrix_identity_float4x4
            world.columns.3 = SIMD4(7, worldY, 1, 1)
            let local = try XCTUnwrap(WorldTransformMath.localMatrix(world: world, rootWorld: root))
            XCTAssertEqual(local.columns.3.y, expectedY, accuracy: 0.0001, "\(source)")
        }
    }

    func testRotatedBuildRootConversionUsesInverseRootTransform() throws {
        var root = simd_float4x4(simd_quatf(angle: .pi / 2, axis: [0, 1, 0]))
        root.columns.3 = SIMD4(10, 1, -4, 1)
        var expectedLocal = matrix_identity_float4x4
        expectedLocal.columns.3 = SIMD4(2, 0.75, -3, 1)
        let local = try XCTUnwrap(WorldTransformMath.localMatrix(world: root * expectedLocal, rootWorld: root))
        XCTAssertEqual(local.columns.3.x, 2, accuracy: 0.0001)
        XCTAssertEqual(local.columns.3.y, 0.75, accuracy: 0.0001)
        XCTAssertEqual(local.columns.3.z, -3, accuracy: 0.0001)
    }

    func testPendingSolutionRejectsStaleAndMismatchedAssets() {
        let solution = PendingPlacementSolution(id: UUID(), selectedAssetID: "tree", rawWorldTransform: matrix_identity_float4x4,
                                                rootLocalTransform: Transform(translation: [1, 2, 3]), targetSource: .placedObject,
                                                supportingObjectID: UUID(), capturedSurfaceHeight: 2,
                                                gridCoordinateX: 10, gridCoordinateZ: 30, isValid: true,
                                                capturedAt: Date(timeIntervalSinceReferenceDate: 100))
        XCTAssertTrue(solution.canConfirm(assetID: "tree", now: Date(timeIntervalSinceReferenceDate: 100.5)))
        XCTAssertFalse(solution.canConfirm(assetID: "rock", now: Date(timeIntervalSinceReferenceDate: 100.5)))
        XCTAssertFalse(solution.canConfirm(assetID: "tree", now: Date(timeIntervalSinceReferenceDate: 102)))
        XCTAssertEqual(solution.rootLocalTransform.translation, [1, 2, 3])
    }

    func testRestoreKeepsSavedHeightAndPlacedAssetsRemainDirectRootChildren() {
        let root = Entity()
        let island = ModelEntity()
        let tree = ModelEntity()
        island.transform = Transform(translation: [0, 0, 0])
        tree.transform = CodableTransform(position: .init(x: 0.4, y: 1.75, z: -0.2),
                                           rotation: .identity, scale: .one).realityKitTransform
        root.addChild(island)
        root.addChild(tree)

        XCTAssertTrue(island.parent === root)
        XCTAssertTrue(tree.parent === root)
        XCTAssertFalse(tree.parent === island)
        XCTAssertEqual(tree.transform.translation.y, 1.75, accuracy: 0.0001)
    }

    func testFloatingPreservesHeightAndFreeBypassesGrid() throws {
        let raw = Transform(scale: [2, 2, 2], rotation: simd_quatf(angle: 0.37, axis: [0, 1, 0]), translation: [0.12, 0.7, 0.24])
        let floating = try XCTUnwrap(GridSnapResolver.resolve(rawLocalTransform: raw, footprint: .init(width: 1, depth: 1), snapBehavior: .floating, settings: .default, requestedQuarterTurns: 2))
        XCTAssertEqual(floating.transform.translation.y, 0.7)
        let free = try XCTUnwrap(GridSnapResolver.resolve(rawLocalTransform: raw, footprint: .init(width: 2, depth: 2), snapBehavior: .free, settings: .default, requestedQuarterTurns: 3))
        XCTAssertEqual(free.transform.translation, raw.translation)
        XCTAssertEqual(free.transform.rotation.vector, raw.rotation.vector)
        XCTAssertEqual(free.transform.scale, raw.scale)
    }

    func testSchemaV2WithoutOptionalGridConfigurationRemainsCompatible() throws {
        let json = "{\"schemaVersion\":2,\"id\":\"\(UUID().uuidString)\",\"name\":\"Old v2\",\"createdAt\":0,\"updatedAt\":0,\"placedAssets\":[]}".data(using: .utf8)!
        XCTAssertNil(try JSONDecoder().decode(SavedWorld.self, from: json).gridConfiguration)
    }
    private var root: URL { URL(fileURLWithPath:#filePath).deletingLastPathComponent().deletingLastPathComponent() }
    private func manifest() throws -> [AssetManifestEntry] { try AssetManifestLoader.decode(Data(contentsOf:root.appendingPathComponent("Little World Builder/AssetManifest.json"))) }

    func testManifestIsCompleteUniqueAndValid() throws {
        let entries=try manifest(); XCTAssertFalse(entries.isEmpty)
        XCTAssertEqual(entries.count, 68)
        XCTAssertEqual(Set(entries.map(\.id)).count,entries.count); XCTAssertEqual(Set(entries.map(\.fileName)).count,entries.count)
        for entry in entries { XCTAssertTrue(entry.validationErrors.isEmpty,"\(entry.id): \(entry.validationErrors)"); XCTAssertNotNil(ModelCategory(rawValue:entry.category.rawValue)); XCTAssertTrue(entry.defaultScale.isFinite); XCTAssertNotNil(entry.rotationXDegrees,"\(entry.id): rotation must be explicit"); XCTAssertTrue(entry.rotationXDegrees?.isFinite ?? false); XCTAssertGreaterThan(entry.defaultScale,0); XCTAssertGreaterThan(entry.gridFootprint.width,0); XCTAssertGreaterThan(entry.gridFootprint.depth,0); XCTAssertEqual((entry.fileName as NSString).deletingPathExtension,(entry.thumbnailFileName as NSString).deletingPathExtension,"\(entry.id): thumbnail must match USDZ basename") }
        let bundled=try FileManager.default.contentsOfDirectory(at:root.appendingPathComponent("App Ready USDZ"),includingPropertiesForKeys:nil).filter{$0.pathExtension=="usdz"}
        XCTAssertEqual(Set(entries.map(\.fileName)),Set(bundled.map(\.lastPathComponent)))
    }

    // Reviewed main cd62fae: only the following 37 catalog entries are new.
    private struct NewCatalogAsset {
        let id: String
        let stem: String
        let name: String
        let category: ModelCategory
        let role: PlacementRole
        let snap: SnapBehavior
        let width: Int
        let depth: Int
        let scale: Float
        // Measured from the committed Y-up point arrays (no authored xformOps).
        let authoredExtents: SIMD3<Float>
    }

    private var newCatalogAssets: [NewCatalogAsset] { [
        .init(id: "palm_tree", stem: "palm_tree", name: "Palm Tree", category: .trees, role: .tree, snap: .ground, width: 1, depth: 1, scale: 0.6, authoredExtents: [0.004645716, 0.005350548, 0.004645716]),
        .init(id: "palm_trees", stem: "palm_trees", name: "Palm Trees", category: .trees, role: .tree, snap: .ground, width: 2, depth: 2, scale: 0.5, authoredExtents: [0.009043775, 0.005618076, 0.009395191]),
        .init(id: "pine_tree", stem: "pine_tree", name: "Pine Tree", category: .trees, role: .tree, snap: .ground, width: 1, depth: 1, scale: 0.6, authoredExtents: [0.0031, 0.005327032, 0.002684678]),
        .init(id: "pine_trees", stem: "pine_trees", name: "Pine Trees", category: .trees, role: .tree, snap: .ground, width: 2, depth: 2, scale: 0.5, authoredExtents: [0.005608478, 0.006126087, 0.005320639]),
        .init(id: "bamboo", stem: "bamboo", name: "Bamboo", category: .plants, role: .plant, snap: .ground, width: 1, depth: 1, scale: 0.55, authoredExtents: [0.004795167, 0.006425904, 0.003932061]),
        .init(id: "bush", stem: "bush", name: "Bush", category: .plants, role: .plant, snap: .ground, width: 1, depth: 1, scale: 0.4, authoredExtents: [0.002998582, 0.001137242, 0.00200029]),
        .init(id: "cacti", stem: "cacti", name: "Cacti", category: .plants, role: .plant, snap: .ground, width: 2, depth: 1, scale: 0.35, authoredExtents: [0.003199882, 0.003933012, 0.002513906]),
        .init(id: "cactus", stem: "cactus", name: "Cactus", category: .plants, role: .plant, snap: .ground, width: 1, depth: 1, scale: 0.45, authoredExtents: [0.001939, 0.003831961, 0.000796329]),
        .init(id: "large_mushroom", stem: "large_mushroom", name: "Large Mushroom", category: .plants, role: .plant, snap: .ground, width: 1, depth: 1, scale: 0.6, authoredExtents: [0.003744858, 0.005555179, 0.003771621]),
        .init(id: "mushrooms", stem: "mushrooms", name: "Mushrooms", category: .plants, role: .plant, snap: .ground, width: 1, depth: 1, scale: 0.5, authoredExtents: [0.002463046, 0.00187067, 0.00168643]),
        .init(id: "blacktip_shark", stem: "black_tip", name: "Blacktip Shark", category: .creatures, role: .creature, snap: .floating, width: 2, depth: 1, scale: 0.45, authoredExtents: [0.002624191, 0.0008, 0.001292724]),
        .init(id: "butterflies", stem: "butterflies", name: "Butterflies", category: .creatures, role: .creature, snap: .floating, width: 2, depth: 2, scale: 0.4, authoredExtents: [0.004915826, 0.002115791, 0.005112962]),
        .init(id: "dolphins", stem: "dolphins", name: "Dolphins", category: .creatures, role: .creature, snap: .floating, width: 2, depth: 1, scale: 0.5, authoredExtents: [0.003298931, 0.001438255, 0.001918358]),
        .init(id: "great_white_shark", stem: "great_white", name: "Great White Shark", category: .creatures, role: .creature, snap: .floating, width: 3, depth: 2, scale: 0.4, authoredExtents: [0.003557005, 0.00134, 0.001891566]),
        .init(id: "hammerhead_shark", stem: "hammerhead", name: "Hammerhead Shark", category: .creatures, role: .creature, snap: .floating, width: 3, depth: 1, scale: 0.35, authoredExtents: [0.002892672, 0.00095, 0.001191594]),
        .init(id: "jellyfish", stem: "jelly_fish", name: "Jellyfish", category: .creatures, role: .creature, snap: .floating, width: 2, depth: 2, scale: 0.45, authoredExtents: [0.005519552, 0.002770701, 0.005416941]),
        .init(id: "land_penguins", stem: "land_penguins", name: "Land Penguins", category: .creatures, role: .creature, snap: .ground, width: 1, depth: 1, scale: 0.5, authoredExtents: [0.002357201, 0.001210496, 0.00241782]),
        .init(id: "seal", stem: "seal", name: "Seal", category: .creatures, role: .creature, snap: .floating, width: 2, depth: 1, scale: 0.4, authoredExtents: [0.002654801, 0.000524108, 0.001129223]),
        .init(id: "swimming_penguins", stem: "swimming_penguins", name: "Swimming Penguins", category: .creatures, role: .creature, snap: .floating, width: 2, depth: 2, scale: 0.4, authoredExtents: [0.002766546, 0.000944253, 0.002288438]),
        .init(id: "whale_shark", stem: "whale_shark", name: "Whale Shark", category: .creatures, role: .creature, snap: .floating, width: 3, depth: 2, scale: 0.45, authoredExtents: [0.004227833, 0.00138, 0.002670886]),
        .init(id: "beach_hut", stem: "beach_hut", name: "Beach Hut", category: .structures, role: .structure, snap: .ground, width: 2, depth: 1, scale: 0.55, authoredExtents: [0.00489, 0.00508, 0.003066386]),
        .init(id: "dock", stem: "dock", name: "Dock", category: .structures, role: .structure, snap: .ground, width: 3, depth: 1, scale: 0.65, authoredExtents: [0.00621112, 0.005433846, 0.002790943]),
        .init(id: "fence", stem: "fench", name: "Fence", category: .structures, role: .structure, snap: .ground, width: 2, depth: 1, scale: 0.5, authoredExtents: [0.003697875, 0.001383645, 0.000356668]),
        .init(id: "fishing_shack", stem: "fishing_shack", name: "Fishing Shack", category: .structures, role: .structure, snap: .ground, width: 2, depth: 1, scale: 0.6, authoredExtents: [0.005825, 0.00469, 0.002898916]),
        .init(id: "lighthouse", stem: "lighthouse", name: "Lighthouse", category: .structures, role: .structure, snap: .ground, width: 1, depth: 1, scale: 0.95, authoredExtents: [0.004942519, 0.011675, 0.005069624]),
        .init(id: "log_cabin", stem: "log_cabin", name: "Log Cabin", category: .structures, role: .structure, snap: .ground, width: 2, depth: 1, scale: 0.65, authoredExtents: [0.00585, 0.00513, 0.003834212]),
        .init(id: "small_cottage", stem: "small_cottage", name: "Small Cottage", category: .structures, role: .structure, snap: .ground, width: 2, depth: 1, scale: 0.55, authoredExtents: [0.005026899, 0.00544, 0.003573832]),
        .init(id: "fishing_boat", stem: "fishingboat", name: "Fishing Boat", category: .vehicles, role: .vehicle, snap: .water, width: 3, depth: 1, scale: 0.5, authoredExtents: [0.005024462, 0.002886961, 0.002031049]),
        .init(id: "pirate_ship", stem: "pirate_ship", name: "Pirate Ship", category: .vehicles, role: .vehicle, snap: .water, width: 3, depth: 1, scale: 0.6, authoredExtents: [0.008293108, 0.007003426, 0.00285]),
        .init(id: "raft", stem: "raft", name: "Raft", category: .vehicles, role: .vehicle, snap: .water, width: 2, depth: 1, scale: 0.5, authoredExtents: [0.004294823, 0.0035, 0.00288]),
        .init(id: "rowboat", stem: "rowboat", name: "Rowboat", category: .vehicles, role: .vehicle, snap: .water, width: 1, depth: 2, scale: 0.5, authoredExtents: [0.003862083, 0.000907927, 0.00448737]),
        .init(id: "sailboat", stem: "sailboat", name: "Sailboat", category: .vehicles, role: .vehicle, snap: .water, width: 3, depth: 1, scale: 0.55, authoredExtents: [0.005058261, 0.00635, 0.001661212]),
        .init(id: "campfire", stem: "campfire", name: "Campfire", category: .decor, role: .decor, snap: .ground, width: 1, depth: 1, scale: 0.45, authoredExtents: [0.00278777, 0.001986322, 0.002966666]),
        .init(id: "chest", stem: "chest", name: "Chest", category: .decor, role: .decor, snap: .ground, width: 1, depth: 1, scale: 0.4, authoredExtents: [0.001648, 0.001545564, 0.001526209]),
        .init(id: "hammock", stem: "hammock", name: "Hammock", category: .decor, role: .decor, snap: .ground, width: 3, depth: 1, scale: 0.4, authoredExtents: [0.006118074, 0.004044078, 0.002105539]),
        .init(id: "table", stem: "table", name: "Table", category: .decor, role: .decor, snap: .ground, width: 1, depth: 1, scale: 0.5, authoredExtents: [0.00217, 0.00103063, 0.001756]),
        .init(id: "tent", stem: "tent", name: "Tent", category: .decor, role: .decor, snap: .ground, width: 1, depth: 2, scale: 0.5, authoredExtents: [0.002857812, 0.001668798, 0.003755254]),
    ] }

    func testOriginal27CatalogEntriesAreUnchanged() throws {
        let snapshot = root.appendingPathComponent("Little World BuilderTests/Fixtures/CatalogBaseline27.json")
        let baseline = try AssetManifestLoader.decode(Data(contentsOf: snapshot))
        XCTAssertEqual(baseline.count, 27)
        let entries = try manifest()
        XCTAssertEqual(Array(entries.prefix(27)), baseline)
    }

    func testNewCatalogPairsAndPlacementMetadata() throws {
        let entries = Dictionary(uniqueKeysWithValues: try manifest().map { ($0.id, $0) })
        XCTAssertEqual(newCatalogAssets.count, 37)
        XCTAssertEqual(Set(newCatalogAssets.map(\.id)).count, 37)
        for expected in newCatalogAssets {
            let entry = try XCTUnwrap(entries[expected.id], expected.id)
            XCTAssertEqual(entry.fileName, "\(expected.stem).usdz", expected.id)
            XCTAssertEqual(entry.thumbnailFileName, "\(expected.stem).png", expected.id)
            XCTAssertEqual(entry.displayName, expected.name, expected.id)
            XCTAssertEqual(entry.category, expected.category, expected.id)
            XCTAssertEqual(entry.placementRole, expected.role, expected.id)
            XCTAssertEqual(entry.snapBehavior, expected.snap, expected.id)
            XCTAssertEqual(entry.gridFootprint, GridFootprint(width: expected.width, depth: expected.depth), expected.id)
            XCTAssertEqual(entry.defaultScale, expected.scale, expected.id)
            XCTAssertEqual(entry.rotationXDegrees, 0, expected.id)
            XCTAssertFalse(PlacementTargetPolicy.isSupportCapable(category: entry.category, placementRole: entry.placementRole), expected.id)
            XCTAssertLessThan(0.18 * Float(max(expected.width, expected.depth)) * expected.scale, 0.54, expected.id)
        }
    }

    private var additionalStructureAssets: [NewCatalogAsset] { [
        .init(id: "ancient_stone_ruins", stem: "ancient_stone_ruins", name: "Ancient Stone Ruins", category: .structures, role: .structure, snap: .ground, width: 2, depth: 2, scale: 0.65, authoredExtents: [0.007107454, 0.00623, 0.00545127]),
        .init(id: "watch_tower", stem: "watch_tower", name: "Watch Tower", category: .structures, role: .structure, snap: .ground, width: 1, depth: 1, scale: 1.1, authoredExtents: [0.00374, 0.010825, 0.00362746]),
        .init(id: "well", stem: "well", name: "Well", category: .structures, role: .structure, snap: .ground, width: 1, depth: 1, scale: 0.55, authoredExtents: [0.00257045, 0.00299, 0.00253573]),
        .init(id: "windmill", stem: "windmill", name: "Windmill", category: .structures, role: .structure, snap: .ground, width: 2, depth: 2, scale: 0.65, authoredExtents: [0.00537264, 0.01049378, 0.00828757]),
    ] }

    func testFourAdditionalStructuresAreRegisteredWithExactPairsAndMetadata() throws {
        let entries = Dictionary(uniqueKeysWithValues: try manifest().map { ($0.id, $0) })
        XCTAssertEqual(additionalStructureAssets.count, 4)
        XCTAssertEqual(Set(additionalStructureAssets.map(\.id)).count, 4)
        for expected in additionalStructureAssets {
            let entry = try XCTUnwrap(entries[expected.id], expected.id)
            XCTAssertEqual(entry.fileName, "\(expected.stem).usdz")
            XCTAssertEqual(entry.thumbnailFileName, "\(expected.stem).png")
            XCTAssertEqual(entry.displayName, expected.name)
            XCTAssertEqual(entry.category, .structures)
            XCTAssertEqual(entry.placementRole, .structure)
            XCTAssertEqual(entry.snapBehavior, .ground)
            XCTAssertEqual(entry.rotationXDegrees, 0)
            XCTAssertEqual(entry.gridFootprint, GridFootprint(width: expected.width, depth: expected.depth))
            XCTAssertEqual(entry.defaultScale, expected.scale)
            XCTAssertFalse(PlacementTargetPolicy.isSupportCapable(category: entry.category, placementRole: entry.placementRole))
            let target = 0.18 * Float(max(expected.width, expected.depth)) * expected.scale
            XCTAssertGreaterThan(target, 0.09)
            XCTAssertLessThan(target, 0.54)
        }
    }

    func testAppBundleResolvesAll68ExactCatalogResources() throws {
        let bundle = Bundle.main
        let url = try XCTUnwrap(bundle.url(forResource: "AssetManifest", withExtension: "json"))
        let entries = try AssetManifestLoader.decode(Data(contentsOf: url))
        XCTAssertEqual(entries.count, 68)
        let catalog = ModelsViewModel()
        catalog.fetchData(bundle: bundle)
        XCTAssertEqual(catalog.models.count, 68)
        for entry in entries {
            XCTAssertNotNil(bundle.url(forResource: (entry.fileName as NSString).deletingPathExtension,
                                       withExtension: "usdz", subdirectory: "App Ready USDZ"), entry.id)
            let thumbnail = try XCTUnwrap(bundle.url(forResource: (entry.thumbnailFileName as NSString).deletingPathExtension,
                                                     withExtension: "png", subdirectory: "Thumbnails"), entry.id)
            XCTAssertNotNil(UIImage(contentsOfFile: thumbnail.path), entry.id)
            XCTAssertEqual(catalog.model(matching: entry.id)?.assetFileName, entry.fileName)
            XCTAssertEqual(catalog.model(matching: entry.fileName)?.id, entry.id)
        }
    }

    @MainActor
    func testAll41AddedModelsLoadPrepareAndRestoreThroughExistingPath() async throws {
        let entries = Dictionary(uniqueKeysWithValues: try manifest().map { ($0.id, $0) })
        for expected in newCatalogAssets + additionalStructureAssets {
            let entry = try XCTUnwrap(entries[expected.id])
            let model = Model(entry: entry, assetURL: root.appendingPathComponent("App Ready USDZ/\(entry.fileName)"))
            let loaded = expectation(description: "Load \(entry.id) through the async ModelEntity initializer")
            model.asyncLoadModelEntity { success, error in
                XCTAssertTrue(success, "\(entry.id): \(String(describing: error))")
                loaded.fulfill()
            }
            await fulfillment(of: [loaded], timeout: 30)
            let geometry = try XCTUnwrap(model.preparedPlacementGeometry(), entry.id)
            let bounds = geometry.normalizedBounds
            let targetSize = 0.18 * Float(max(expected.width, expected.depth)) * expected.scale
            XCTAssertEqual(max(bounds.extents.x, max(bounds.extents.y, bounds.extents.z)), targetSize, accuracy: 0.0001, entry.id)
            XCTAssertEqual(bounds.min.y, 0, accuracy: 0.0001, entry.id)
            // Detect a sideways import or lost catalog orientation after actual app preparation.
            XCTAssertEqual(bounds.extents.x / bounds.extents.y, expected.authoredExtents.x / expected.authoredExtents.y, accuracy: 0.02, entry.id)
            XCTAssertEqual(bounds.extents.z / bounds.extents.y, expected.authoredExtents.z / expected.authoredExtents.y, accuracy: 0.02, entry.id)
            let root = Entity()
            let contact = Transform(rotation: simd_quatf(angle: 0.3, axis: [0, 1, 0]), translation: [0.13, 0.19, -0.27])
            let placed = try XCTUnwrap(model.makePlacementEntity(using: contact), entry.id)
            root.addChild(placed)
            XCTAssertEqual(placed.visualBounds(relativeTo: root).min.y, contact.translation.y, accuracy: 0.0001, entry.id)
            placed.scale *= 1.1
            placed.position.y += 0.04
            let saved = SavedPlacedAsset(id: UUID(), catalogAssetID: entry.id, assetFileName: entry.fileName,
                                         displayName: entry.displayName, category: entry.category,
                                         localTransform: CodableTransform(placed.transform))
            let now = Date()
            let world = SavedWorld(id: UUID(), name: "Registration regression", createdAt: now, updatedAt: now,
                                   placedAssets: [saved], thumbnailFileName: nil)
            let decodedWorld = try JSONDecoder().decode(SavedWorld.self, from: JSONEncoder().encode(world))
            XCTAssertEqual(decodedWorld.schemaVersion, 2)
            let decoded = try XCTUnwrap(decodedWorld.placedAssets.first)
            let restoredRoot = Entity()
            restoredRoot.position = [1.2, 0.5, -0.8]
            let restored = try XCTUnwrap(model.modelEntity?.clone(recursive: true), entry.id)
            restoredRoot.addChild(restored)
            XCTAssertTrue(SavedPlacedAssetRestorer.apply(decoded, to: restored, under: restoredRoot))
            XCTAssertTrue(restored.parent === restoredRoot)
            XCTAssertEqual(decoded.id, saved.id)
            XCTAssertEqual(decoded.catalogAssetID, entry.id)
            XCTAssertEqual(decoded.assetFileName, entry.fileName)
            XCTAssertEqual(restored.transform.translation, placed.transform.translation)
            XCTAssertEqual(restored.transform.rotation.vector, placed.transform.rotation.vector)
            XCTAssertEqual(restored.transform.scale, placed.transform.scale)
        }
    }

    func testCreatureManifestMetadata() throws {
        struct ExpectedCreature {
            let fileName: String
            let thumbnailFileName: String
            let footprint: GridFootprint
            let snapBehavior: SnapBehavior
            let defaultScale: Float
            let targetRange: ClosedRange<Float>
        }
        let expected: [String: ExpectedCreature] = [
            "birds": .init(fileName: "birds.usdz", thumbnailFileName: "birds.png", footprint: .init(width: 2, depth: 1), snapBehavior: .floating, defaultScale: 0.45, targetRange: 0.15...0.17),
            "crabs": .init(fileName: "crabs.usdz", thumbnailFileName: "crabs.png", footprint: .init(width: 1, depth: 1), snapBehavior: .ground, defaultScale: 0.35, targetRange: 0.05...0.07),
            "fish": .init(fileName: "fish.usdz", thumbnailFileName: "fish.png", footprint: .init(width: 2, depth: 1), snapBehavior: .floating, defaultScale: 0.45, targetRange: 0.15...0.17),
            "manta": .init(fileName: "manta.usdz", thumbnailFileName: "manta.png", footprint: .init(width: 2, depth: 2), snapBehavior: .floating, defaultScale: 0.5, targetRange: 0.17...0.19),
            "turtle": .init(fileName: "turtle.usdz", thumbnailFileName: "turtle.png", footprint: .init(width: 2, depth: 2), snapBehavior: .floating, defaultScale: 0.45, targetRange: 0.15...0.17),
            "whale": .init(fileName: "whale.usdz", thumbnailFileName: "whale.png", footprint: .init(width: 3, depth: 2), snapBehavior: .floating, defaultScale: 0.45, targetRange: 0.23...0.25)
        ]
        let creatures = Dictionary(uniqueKeysWithValues: try manifest().filter { expected[$0.id] != nil }.map { ($0.id, $0) })
        XCTAssertEqual(Set(creatures.keys), Set(expected.keys))
        for (id, metadata) in expected {
            let entry = try XCTUnwrap(creatures[id], "missing creature \(id)")
            XCTAssertEqual(entry.fileName, metadata.fileName)
            XCTAssertEqual(entry.thumbnailFileName, metadata.thumbnailFileName)
            XCTAssertEqual(entry.category, .creatures)
            XCTAssertEqual(entry.placementRole, .creature)
            XCTAssertEqual(entry.gridFootprint, metadata.footprint)
            XCTAssertEqual(entry.snapBehavior, metadata.snapBehavior)
            XCTAssertTrue(entry.defaultScale.isFinite)
            XCTAssertEqual(entry.defaultScale, metadata.defaultScale)
            let effectivePlacementSize = 0.18 * Float(max(entry.gridFootprint.width, entry.gridFootprint.depth)) * entry.defaultScale
            XCTAssertTrue(metadata.targetRange.contains(effectivePlacementSize), "\(id): \(effectivePlacementSize) is outside \(metadata.targetRange)")
            XCTAssertNotNil(entry.rotationXDegrees)
            XCTAssertTrue(entry.rotationXDegrees?.isFinite ?? false)
            XCTAssertEqual(entry.rotationXDegrees, -90.0)
        }

        let effectiveSizes = creatures.mapValues { 0.18 * Float(max($0.gridFootprint.width, $0.gridFootprint.depth)) * $0.defaultScale }
        let crabs = try XCTUnwrap(effectiveSizes["crabs"])
        let whale = try XCTUnwrap(effectiveSizes["whale"])
        XCTAssertTrue(effectiveSizes.filter { $0.key != "crabs" }.allSatisfy { crabs < $0.value })
        XCTAssertTrue(effectiveSizes.filter { $0.key != "whale" }.allSatisfy { whale > $0.value })
        XCTAssertLessThan(try XCTUnwrap(effectiveSizes["birds"]), try XCTUnwrap(effectiveSizes["manta"]))
        XCTAssertLessThan(try XCTUnwrap(effectiveSizes["fish"]), try XCTUnwrap(effectiveSizes["manta"]))
    }

    func testObjectAndDecorScalesAreCalibratedBelowIslandScale() throws {
        let expectedScales: [String: Float] = [
            "tree": 0.5, "tree_cluster": 0.5, "rock": 0.45, "rock_cluster": 0.5,
            "grass": 0.4, "flowers": 0.4, "coral": 0.45
        ]
        let entries = Dictionary(uniqueKeysWithValues: try manifest().map { ($0.id, $0) })
        let island = try XCTUnwrap(entries["floating_island"])
        XCTAssertEqual(island.defaultScale, 1.0)
        for (id, expectedScale) in expectedScales {
            let entry = try XCTUnwrap(entries[id], "missing calibrated asset \(id)")
            XCTAssertEqual(entry.defaultScale, expectedScale)
            XCTAssertLessThan(entry.defaultScale, island.defaultScale)
        }
    }

    func testWaterUsesFlatCatalogOrientation() throws {
        let expectedFootprints: [String: (width: Int, depth: Int)] = [
            "calm_low_level_water": (6, 6),
            "shallow_lagoon_ripples": (6, 6),
            "high_tide_ocean_swell": (6, 4),
            "choppy_storm_seas": (4, 4),
            "boiling_magical_springs": (4, 4),
            "swampy_green_bubbling_water": (4, 4),
            "turquoise_river": (6, 2)
        ]
        let waterEntries = try manifest().filter { $0.category == .water }
        XCTAssertEqual(Set(waterEntries.map(\.id)), Set(expectedFootprints.keys))
        XCTAssertTrue(waterEntries.allSatisfy { $0.rotationXDegrees == 0.0 })
        XCTAssertTrue(waterEntries.allSatisfy { $0.defaultScale == 1.0 })
        XCTAssertTrue(waterEntries.allSatisfy { $0.snapBehavior == .water })
        XCTAssertTrue(waterEntries.allSatisfy { $0.placementRole == .water })
        for entry in waterEntries {
            let footprint = try XCTUnwrap(expectedFootprints[entry.id])
            XCTAssertEqual(entry.gridFootprint.width, footprint.width, "\(entry.id) width")
            XCTAssertEqual(entry.gridFootprint.depth, footprint.depth, "\(entry.id) depth")
        }
    }

    func testCreatureNormalizationIsUniformAndInvalidBoundsAreSafe() throws {
        let entry = try XCTUnwrap(try manifest().first { $0.id == "birds" })
        let model = Model(entry: entry, assetURL: URL(fileURLWithPath: entry.fileName))
        let parent = Entity()
        let valid = ModelEntity(mesh: .generateBox(size: [2, 1, 0.5]))
        valid.scale = [1, 1, 1]
        parent.addChild(valid)
        model.normalizePlacementSize(of: valid, relativeTo: parent, at: .zero)
        XCTAssertEqual(valid.scale.x, valid.scale.y, accuracy: 0.0001)
        XCTAssertEqual(valid.scale.y, valid.scale.z, accuracy: 0.0001)

        let empty = ModelEntity()
        empty.scale = [2, 2, 2]
        parent.addChild(empty)
        model.normalizePlacementSize(of: empty, relativeTo: parent, at: .zero)
        XCTAssertEqual(empty.scale, [2, 2, 2])
    }

    func testManifestResourcesAreResolvedAndNotPointers() throws {
        for entry in try manifest() {
            let asset=root.appendingPathComponent("App Ready USDZ").appendingPathComponent(entry.fileName)
            XCTAssertTrue(FileManager.default.fileExists(atPath:asset.path),entry.fileName)
            let data=try Data(contentsOf:asset); XCTAssertGreaterThan(data.count,1024,entry.fileName)
            XCTAssertFalse(String(data:data.prefix(200),encoding:.utf8)?.hasPrefix("version https://git-lfs.github.com/spec/v1") == true,"\(entry.fileName) is an unresolved LFS pointer; run git lfs install && git lfs pull")
            let thumbnail=root.appendingPathComponent("Thumbnails").appendingPathComponent(entry.thumbnailFileName)
            XCTAssertNotNil(UIImage(contentsOfFile:thumbnail.path),"missing/invalid \(entry.thumbnailFileName) for \(entry.id)")
        }
    }

    func testMissingManifestFileProducesControlledError() { XCTAssertThrowsError(try Data(contentsOf:root.appendingPathComponent("missing.json"))) }

    func testPlacementSizeFollowsGridFootprint() throws {
        let entries=try manifest()
        let island=try XCTUnwrap(entries.first { $0.id == "floating_island" })
        XCTAssertEqual(Model(entry:island,assetURL:URL(fileURLWithPath:"floating_island.usdz")).placementSize,0.54,accuracy:0.001)
    }

    func testGuideGridMarkerUsesConfiguredCellSize() throws {
        let dimensions = try XCTUnwrap(GuideGeometry.gridMarkerDimensions(footprint: .init(width: 2, depth: 3), cellSizeMeters: 0.125))
        XCTAssertEqual(dimensions.x, 0.25, accuracy: 0.0001)
        XCTAssertEqual(dimensions.y, 0.375, accuracy: 0.0001)
    }

    func testThreeByThreeGuideMarkerIsThirtyCentimetersAtDefaultGridSize() throws {
        let dimensions = try XCTUnwrap(GuideGeometry.gridMarkerDimensions(footprint: .init(width: 3, depth: 3), cellSizeMeters: GridSettings.default.cellSizeMeters))
        XCTAssertEqual(dimensions, SIMD2<Float>(0.30, 0.30))
    }

    func testNormalizedVisualOutlineDoesNotUseGridDimensionsAndPreservesAspectRatio() throws {
        let entry = AssetManifestEntry(id: "outline", fileName: "outline.usdz", displayName: "Outline", category: .decor,
                                       thumbnailFileName: "outline.png", defaultScale: 1, rotationXDegrees: 0,
                                       placementRole: .decor, gridFootprint: .init(width: 1, depth: 1), snapBehavior: .ground)
        let model = Model(entry: entry, assetURL: URL(fileURLWithPath: entry.fileName))
        model.modelEntity = ModelEntity(mesh: .generateBox(size: [4, 2, 1]))
        let bounds = try XCTUnwrap(model.normalizedHorizontalVisualBounds())
        XCTAssertEqual(bounds.x, model.placementSize, accuracy: 0.0001)
        XCTAssertEqual(bounds.x / bounds.y, 4, accuracy: 0.001)
        XCTAssertNotEqual(bounds, SIMD2<Float>(0.1, 0.1))
    }

    func testCatalogRotationIsAppliedBeforeHorizontalBoundsMeasurement() throws {
        let entry = AssetManifestEntry(id: "rotated", fileName: "rotated.usdz", displayName: "Rotated", category: .decor,
                                       thumbnailFileName: "rotated.png", defaultScale: 1, rotationXDegrees: 90,
                                       placementRole: .decor, gridFootprint: .init(width: 1, depth: 1), snapBehavior: .ground)
        let model = Model(entry: entry, assetURL: URL(fileURLWithPath: entry.fileName))
        model.modelEntity = ModelEntity(mesh: .generateBox(size: [4, 2, 1]))
        let bounds = try XCTUnwrap(model.normalizedHorizontalVisualBounds())
        XCTAssertEqual(bounds.x / bounds.y, 2, accuracy: 0.001)
    }

    func testGuideYawSwapsRectangularPresentationAtNinetyDegrees() {
        let dimensions = SIMD2<Float>(0.36, 0.12)
        XCTAssertEqual(GuideGeometry.presentedDimensions(dimensions, quarterTurns: 0), dimensions)
        XCTAssertEqual(GuideGeometry.presentedDimensions(dimensions, quarterTurns: 1), SIMD2<Float>(0.12, 0.36))
        XCTAssertEqual(GuideGeometry.presentedDimensions(dimensions, quarterTurns: 2), dimensions)
    }

    func testGuideScaleUpdatesOutlineWithoutChangingPlacementTransform() throws {
        let transform = Transform(scale: [2, 1, 0.5], rotation: simd_quatf(angle: .pi / 2, axis: [0, 1, 0]), translation: [1, 2, 3])
        let original = transform
        let scaled = try XCTUnwrap(GuideGeometry.scaledVisualDimensions([0.3, 0.2], scale: transform.scale))
        XCTAssertEqual(scaled, SIMD2<Float>(0.6, 0.1))
        XCTAssertEqual(transform.translation, original.translation)
        XCTAssertEqual(transform.rotation.vector, original.rotation.vector)
        XCTAssertEqual(transform.scale, original.scale)
    }

    func testInvalidGuideBoundsFallBackSafely() {
        XCTAssertFalse(GuideGeometry.validVisualDimensions([0, 1]))
        XCTAssertFalse(GuideGeometry.validVisualDimensions([.nan, 1]))
        XCTAssertFalse(GuideGeometry.validVisualDimensions([1, .infinity]))
        XCTAssertNil(GuideGeometry.scaledVisualDimensions([1, 1], scale: [.infinity, 1, 1]))
    }

    func testNormalizedBoundsCacheDoesNotCrossContaminateAssets() throws {
        func makeModel(id: String, width: Float) -> Model {
            let entry = AssetManifestEntry(id: id, fileName: "\(id).usdz", displayName: id, category: .decor,
                                           thumbnailFileName: "\(id).png", defaultScale: 1, rotationXDegrees: 0,
                                           placementRole: .decor, gridFootprint: .init(width: 1, depth: 1), snapBehavior: .ground)
            let model = Model(entry: entry, assetURL: URL(fileURLWithPath: entry.fileName))
            model.modelEntity = ModelEntity(mesh: .generateBox(size: [width, 1, 1]))
            return model
        }
        let wide = try XCTUnwrap(makeModel(id: "wide", width: 4).normalizedHorizontalVisualBounds())
        let square = try XCTUnwrap(makeModel(id: "square", width: 1).normalizedHorizontalVisualBounds())
        XCTAssertEqual(wide.x / wide.y, 4, accuracy: 0.001)
        XCTAssertEqual(square.x / square.y, 1, accuracy: 0.001)
    }

    func testTemporaryGuideEntitiesAreExcludedFromPersistence() throws {
        let manager = WorldManager()
        let root = Entity(); manager.activate(anchor: AnchorEntity(), buildRoot: root)
        let temporaryGuide = Entity(); temporaryGuide.name = "temporary-asset-size-outline"; root.addChild(temporaryGuide)
        let world = try XCTUnwrap(ScenePersistenceHelper.makeWorld(from: manager))
        XCTAssertTrue(world.placedAssets.isEmpty)
    }

    func testDefaultScaleIsExposedAsFinalSizeMultiplier() throws {
        let entry = try XCTUnwrap(try manifest().first { $0.id == "floating_island" })
        let model = Model(entry: entry, assetURL: URL(fileURLWithPath: entry.fileName))
        XCTAssertEqual(model.defaultScale, entry.defaultScale)
    }

    func testThreeObjectsKeepRootRelativeLayoutAtNewWorldLocation() throws {
        let rootA=matrix_identity_float4x4
        var rootB=matrix_identity_float4x4; rootB.columns.3=SIMD4(20,2,-7,1)
        let worlds:[SIMD3<Float>]=[[1,0,2],[4,1,-3],[-2,2,5]]
        let locals=worlds.map { point -> simd_float4x4 in var m=matrix_identity_float4x4; m.columns.3=SIMD4(point,1); return WorldTransformMath.localMatrix(world:m,rootWorld:rootA)! }
        XCTAssertEqual(locals.map{$0.columns.3.x},[1,4,-2])
        let restored=locals.map { rootB * $0 }
        for i in 1..<restored.count { XCTAssertEqual(restored[i].columns.3-restored[0].columns.3,locals[i].columns.3-locals[0].columns.3) }
    }

    func testSchemaV2RoundTripPreservesRotationScaleAndInstanceIDs() throws {
        let shared="whale"; let ids=[UUID(),UUID()]
        let scales: [CodableVector3] = [.init(x: 0.9, y: 0.9, z: 0.9), .init(x: 1.2, y: 1.2, z: 1.2)]
        let assets=ids.enumerated().map { i,id in SavedPlacedAsset(id:id,catalogAssetID:shared,assetFileName:"whale.usdz",displayName:"Whale",category:.creatures,localTransform:CodableTransform(position:.init(x:Float(i),y:2,z:3),rotation:.init(x:0,y:0.7071067,z:0,w:0.7071067),scale:scales[i])) }
        let world=SavedWorld(id:UUID(),name:"No required island",createdAt:Date(),updatedAt:Date(),placedAssets:assets,thumbnailFileName:nil)
        let decoded=try JSONDecoder().decode(SavedWorld.self,from:JSONEncoder().encode(world))
        XCTAssertEqual(decoded.schemaVersion,2); XCTAssertEqual(decoded.placedAssets.map(\.id),ids); XCTAssertEqual(decoded.placedAssets[0].localTransform.rotation,assets[0].localTransform.rotation); XCTAssertEqual(decoded.placedAssets.map(\.localTransform.scale),scales)
    }

    func testWorldWithNoIslandAndMultipleIslandsRoundTrips() throws {
        let empty=SavedWorld(id:UUID(),name:"Empty",createdAt:Date(),updatedAt:Date(),placedAssets:[],thumbnailFileName:nil)
        XCTAssertTrue(try JSONDecoder().decode(SavedWorld.self,from:JSONEncoder().encode(empty)).placedAssets.isEmpty)
        let island=SavedPlacedAsset(id:UUID(),catalogAssetID:"forest_island",assetFileName:"forest_island.usdz",displayName:"Forest Island",category:.land,localTransform:.init(position:.zero,rotation:.identity,scale:.one))
        let multi=SavedWorld(id:UUID(),name:"Multiple",createdAt:Date(),updatedAt:Date(),placedAssets:[island,SavedPlacedAsset(id:UUID(),catalogAssetID:island.catalogAssetID,assetFileName:island.assetFileName,displayName:island.displayName,category:island.category,localTransform:island.localTransform)],thumbnailFileName:nil)
        XCTAssertEqual(try JSONDecoder().decode(SavedWorld.self,from:JSONEncoder().encode(multi)).placedAssets.count,2)
    }

    func testLegacySchemaIsExplicitlyUnsupported() throws {
        let legacy = "{\"id\":\"\(UUID().uuidString)\",\"name\":\"Legacy\",\"createdAt\":0,\"updatedAt\":0,\"placedAssets\":[]}".data(using: .utf8)!
        XCTAssertThrowsError(try JSONDecoder().decode(SavedWorld.self,from:legacy)) { XCTAssertTrue($0 is SavedWorldCompatibilityError) }
    }

    func testNonFiniteTransformIsRejected() throws {
        let asset=SavedPlacedAsset(id:UUID(),catalogAssetID:"tree",assetFileName:"tree.usdz",displayName:"Tree",category:.trees,localTransform:.init(position:.init(x:.infinity,y:0,z:0),rotation:.identity,scale:.one))
        let world=SavedWorld(id:UUID(),name:"Bad",createdAt:Date(),updatedAt:Date(),placedAssets:[asset],thumbnailFileName:nil)
        let encoder=JSONEncoder(); encoder.nonConformingFloatEncodingStrategy = .convertToString(positiveInfinity:"Infinity",negativeInfinity:"-Infinity",nan:"NaN")
        let decoder=JSONDecoder(); decoder.nonConformingFloatDecodingStrategy = .convertFromString(positiveInfinity:"Infinity",negativeInfinity:"-Infinity",nan:"NaN")
        XCTAssertThrowsError(try decoder.decode(SavedWorld.self,from:encoder.encode(world)))
    }

    func testPlacementNormalizationMatchesGuideAtArbitraryYawAndKeepsHeight() throws {
        let entry = AssetManifestEntry(id: "yaw", fileName: "yaw.usdz", displayName: "Yaw", category: .decor,
                                       thumbnailFileName: "yaw.png", defaultScale: 0.5, rotationXDegrees: 90,
                                       placementRole: .decor, gridFootprint: .init(width: 2, depth: 1), snapBehavior: .ground)
        let model = Model(entry: entry, assetURL: URL(fileURLWithPath: entry.fileName))
        model.modelEntity = ModelEntity(mesh: .generateBox(size: [4, 2, 1]))
        let guide = try XCTUnwrap(model.normalizedHorizontalVisualBounds())
        let parent = Entity()
        let baseline = try XCTUnwrap(model.makePlacementEntity(using: .identity))
        parent.addChild(baseline)
        for angle in [Float(0), .pi / 4, .pi / 2] {
            let pending = Transform(scale: .one, rotation: simd_quatf(angle: angle, axis: [0, 1, 0]), translation: [1, 0.26, -2])
            let placed = try XCTUnwrap(model.makePlacementEntity(using: pending))
            parent.addChild(placed)
            XCTAssertEqual(placed.scale.x, baseline.scale.x, accuracy: 0.00001)
            XCTAssertEqual(placed.scale.y, baseline.scale.y, accuracy: 0.00001)
            XCTAssertEqual(placed.scale.z, baseline.scale.z, accuracy: 0.00001)
            let bounds = placed.visualBounds(relativeTo: parent)
            let expectedX = abs(cos(angle)) * guide.x + abs(sin(angle)) * guide.y
            let expectedZ = abs(sin(angle)) * guide.x + abs(cos(angle)) * guide.y
            XCTAssertEqual(bounds.extents.x, expectedX, accuracy: 0.0001)
            XCTAssertEqual(bounds.extents.z, expectedZ, accuracy: 0.0001)
            XCTAssertEqual(bounds.center.x, pending.translation.x, accuracy: 0.0001)
            XCTAssertEqual(bounds.center.z, pending.translation.z, accuracy: 0.0001)
            XCTAssertEqual(bounds.min.y, pending.translation.y, accuracy: 0.0001)
        }
        XCTAssertEqual(model.modelEntity?.scale, SIMD3<Float>.one)
    }

    func testRenderedRectangularFootprintRotatesExactlyOnce() throws {
        let root = Entity()
        let visuals = GridVisualController()
        let view = ARView(frame: .zero, cameraMode: .nonAR, automaticallyConfigureSession: false)
        let footprint = GridFootprint(width: 2, depth: 3)
        for turns in 0..<4 {
            let result = try XCTUnwrap(GridSnapResolver.resolve(rawLocalTransform: .identity, footprint: footprint,
                                                              snapBehavior: .ground, settings: .default, requestedQuarterTurns: turns))
            visuals.showPreview(result: result, settings: .default, visualBounds: nil, footprint: footprint,
                                showsFootprint: true, root: root, rootWorldTransform: matrix_identity_float4x4, in: view)
            let marker = try XCTUnwrap(root.children.first { $0.name == "temporary-grid-footprint-marker" })
            let bounds = marker.visualBounds(relativeTo: root)
            XCTAssertEqual(bounds.extents.x, Float(result.effectiveFootprint.width) * GridSettings.default.cellSizeMeters, accuracy: 0.0001)
            XCTAssertEqual(bounds.extents.z, Float(result.effectiveFootprint.depth) * GridSettings.default.cellSizeMeters, accuracy: 0.0001)
        }
    }

    func testLatestCatalogRequestWinsAndDismissalRejectsCompletion() {
        let settings = PlacementSettings()
        let older = settings.beginModelSelection()
        let newer = settings.beginModelSelection()
        let tree = placementModel(id: "tree")
        let rock = placementModel(id: "rock")
        XCTAssertFalse(settings.completeModelSelection(tree, requestID: older))
        XCTAssertTrue(settings.completeModelSelection(rock, requestID: newer))
        XCTAssertFalse(settings.completeModelSelection(tree, requestID: older))
        XCTAssertTrue(settings.selectedModel === rock)
        let dismissed = settings.beginModelSelection()
        settings.cancelModelSelection()
        XCTAssertFalse(settings.completeModelSelection(tree, requestID: dismissed))
        XCTAssertTrue(settings.selectedModel === rock)
    }

    func testRepeatedModelLoadsSharePublisherAndCompleteEveryWaiterOnMainThread() {
        let entry = AssetManifestEntry(id: "shared", fileName: "shared.usdz", displayName: "Shared", category: .decor,
                                       thumbnailFileName: "shared.png", defaultScale: 1, rotationXDegrees: 0,
                                       placementRole: .decor, gridFootprint: .init(width: 1, depth: 1), snapBehavior: .ground)
        let publisher = PassthroughSubject<ModelEntity, Error>()
        var loadCount = 0
        let model = Model(entry: entry, assetURL: URL(fileURLWithPath: entry.fileName), entityLoader: { _ in
            loadCount += 1
            return publisher.eraseToAnyPublisher()
        })
        let loaded = expectation(description: "Both saved instances finish loading")
        loaded.expectedFulfillmentCount = 2
        for _ in 0..<2 {
            model.asyncLoadModelEntity { success, error in
                XCTAssertTrue(Thread.isMainThread)
                XCTAssertTrue(success)
                XCTAssertNil(error)
                loaded.fulfill()
            }
        }
        XCTAssertEqual(loadCount, 1)
        let source = ModelEntity(mesh: .generateBox(size: 0.1))
        DispatchQueue.global().async {
            publisher.send(source)
            publisher.send(completion: .finished)
        }
        wait(for: [loaded], timeout: 2)
        XCTAssertTrue(model.modelEntity === source)
        model.asyncLoadModelEntity { success, _ in XCTAssertTrue(success) }
        XCTAssertEqual(loadCount, 1)
    }

    func testFailedSharedModelLoadCompletesEveryWaiterAndCanRetry() {
        let entry = AssetManifestEntry(id: "failed", fileName: "failed.usdz", displayName: "Failed", category: .decor,
                                       thumbnailFileName: "failed.png", defaultScale: 1, rotationXDegrees: 0,
                                       placementRole: .decor, gridFootprint: .init(width: 1, depth: 1), snapBehavior: .ground)
        var loadCount = 0
        let model = Model(entry: entry, assetURL: URL(fileURLWithPath: entry.fileName), entityLoader: { _ in
            loadCount += 1
            return Fail<ModelEntity, Error>(error: NSError(domain: "ModelLoad", code: 1)).eraseToAnyPublisher()
        })
        let failed = expectation(description: "All waiters observe failure")
        failed.expectedFulfillmentCount = 2
        for _ in 0..<2 {
            model.asyncLoadModelEntity { success, error in
                XCTAssertFalse(success)
                XCTAssertNotNil(error)
                XCTAssertTrue(Thread.isMainThread)
                failed.fulfill()
            }
        }
        wait(for: [failed], timeout: 2)
        XCTAssertEqual(loadCount, 1)
        let retried = expectation(description: "Failure permits another load")
        model.asyncLoadModelEntity { success, error in
            XCTAssertFalse(success); XCTAssertNotNil(error); retried.fulfill()
        }
        wait(for: [retried], timeout: 2)
        XCTAssertEqual(loadCount, 2)
    }

    func testSavedWorldRestoreRejectsDuplicateCancelledResetAndReplacedRequests() throws {
        let manager = WorldManager()
        let world = SavedWorld(id: UUID(), name: "World", createdAt: Date(), updatedAt: Date(), placedAssets: [], thumbnailFileName: nil)
        manager.loadWorld(world)
        let first = try XCTUnwrap(manager.beginPendingWorldRestore(worldID: world.id))
        XCTAssertNil(manager.beginPendingWorldRestore(worldID: world.id))
        XCTAssertTrue(manager.isPendingWorldRestoreCurrent(first, worldID: world.id))
        manager.cancelPendingWorldPlacement()
        XCTAssertFalse(manager.isPendingWorldRestoreCurrent(first, worldID: world.id))
        manager.loadWorld(world)
        let second = try XCTUnwrap(manager.beginPendingWorldRestore(worldID: world.id))
        manager.loadWorld(world)
        XCTAssertFalse(manager.isPendingWorldRestoreCurrent(second, worldID: world.id))
        let third = try XCTUnwrap(manager.beginPendingWorldRestore(worldID: world.id))
        manager.resetActiveWorld()
        XCTAssertFalse(manager.isPendingWorldRestoreCurrent(third, worldID: world.id))
        XCTAssertNotNil(manager.pendingWorldForPlacement) // Opening a new AR view preserves the pending world.
    }


    func testGridCoordinateOverflowFromSavedSettingsFailsSafely() throws {
        let saved = SavedGridConfiguration(cellSizeMeters: Float.leastNonzeroMagnitude, rotationStepDegrees: 90, wasEnabled: true)
        let decoded = try JSONDecoder().decode(SavedGridConfiguration.self, from: JSONEncoder().encode(saved))
        XCTAssertNil(GridSnapResolver.resolve(rawLocalTransform: Transform(translation: [1, 0, 1]),
                                             footprint: .init(width: 1, depth: 1), snapBehavior: .ground,
                                             settings: decoded.validatedSettings, requestedQuarterTurns: 0))
        XCTAssertNil(GridSnapResolver.resolve(rawLocalTransform: Transform(translation: [.greatestFiniteMagnitude, 0, 1]),
                                             footprint: .init(width: 1, depth: 1), snapBehavior: .ground,
                                             settings: .default, requestedQuarterTurns: 0))
        let normal = try XCTUnwrap(GridSnapResolver.resolve(rawLocalTransform: Transform(translation: [0.12, 0.7, -0.24]),
                                                          footprint: .init(width: 1, depth: 1), snapBehavior: .ground,
                                                          settings: .default, requestedQuarterTurns: 0))
        XCTAssertEqual(normal.transform.translation.x, 0.1, accuracy: 0.0001)
        XCTAssertEqual(normal.transform.translation.y, 0.7, accuracy: 0.0001)
        XCTAssertEqual(normal.transform.translation.z, -0.2, accuracy: 0.0001)
    }

    private func multilevelSupport() throws -> ModelEntity {
        let xs: [Float] = [-2, -1, -0.8, -0.5, 0.5, 0.8, 1, 2]
        let ys: [Float] = [0.50, 0.50, 0.30, 0.14, 0.14, 0.30, 0.50, 0.50]
        var positions: [SIMD3<Float>] = [], indices: [UInt32] = []
        for (x, y) in zip(xs, ys) { positions += [[x, y, -1], [x, y, 1]] }
        for strip in 0..<(xs.count - 1) {
            let a = UInt32(strip * 2)
            indices += [a, a + 1, a + 2, a + 2, a + 1, a + 3]
        }
        var descriptor = MeshDescriptor(name: "multilevel-island")
        descriptor.positions = MeshBuffers.Positions(positions)
        descriptor.primitives = .triangles(indices)
        return ModelEntity(mesh: try MeshResource.generate(from: [descriptor]))
    }

    @MainActor
    func testNativeStaticSupportCollisionReportsBeachMiddleAndUpperSurface() async throws {
        let view = ARView(frame: .zero, cameraMode: .nonAR, automaticallyConfigureSession: false)
        let anchor = AnchorEntity(world: SIMD3<Float>.zero); view.scene.addAnchor(anchor)
        let support = try multilevelSupport(); anchor.addChild(support)
        support.generateCollisionShapes(recursive: true)
        let convexBeach = try XCTUnwrap(view.scene.raycast(origin: [0, 2, 0], direction: [0, -1, 0], length: 10, query: .nearest).first)
        XCTAssertEqual(convexBeach.position.y, 0.50, accuracy: 0.0001)
        let prepared = await PlacementCollisionGeometry.prepareSupport(support)
        XCTAssertTrue(prepared)
        for (x, height) in [(Float(0), Float(0.14)), (0.8, 0.30), (1.5, 0.50)] {
            let hit = try XCTUnwrap(view.scene.raycast(origin: [x, 2, 0], direction: [0, -1, 0], length: 10, query: .nearest).first)
            XCTAssertEqual(hit.position.y, height, accuracy: 0.0001)
            XCTAssertGreaterThanOrEqual(hit.normal.y, PlacementTargetPolicy.minimumUpwardNormalDot - 0.0001)
        }
        XCTAssertTrue(view.scene.raycast(origin: [3, 2, 0], direction: [0, -1, 0], length: 10, query: .nearest).isEmpty)
    }

    @MainActor
    func testNativeSupportCollisionHonorsChildAndEditedRootTransforms() async throws {
        let view = ARView(frame: .zero, cameraMode: .nonAR, automaticallyConfigureSession: false)
        let anchor = AnchorEntity(world: SIMD3<Float>.zero); view.scene.addAnchor(anchor)
        let support = ModelEntity(); anchor.addChild(support)
        let child = try multilevelSupport(); child.position.y = 0.10; support.addChild(child)
        let prepared = await PlacementCollisionGeometry.prepareSupport(support)
        XCTAssertTrue(prepared)
        support.scale = [0.5, 2, 0.75]
        support.position = [2, 0.3, -1]
        support.orientation = simd_quatf(angle: 0.8, axis: [0, 1, 0])
        let origin = support.convert(position: [0, 2, 0], to: nil)
        let hit = try XCTUnwrap(view.scene.raycast(origin: origin, direction: [0, -1, 0], length: 10, query: .nearest).first)
        XCTAssertEqual(hit.position.y, 0.3 + 2 * (0.14 + 0.10), accuracy: 0.0001)
    }

    func testPreparedBottomAlignmentUsesCapturedHeightForPivotsScalesAndModes() throws {
        let (manager, root) = activeManager()
        let (supportID, support) = registeredObject(id: "forest_island", name: "Island", in: manager, root: root)
        support.components.set(PlacementSupportCollision(preparationID: UUID(), isReady: true))
        // The support's actual bounds maximum is 0.50 m; it must not supply contact height.
        support.scale = [1, 10, 1]
        XCTAssertEqual(support.visualBounds(relativeTo: root).max.y, 0.50, accuracy: 0.0001)
        let entries = try manifest().filter { ["tree", "rock", "flowers", "crabs", "grass"].contains($0.id) }
        XCTAssertEqual(entries.count, 5)
        for entry in entries {
            for pivotY in [Float(0), 1, -1] {
                let model = Model(entry: entry, assetURL: URL(fileURLWithPath: entry.fileName))
                let source = ModelEntity()
                let child = ModelEntity(mesh: .generateBox(size: [1, 2, 0.7]))
                child.position = [0.3, pivotY, pivotY]; source.addChild(child)
                model.modelEntity = source
                let geometry = try XCTUnwrap(model.preparedPlacementGeometry())
                XCTAssertEqual(geometry.id, model.preparedPlacementGeometry()?.id)
                for height in [Float(0.14), 0.30, 0.50] {
                    for mode in [PlacementMode.free, .grid] {
                        for steps in [-2, 0, 3] {
                            let settings = PlacementSettings(); settings.selectedModel = model
                            settings.setPlacementMode(mode)
                            for _ in 0..<abs(steps) { settings.adjustPendingHeight(steps < 0 ? .lower : .raise) }
                            let contact = Transform(scale: [1.4, 1.4, 1.4], rotation: simd_quatf(angle: 0.37, axis: [0, 1, 0]), translation: [0.13, height, -0.27])
                            let base = mode == .grid
                                ? try XCTUnwrap(GridSnapResolver.resolve(rawLocalTransform: contact, footprint: entry.gridFootprint,
                                                                        snapBehavior: entry.snapBehavior, settings: .default, requestedQuarterTurns: 1)).transform
                                : contact
                            let aligned = try XCTUnwrap(geometry.rootTransform(for: base))
                            let finalRoot = try XCTUnwrap(settings.transformByApplyingPendingHeight(to: aligned))
                            let finalGuide = try XCTUnwrap(settings.transformByApplyingPendingHeight(to: base))
                            var solution = PendingPlacementSolution(id: UUID(), selectedAssetID: model.id,
                                                                    rawWorldTransform: matrix_identity_float4x4, rootLocalTransform: finalGuide,
                                                                    targetSource: .placedObject, supportingObjectID: supportID,
                                                                    capturedSurfaceHeight: height, gridCoordinateX: nil, gridCoordinateZ: nil,
                                                                    isValid: true, capturedAt: Date())
                            solution.preparedModelID = geometry.id; solution.preparedRootTransform = finalRoot
                            settings.publish(solution)
                            let captured = try XCTUnwrap(settings.capturePlacement(for: model))
                            XCTAssertTrue(manager.isPlacementSupportValid(source: captured.solution.targetSource, instanceID: captured.solution.supportingObjectID))
                            let placed = try XCTUnwrap(model.makePlacementEntity(resolvedTransform: try XCTUnwrap(captured.solution.preparedRootTransform), preparationID: try XCTUnwrap(captured.solution.preparedModelID)))
                            root.addChild(placed); manager.register(placed, model: model)
                            let expected = height + Float(steps) * VerticalAdjustmentConfiguration.stepMeters
                            XCTAssertEqual(placed.visualBounds(relativeTo: root).min.y, expected, accuracy: 0.0001, "\(entry.id) \(mode) pivot=\(pivotY)")
                            XCTAssertEqual(captured.solution.rootLocalTransform.translation.y, expected, accuracy: 0.0001)
                            if mode == .free {
                                XCTAssertEqual(finalGuide.translation.x, contact.translation.x)
                                XCTAssertEqual(finalGuide.translation.z, contact.translation.z)
                            } else {
                                XCTAssertEqual(finalGuide.translation.x, 0.1, accuracy: 0.0001)
                                XCTAssertEqual(finalGuide.translation.z, -0.3, accuracy: 0.0001)
                            }
                            XCTAssertTrue(placed.parent === root)
                            XCTAssertFalse(placed.parent === support)
                            let world = try XCTUnwrap(ScenePersistenceHelper.makeWorld(from: manager))
                            let decoded = try JSONDecoder().decode(SavedWorld.self, from: JSONEncoder().encode(world))
                            let saved = try XCTUnwrap(decoded.placedAssets.first { $0.catalogAssetID == model.id })
                            let restored = source.clone(recursive: true); root.addChild(restored)
                            XCTAssertTrue(SavedPlacedAssetRestorer.apply(saved, to: restored, under: root))
                            XCTAssertEqual(restored.position, placed.position)
                            XCTAssertEqual(restored.scale, placed.scale)
                            XCTAssertEqual(restored.orientation.vector, placed.orientation.vector)
                            restored.removeFromParent(); manager.remove(entity: placed)
                        }
                    }
                }
                XCTAssertEqual(child.position, SIMD3<Float>(0.3, pivotY, pivotY))
            }
        }
    }

    func testInvalidPreparationAndStalePreparedModelFailSafely() throws {
        let model = placementModel(id: "tree")
        XCTAssertNil(model.preparedPlacementGeometry())
        model.modelEntity = ModelEntity()
        XCTAssertNil(model.preparedPlacementGeometry())
        model.modelEntity = ModelEntity(mesh: .generateBox(size: 1))
        let geometry = try XCTUnwrap(model.preparedPlacementGeometry())
        let final = try XCTUnwrap(geometry.rootTransform(for: .identity))
        XCTAssertNil(geometry.rootTransform(for: Transform(scale: .zero)))
        XCTAssertNil(geometry.rootTransform(for: Transform(translation: [.nan, 0, 0])))
        XCTAssertFalse(PreparedPlacementGeometry.valid(BoundingBox(min: [.nan, 0, 0], max: [1, 1, 1])))
        XCTAssertFalse(PreparedPlacementGeometry.valid(BoundingBox(min: .zero, max: .zero)))
        model.modelEntity = ModelEntity(mesh: .generateBox(size: 2))
        XCTAssertNil(model.makePlacementEntity(resolvedTransform: final, preparationID: geometry.id))
    }

    func testMissingSelectionNonFiniteSolutionAndDeletedSupportAreRejected() throws {
        let (manager, root) = activeManager()
        let (supportID, support) = registeredObject(id: "island", name: "Island", in: manager, root: root)
        XCTAssertFalse(manager.isPlacementSupportValid(source: .placedObject, instanceID: supportID))
        support.components.set(PlacementSupportCollision(preparationID: UUID(), isReady: true))
        XCTAssertTrue(manager.isPlacementSupportValid(source: .placedObject, instanceID: supportID))
        manager.remove(entity: support)
        XCTAssertFalse(manager.isPlacementSupportValid(source: .placedObject, instanceID: supportID))
        XCTAssertFalse(manager.isPlacementSupportValid(source: .placedObject, instanceID: UUID()))
        XCTAssertTrue(manager.isPlacementSupportValid(source: .arPlane, instanceID: nil))
        XCTAssertFalse(manager.isPlacementSupportValid(source: .arPlane, instanceID: supportID))
        let settings = PlacementSettings(), model = placementModel(id: "tree")
        let solution = PendingPlacementSolution(id: UUID(), selectedAssetID: model.id, rawWorldTransform: matrix_identity_float4x4,
                                                rootLocalTransform: Transform(translation: [0, 0.14, 0]), targetSource: .arPlane,
                                                supportingObjectID: nil, capturedSurfaceHeight: 0.14, gridCoordinateX: nil, gridCoordinateZ: nil,
                                                isValid: true, capturedAt: Date())
        settings.publish(solution)
        XCTAssertNil(settings.capturePlacement(for: model))
        settings.selectedModel = model; settings.publish(solution)
        XCTAssertNotNil(settings.capturePlacement(for: model))
        var badWorld = matrix_identity_float4x4; badWorld.columns.3.y = .nan
        let invalid = PendingPlacementSolution(id: UUID(), selectedAssetID: model.id, rawWorldTransform: badWorld,
                                               rootLocalTransform: .identity, targetSource: .arPlane, supportingObjectID: nil,
                                               capturedSurfaceHeight: 0, gridCoordinateX: nil, gridCoordinateZ: nil,
                                               isValid: true, capturedAt: Date())
        XCTAssertFalse(invalid.canConfirm(assetID: model.id))
    }


    func testNonFinitePendingHeightOrLocalTransformCannotConfirm() {
        for (local, height) in [(Transform(translation: [.nan, 0, 0]), Float(0.14)),
                                (Transform.identity, Float.infinity)] {
            let solution = PendingPlacementSolution(id: UUID(), selectedAssetID: "tree", rawWorldTransform: matrix_identity_float4x4,
                                                    rootLocalTransform: local, targetSource: .arPlane, supportingObjectID: nil,
                                                    capturedSurfaceHeight: height, gridCoordinateX: nil, gridCoordinateZ: nil,
                                                    isValid: true, capturedAt: Date())
            XCTAssertFalse(solution.canConfirm(assetID: "tree"))
        }
    }

    func testObjectToFloorTransitionDoesNotRetainSupportHeightOrMoveWorldRoot() throws {
        let (manager, root) = activeManager()
        let anchor = try XCTUnwrap(manager.activeAnchor)
        let initialAnchor = anchor.transform
        let model = placementModel(id: "tree"); model.modelEntity = ModelEntity(mesh: .generateBox(size: 1))
        let geometry = try XCTUnwrap(model.preparedPlacementGeometry())
        let settings = PlacementSettings(); settings.selectedModel = model; settings.adjustPendingHeight(.raise)
        let island = try XCTUnwrap(PlacementTargetPolicy.select(objectCandidate: objectCandidate(position: [0.13, 0.14, -0.27]), planeTarget: planeTarget(position: [0.13, 0, -0.27])))
        let floor = try XCTUnwrap(PlacementTargetPolicy.select(objectCandidate: nil, planeTarget: planeTarget(position: [0.13, 0, -0.27])))
        XCTAssertEqual(island.source, .placedObject)
        XCTAssertEqual(floor.source, .arPlane); XCTAssertNil(floor.supportingObjectID)
        for (target, expectedBottom) in [(island, Float(0.16)), (floor, Float(0.02))] {
            let local = Transform(matrix: try XCTUnwrap(WorldTransformMath.localMatrix(world: target.worldTransform, rootWorld: root.transformMatrix(relativeTo: nil))))
            let aligned = try XCTUnwrap(geometry.rootTransform(for: local))
            let final = try XCTUnwrap(settings.transformByApplyingPendingHeight(to: aligned))
            let placed = try XCTUnwrap(model.makePlacementEntity(resolvedTransform: final, preparationID: geometry.id)); root.addChild(placed)
            XCTAssertEqual(placed.visualBounds(relativeTo: root).min.y, expectedBottom, accuracy: 0.0001)
            placed.removeFromParent()
        }
        XCTAssertEqual(anchor.position, initialAnchor.translation)
        XCTAssertEqual(anchor.orientation.vector, initialAnchor.rotation.vector)
        XCTAssertEqual(anchor.scale, initialAnchor.scale)
    }

}

extension Little_World_BuilderTests {
    func testHeightHistorySequencesAndExhaustedUndo() {
        let sequences: [[VerticalAdjustmentDirection]] = [
            [.raise], [.raise, .raise, .raise, .raise], [.lower, .lower, .lower],
            [.raise, .lower, .lower, .raise, .raise]
        ]
        for sequence in sequences {
            let (manager, root) = activeManager()
            let (id, entity) = registeredObject(id: "tree", name: "Tree", in: manager, root: root)
            entity.position.y = 0.137
            manager.select(instanceID: id)
            XCTAssertFalse(manager.undoSelectedHeightAdjustment())
            var prior: [Float] = []
            for direction in sequence {
                prior.append(entity.position.y)
                XCTAssertTrue(manager.adjustSelectedHeight(direction))
            }
            for y in prior.reversed() {
                XCTAssertTrue(manager.heightAdjustmentState.canUndo)
                XCTAssertTrue(manager.undoSelectedHeightAdjustment())
                XCTAssertEqual(entity.position.y, y)
            }
            XCTAssertEqual(entity.position.y, 0.137)
            XCTAssertFalse(manager.heightAdjustmentState.canUndo)
            XCTAssertFalse(manager.undoSelectedHeightAdjustment())
        }
    }

    func testNewHeightAdjustmentAfterUndoKeepsLinearHistory() {
        let (manager, root) = activeManager()
        let (id, entity) = registeredObject(id: "tree", name: "Tree", in: manager, root: root)
        entity.position.y = 0.24; manager.select(instanceID: id)
        manager.adjustSelectedHeight(.raise); let intermediate = entity.position.y
        manager.adjustSelectedHeight(.raise); manager.undoSelectedHeightAdjustment()
        manager.adjustSelectedHeight(.lower)
        XCTAssertEqual(manager.heightEditSession?.undoStack, [0.24, intermediate])
        XCTAssertTrue(manager.undoSelectedHeightAdjustment()); XCTAssertEqual(entity.position.y, intermediate)
        XCTAssertTrue(manager.undoSelectedHeightAdjustment()); XCTAssertEqual(entity.position.y, 0.24)
        XCTAssertFalse(manager.undoSelectedHeightAdjustment())
    }

    func testHeightResetAfterAdjustmentsAndUndoClearsHistory() {
        for undoCount in 0...2 {
            let (manager, root) = activeManager()
            let (id, entity) = registeredObject(id: "fish", name: "Fish", in: manager, root: root)
            entity.position.y = -0.083; manager.select(instanceID: id)
            XCTAssertFalse(manager.heightAdjustmentState.canReset)
            XCTAssertTrue(manager.resetSelectedHeight())
            for direction in [VerticalAdjustmentDirection.raise, .lower, .lower, .raise, .raise] {
                XCTAssertTrue(manager.adjustSelectedHeight(direction))
            }
            for _ in 0..<undoCount { XCTAssertTrue(manager.undoSelectedHeightAdjustment()) }
            XCTAssertTrue(manager.resetSelectedHeight())
            XCTAssertEqual(entity.position.y, -0.083)
            XCTAssertEqual(manager.heightEditSession?.undoStack, [])
            XCTAssertFalse(manager.heightAdjustmentState.canUndo)
            XCTAssertFalse(manager.heightAdjustmentState.canReset)
            XCTAssertFalse(manager.undoSelectedHeightAdjustment())
        }
    }

    func testHeightResetAfterOneAndMultipleRaises() {
        for count in [1, 4] {
            let (manager, root) = activeManager()
            let (id, entity) = registeredObject(id: "tree", name: "Tree", in: manager, root: root)
            entity.position.y = 0.24; manager.select(instanceID: id)
            for _ in 0..<count { XCTAssertTrue(manager.adjustSelectedHeight(.raise)) }
            XCTAssertTrue(manager.heightAdjustmentState.canReset)
            XCTAssertTrue(manager.resetSelectedHeight())
            XCTAssertEqual(entity.position.y, 0.24)
            XCTAssertFalse(manager.heightAdjustmentState.canUndo)
            XCTAssertFalse(manager.heightAdjustmentState.canReset)
        }
    }

    func testHeightHistoryLimitRetainsResetBaseline() {
        let (manager, root) = activeManager()
        let (id, entity) = registeredObject(id: "birds", name: "Birds", in: manager, root: root)
        entity.position.y = 0.426; manager.select(instanceID: id)
        let count = HeightEditSession.maximumHistoryCount
        for _ in 0..<(count + 17) { XCTAssertTrue(manager.adjustSelectedHeight(.raise)) }
        XCTAssertEqual(manager.heightEditSession?.undoStack.count, count)
        for _ in 0..<count { XCTAssertTrue(manager.undoSelectedHeightAdjustment()) }
        XCTAssertFalse(manager.undoSelectedHeightAdjustment())
        XCTAssertNotEqual(entity.position.y, 0.426)
        XCTAssertTrue(manager.heightAdjustmentState.canReset)
        XCTAssertTrue(manager.resetSelectedHeight())
        XCTAssertEqual(entity.position.y, 0.426)
    }

    func testHeightUndoAndResetPreserveNewerTransformAndOtherObjects() throws {
        let (manager, root) = activeManager()
        let (id, entity) = registeredObject(id: "tree", name: "Tree", in: manager, root: root)
        let (_, other) = registeredObject(id: "birds", name: "Birds", in: manager, root: root)
        let child = ModelEntity(mesh: .generateBox(size: 0.1)); child.position = [3, 4, 5]; entity.addChild(child)
        let childBefore = child.transform; let otherBefore = other.transform
        entity.position = [1, 0.137, 2]; manager.select(instanceID: id)
        manager.adjustSelectedHeight(.raise); let firstY = entity.position.y
        entity.transform = SelectionTransformEditor.rotated(entity.transform, radians: 0.7)
        entity.transform = SelectionTransformEditor.scaled(entity.transform, factor: 1.3)
        entity.position.x = 7; entity.position.z = -9
        let rotation = entity.orientation.vector; let scale = entity.scale
        // Gesture/UI refresh of the same selection must not replace its baseline/history.
        manager.select(instanceID: id); manager.adjustSelectedHeight(.raise)
        XCTAssertTrue(manager.undoSelectedHeightAdjustment()); XCTAssertEqual(entity.position.y, firstY)
        XCTAssertTrue(manager.resetSelectedHeight()); XCTAssertEqual(entity.position.y, 0.137)
        XCTAssertEqual(entity.position.x, 7); XCTAssertEqual(entity.position.z, -9)
        XCTAssertEqual(entity.orientation.vector, rotation); XCTAssertEqual(entity.scale, scale)
        XCTAssertEqual(child.transform.matrix, childBefore.matrix)
        XCTAssertEqual(other.transform.matrix, otherBefore.matrix)
        XCTAssertTrue(entity.parent === root)
        let resolved = try XCTUnwrap(PlacedObjectResolver.registeredRoot(from: child, buildRoot: root))
        XCTAssertTrue(resolved.entity === entity)
        XCTAssertTrue(manager.select(instanceID: resolved.component.instanceID))
        XCTAssertTrue(manager.adjustSelectedHeight(.lower))
        XCTAssertEqual(child.transform.matrix, childBefore.matrix)
    }

    func testHeightSessionsAreIsolatedAcrossTreeBirdsFishAndReselection() {
        let (manager, root) = activeManager()
        for (asset, y) in [("tree", Float(0.137)), ("birds", 0.426), ("fish", -0.083)] {
            let (id, entity) = registeredObject(id: asset, name: asset, in: manager, root: root)
            entity.position.y = y; manager.select(instanceID: id)
            XCTAssertEqual(manager.heightEditSession?.startingLocalY, y)
            XCTAssertFalse(manager.heightAdjustmentState.canUndo)
            manager.adjustSelectedHeight(.raise); let editedY = entity.position.y
            manager.clearSelection(); XCTAssertNil(manager.heightEditSession)
            manager.select(instanceID: id)
            XCTAssertEqual(manager.heightEditSession?.startingLocalY, editedY)
            XCTAssertFalse(manager.heightAdjustmentState.canUndo)
            XCTAssertFalse(manager.heightAdjustmentState.canReset)
            manager.adjustSelectedHeight(.lower)
        }
    }

    func testHeightSessionCleanupAtEveryWorldAndEditBoundary() throws {
        let endings: [(WorldManager, UUID, ModelEntity) -> Void] = [
            { m, _, _ in m.clearSelection() }, { m, _, _ in _ = m.removeSelected() },
            { m, _, e in m.remove(entity: e) }, { m, _, _ in m.resetActiveWorld() },
            { m, _, _ in m.beginPlacingAsset(catalogAssetID: "tree") },
            { m, _, _ in m.beginPlacingSavedWorld(id: UUID()) },
            { m, _, _ in m.finishPlacement() },
            { m, _, _ in
                let anchor = AnchorEntity(world: .zero); let root = Entity(); anchor.addChild(root)
                m.activate(anchor: anchor, buildRoot: root)
            },
            { m, _, e in e.removeFromParent(); _ = m.adjustSelectedHeight(.raise) },
            { m, _, _ in _ = m.select(instanceID: UUID()) },
            { m, _, _ in
                if let saved = ScenePersistenceHelper.makeWorld(from: m) { m.loadWorld(saved) }
            }
        ]
        for end in endings {
            let (manager, root) = activeManager()
            let (id, entity) = registeredObject(id: "tree", name: "Tree", in: manager, root: root)
            manager.select(instanceID: id); manager.adjustSelectedHeight(.raise)
            XCTAssertNotNil(manager.heightEditSession)
            end(manager, id, entity)
            XCTAssertNil(manager.heightEditSession)
            XCTAssertFalse(manager.heightAdjustmentState.canUndo)
            XCTAssertFalse(manager.heightAdjustmentState.canReset)
        }
    }

    func testInvalidHeightSessionActionsDoNotChangeTransforms() {
        for invalid: Float in [.nan, .infinity, -.infinity] {
            for action in 0..<3 {
                let (manager, root) = activeManager()
                let (id, entity) = registeredObject(id: "tree", name: "Tree", in: manager, root: root)
                manager.select(instanceID: id); manager.adjustSelectedHeight(.raise)
                entity.position.y = invalid
                let x = entity.position.x; let scale = entity.scale
                switch action {
                case 0: XCTAssertFalse(manager.adjustSelectedHeight(.raise))
                case 1: XCTAssertFalse(manager.undoSelectedHeightAdjustment())
                default: XCTAssertFalse(manager.resetSelectedHeight())
                }
                XCTAssertNil(manager.heightEditSession)
                XCTAssertEqual(entity.position.x, x); XCTAssertEqual(entity.scale, scale)
                if invalid.isNaN { XCTAssertTrue(entity.position.y.isNaN) }
                else { XCTAssertEqual(entity.position.y, invalid) }
            }
        }
        let manager = WorldManager()
        XCTAssertFalse(manager.adjustSelectedHeight(.raise))
        XCTAssertFalse(manager.undoSelectedHeightAdjustment())
        XCTAssertFalse(manager.resetSelectedHeight())
    }

    func testSceneValidationDiscardsHistoryForDisappearedOrInvalidRoots() {
        for detach in [true, false] {
            let (manager, root) = activeManager()
            let (id, entity) = registeredObject(id: "tree", name: "Tree", in: manager, root: root)
            manager.select(instanceID: id); manager.adjustSelectedHeight(.raise)
            if detach { entity.removeFromParent() } else { entity.scale.x = .nan }
            manager.validateHeightEditSession()
            XCTAssertNil(manager.heightEditSession)
            XCTAssertFalse(manager.heightAdjustmentState.canUndo)
            if detach { XCTAssertNil(manager.interactionState.selection) }
        }
    }

    func testDetachedSelectedRootRejectsEveryHeightAction() {
        for action in 0..<3 {
            let (manager, root) = activeManager()
            let (id, entity) = registeredObject(id: "tree", name: "Tree", in: manager, root: root)
            manager.select(instanceID: id); manager.adjustSelectedHeight(.raise)
            entity.removeFromParent(); let before = entity.transform
            switch action {
            case 0: XCTAssertFalse(manager.adjustSelectedHeight(.lower))
            case 1: XCTAssertFalse(manager.undoSelectedHeightAdjustment())
            default: XCTAssertFalse(manager.resetSelectedHeight())
            }
            XCTAssertNil(manager.heightEditSession)
            XCTAssertNil(manager.interactionState.selection)
            XCTAssertEqual(entity.transform.matrix, before.matrix)
        }
    }

    func testHeightSessionIsNotSavedAndRestoredYBecomesNewBaseline() throws {
        let (manager, root) = activeManager()
        let (id, entity) = registeredObject(id: "tree", name: "Tree", in: manager, root: root)
        entity.position.y = 0.137; manager.select(instanceID: id)
        manager.adjustSelectedHeight(.raise); manager.adjustSelectedHeight(.raise)
        let finalY = entity.position.y
        let data = try JSONEncoder().encode(try XCTUnwrap(ScenePersistenceHelper.makeWorld(from: manager)))
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let assets = try XCTUnwrap(json["placedAssets"] as? [[String: Any]])
        for object in [json] + assets {
            for key in ["heightEditSession", "startingLocalY", "undoStack", "interactionState", "selection"] {
                XCTAssertNil(object[key])
            }
        }
        let decoded = try JSONDecoder().decode(SavedWorld.self, from: data)
        XCTAssertEqual(decoded.schemaVersion, 2)
        let saved = try XCTUnwrap(decoded.placedAssets.first)
        XCTAssertEqual(saved.localTransform.position.y, finalY)
        manager.resetActiveWorld(); XCTAssertNil(manager.heightEditSession)
        let (restoredManager, restoredRoot) = activeManager()
        let restored = ModelEntity(); restoredRoot.addChild(restored)
        XCTAssertTrue(SavedPlacedAssetRestorer.apply(saved, to: restored, under: restoredRoot))
        restoredManager.register(restored, model: placementModel(id: "tree"), instanceID: id)
        XCTAssertNil(restoredManager.heightEditSession)
        restoredManager.select(instanceID: id)
        XCTAssertEqual(restoredManager.heightEditSession?.startingLocalY, finalY)
        XCTAssertFalse(restoredManager.heightAdjustmentState.canUndo)
        restoredManager.adjustSelectedHeight(.lower); restoredManager.resetSelectedHeight()
        XCTAssertEqual(restored.position.y, finalY)
    }
}

extension Little_World_BuilderTests {
    @MainActor
    func testSaveConfirmationOnlySucceedsAfterCompletedAtomicWrite() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = SavedWorldStore(directory: directory)
        let (manager, root) = activeManager()
        let (_, entity) = registeredObject(id: "tree", name: "Tree", in: manager, root: root)
        entity.position = [0.231, 0.137, -0.347]
        let before = entity.transform
        var announcements: [String] = []
        let confirmation = WorldSaveConfirmation { announcements.append($0) }
        var saved: SavedWorld?
        confirmation.save(using: manager) { world in
            XCTAssertTrue(confirmation.isSaving)
            XCTAssertNil(confirmation.feedback)
            XCTAssertTrue(announcements.isEmpty)
            // Even a reentrant tap cannot start another write while the first is in progress.
            confirmation.save(using: manager) { _ in
                XCTFail("Duplicate save started")
                return .success(())
            }
            let result = store.save(world)
            XCTAssertTrue(FileManager.default.fileExists(atPath: store.url(for: world).path))
            XCTAssertNil(confirmation.feedback)
            saved = world
            return result
        }
        guard case .success(let attemptID) = confirmation.feedback else { return XCTFail("Expected completed success") }
        XCTAssertFalse(confirmation.isSaving)
        XCTAssertEqual(announcements, ["World saved! Your little world is ready to explore again."])
        let decoded = try JSONDecoder().decode(SavedWorld.self, from: Data(contentsOf: store.url(for: XCTUnwrap(saved))))
        XCTAssertEqual(decoded.schemaVersion, 2)
        XCTAssertEqual(decoded.placedAssets.first?.localTransform.position.y, 0.137)
        XCTAssertEqual(entity.transform.matrix, before.matrix)
        confirmation.dismissSuccess(attemptID: attemptID)
        XCTAssertNil(confirmation.feedback)
    }

    @MainActor
    func testSaveWriteFailureNeverPresentsSuccessAndRetryReplacesError() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let blocker = directory.appendingPathComponent("not-a-directory")
        try Data("fixture".utf8).write(to: blocker)
        let failingStore = SavedWorldStore(directory: blocker)
        let workingStore = SavedWorldStore(directory: directory.appendingPathComponent("worlds"))
        let (manager, root) = activeManager()
        let (id, entity) = registeredObject(id: "fish", name: "Fish", in: manager, root: root)
        entity.position.y = -0.083; manager.select(instanceID: id)
        let before = entity.transform
        var announcements: [String] = []
        let confirmation = WorldSaveConfirmation { announcements.append($0) }
        var failedWorld: SavedWorld?
        confirmation.save(using: manager) { world in
            failedWorld = world
            return failingStore.save(world)
        }
        guard case .failure = confirmation.feedback else { return XCTFail("Expected write failure") }
        XCTAssertEqual(confirmation.feedback?.title, "Couldn’t save your world.")
        XCTAssertEqual(confirmation.feedback?.message, "Nothing in the scene was changed. Please try saving again.")
        XCTAssertFalse(FileManager.default.fileExists(atPath: failingStore.url(for: try XCTUnwrap(failedWorld)).path))
        XCTAssertEqual(announcements.count, 1)
        XCTAssertFalse(announcements[0].contains("World saved!"))
        XCTAssertFalse(confirmation.isSaving)
        XCTAssertEqual(entity.transform.matrix, before.matrix)
        XCTAssertEqual(manager.interactionState.selection?.instanceID, id)
        confirmation.save(using: manager) { world in
            XCTAssertNil(confirmation.feedback, "Retry must clear the stale error before writing")
            return workingStore.save(world)
        }
        guard case .success = confirmation.feedback else { return XCTFail("Retry should succeed") }
        XCTAssertEqual(announcements.count, 2)
        XCTAssertEqual(workingStore.loadAll().count, 1)
        XCTAssertEqual(entity.transform.matrix, before.matrix)
    }

    @MainActor
    func testOldSaveDismissalCannotHideANewerSuccessOrFailure() {
        enum WriteError: Error { case simulated }
        let (manager, _) = activeManager()
        let confirmation = WorldSaveConfirmation(announce: { _ in })
        confirmation.save(using: manager, write: { _ in .success(()) })
        guard case .success(let firstID) = confirmation.feedback else { return XCTFail("Expected first success") }
        confirmation.save(using: manager) { _ in
            XCTAssertNil(confirmation.feedback)
            return .success(())
        }
        guard case .success(let secondID) = confirmation.feedback else { return XCTFail("Expected fresh success") }
        XCTAssertNotEqual(firstID, secondID)
        confirmation.dismissSuccess(attemptID: firstID)
        XCTAssertEqual(confirmation.feedback, .success(secondID))
        confirmation.save(using: manager, write: { _ in .failure(WriteError.simulated) })
        let failure = confirmation.feedback
        guard case .failure = failure else { return XCTFail("Expected failure") }
        confirmation.dismissSuccess(attemptID: firstID)
        confirmation.dismissSuccess(attemptID: secondID)
        XCTAssertEqual(confirmation.feedback, failure)
    }

    @MainActor
    func testSaveWithoutActiveWorldReportsFailureWithoutCallingWriter() {
        let confirmation = WorldSaveConfirmation(announce: { _ in })
        confirmation.save(using: WorldManager()) { _ in
            XCTFail("No world to write")
            return .success(())
        }
        guard case .nothingToSave(let attemptID) = confirmation.feedback else { return XCTFail("Missing world must report nothing to save") }
        XCTAssertEqual(confirmation.feedback?.title, "Nothing to save yet.")
        XCTAssertEqual(confirmation.feedback?.message, "Place something on your island before saving.")
        XCTAssertFalse(confirmation.isSaving)
        confirmation.dismiss(attemptID: UUID())
        XCTAssertNotNil(confirmation.feedback, "A stale attempt must not clear the current error")
        confirmation.dismiss(attemptID: attemptID)
        XCTAssertNil(confirmation.feedback, "The error banner must be dismissable")
    }
    private func waterRectangle(y: Float, x: ClosedRange<Float>, z: ClosedRange<Float>) -> [WaterSurfaceGeometry.Triangle] {
        let a = SIMD3<Float>(x.lowerBound, y, z.lowerBound), b = SIMD3<Float>(x.lowerBound, y, z.upperBound)
        let c = SIMD3<Float>(x.upperBound, y, z.lowerBound), d = SIMD3<Float>(x.upperBound, y, z.upperBound)
        return [.init(a: a, b: b, c: c), .init(a: c, b: b, c: d)]
    }

    private func waterTestGeometry(halfExtent: Float = 1, raisedPool: Bool = false) throws -> WaterSurfaceGeometry {
        var triangles = waterRectangle(y: 0, x: -halfExtent...halfExtent, z: -halfExtent...halfExtent)
            + waterRectangle(y: 0.2, x: -halfExtent...halfExtent, z: -halfExtent...halfExtent)
        if raisedPool { triangles += waterRectangle(y: 0.5, x: -0.62...0.62, z: -0.62...0.62) }
        // Broad waterline must beat a much higher but tiny decorative crest/foam/bubble facet.
        triangles += waterRectangle(y: 0.9, x: -0.05...0.05, z: -0.05...0.05)
        return try XCTUnwrap(WaterSurfaceGeometry.select(from: triangles))
    }

    func testWaterEligibilityUsesSupportAndPendingManifestMetadata() throws {
        let entries = try manifest()
        let waters = entries.filter { $0.category == .water && $0.placementRole == .water }
        let boats = entries.filter { $0.placementRole == .vehicle && $0.snapBehavior == .water }
        XCTAssertEqual(waters.count, 7)
        XCTAssertEqual(Set(boats.map(\.id)), Set(["fishing_boat", "pirate_ship", "raft", "rowboat", "sailboat"]))
        for water in waters {
            for pending in entries {
                XCTAssertEqual(PlacementTargetPolicy.isSupportCapable(category: water.category, placementRole: water.placementRole,
                                                                       pendingRole: pending.placementRole, pendingSnap: pending.snapBehavior),
                               pending.placementRole == .vehicle && pending.snapBehavior == .water, pending.id)
            }
        }
        for category in ModelCategory.allCases {
            for role in PlacementRole.allCases {
                let expected = (category == .land && role == .base) || (category == .water && role == .water)
                XCTAssertEqual(PlacementTargetPolicy.isSupportCapable(category: category, placementRole: role,
                                                                       pendingRole: .vehicle, pendingSnap: .water), expected)
            }
        }
        for snap in SnapBehavior.allCases {
            XCTAssertEqual(PlacementTargetPolicy.targetsWater(role: .vehicle, snap: snap), snap == .water)
        }
        XCTAssertFalse(PlacementTargetPolicy.targetsWater(role: .plant, snap: .water)) // Coral.
        XCTAssertFalse(PlacementTargetPolicy.isWaterSupport(category: .vehicles, placementRole: .vehicle))
        XCTAssertFalse(PlacementTargetPolicy.isWaterSupport(category: .water, placementRole: .decor))
    }

    func testWaterPolicyKeepsLandPlaneFallbackAndSavedWorldRootBehavior() throws {
        var water = objectCandidate(category: .water, role: .water, position: [0, 0.4, 0])
        water.isWaterSurface = true
        let boat = try XCTUnwrap(PlacementTargetPolicy.select(objectCandidate: water, planeTarget: planeTarget(),
                                                             pendingRole: .vehicle, pendingSnap: .water))
        XCTAssertTrue(boat.isWaterSurface)
        XCTAssertEqual(boat.worldPosition.y, 0.4)
        var decoration = water; decoration.isWaterSurface = false
        XCTAssertEqual(PlacementTargetPolicy.select(objectCandidate: decoration, planeTarget: planeTarget(), pendingRole: .vehicle, pendingSnap: .water)?.source, .arPlane)
        XCTAssertEqual(PlacementTargetPolicy.select(objectCandidate: water, planeTarget: planeTarget(), pendingRole: .plant, pendingSnap: .water)?.source, .arPlane)
        XCTAssertEqual(PlacementTargetPolicy.select(objectCandidate: nil, planeTarget: planeTarget(), pendingRole: .vehicle, pendingSnap: .water)?.source, .arPlane)
        XCTAssertEqual(PlacementTargetPolicy.select(objectCandidate: objectCandidate(), planeTarget: planeTarget(), pendingRole: .vehicle, pendingSnap: .water)?.source, .placedObject)
        XCTAssertEqual(PlacementTargetPolicy.select(purpose: .savedWorldRoot, objectCandidate: water, planeTarget: planeTarget(), pendingRole: .vehicle, pendingSnap: .water)?.source, .arPlane)
        XCTAssertNil(PlacementTargetPolicy.select(purpose: .savedWorldRoot, objectCandidate: water, planeTarget: nil, pendingRole: .vehicle, pendingSnap: .water))
    }

    func testWaterlineUsesCoveredSheetsNotCrestsUndersideOrBoundsMaximum() throws {
        let geometry = try waterTestGeometry(raisedPool: true)
        XCTAssertEqual(try XCTUnwrap(geometry.height(at: [0, 0], supportToBuildRoot: matrix_identity_float4x4)), 0.5, accuracy: 0.00001)
        XCTAssertEqual(try XCTUnwrap(geometry.height(at: [0.8, 0], supportToBuildRoot: matrix_identity_float4x4)), 0.2, accuracy: 0.00001)
        XCTAssertNil(geometry.height(at: [1.01, 0], supportToBuildRoot: matrix_identity_float4x4))
        XCTAssertNil(geometry.height(at: [.nan, 0], supportToBuildRoot: matrix_identity_float4x4))
        XCTAssertNil(WaterSurfaceGeometry.select(from: waterRectangle(y: 0, x: -1...1, z: -1...1)))
        XCTAssertNil(WaterSurfaceGeometry.select(from: [.init(a: [.nan, 0, 0], b: [1, 0, 0], c: [0, 0, 1])]))
        let edited = Transform(scale: [0.5, 2, 0.8], rotation: simd_quatf(angle: 0.7, axis: [0, 1, 0]), translation: [0.3, 0.6, -0.2])
        XCTAssertEqual(try XCTUnwrap(geometry.height(at: [0.3, -0.2], supportToBuildRoot: edited.matrix)), 1.6, accuracy: 0.00001)
    }

    func testDecorativeCutoutsFillOnlyInsideMatchingOuterOutline() throws {
        let rectangles: [(ClosedRange<Float>, ClosedRange<Float>)] = [(-1 ... -0.2, -1...1), (0.2...1, -1...1), (-0.2...0.2, -1 ... -0.2), (-0.2...0.2, 0.2...1)]
        let top = rectangles.flatMap { waterRectangle(y: 0.2, x: $0.0, z: $0.1) }
        let bottom = rectangles.flatMap { waterRectangle(y: 0, x: $0.0, z: $0.1) }
            + waterRectangle(y: 0, x: -0.2...0.2, z: -0.2...0.2)
        let geometry = try XCTUnwrap(WaterSurfaceGeometry.select(from: bottom + top))
        XCTAssertEqual(try XCTUnwrap(geometry.height(at: [0, 0], supportToBuildRoot: matrix_identity_float4x4)), 0.2, accuracy: 0.00001)
        XCTAssertNil(geometry.height(at: [1.1, 0], supportToBuildRoot: matrix_identity_float4x4))
        // A concave footprint stays concave; neither its bounding box nor a smaller raised pool expands it.
        let lShape = waterRectangle(y: 0, x: -1...0, z: -1...1) + waterRectangle(y: 0, x: 0...1, z: -1...0)
        let lTop = lShape.map { WaterSurfaceGeometry.Triangle(a: $0.a + [0, 0.2, 0], b: $0.b + [0, 0.2, 0], c: $0.c + [0, 0.2, 0]) }
        let concave = try XCTUnwrap(WaterSurfaceGeometry.select(from: lShape + lTop))
        XCTAssertNil(concave.height(at: [0.5, 0.5], supportToBuildRoot: matrix_identity_float4x4))
        XCTAssertNotNil(concave.height(at: [-0.5, 0.5], supportToBuildRoot: matrix_identity_float4x4))
    }

    func testGridWaterlineIsResolvedAtSnappedPointAndOutsidePointIsInvalid() throws {
        let geometry = try waterTestGeometry(raisedPool: true)
        let raw = Transform(translation: [0.64, 0.2, 0])
        let free = try XCTUnwrap(geometry.resolving(raw, supportToBuildRoot: matrix_identity_float4x4))
        XCTAssertEqual(free.translation, raw.translation)
        let grid = try XCTUnwrap(GridSnapResolver.resolve(rawLocalTransform: raw, footprint: .init(width: 3, depth: 1), snapBehavior: .water, settings: .default, requestedQuarterTurns: 1))
        let contact = try XCTUnwrap(geometry.resolving(grid.transform, supportToBuildRoot: matrix_identity_float4x4))
        XCTAssertEqual(contact.translation.x, grid.transform.translation.x)
        XCTAssertEqual(contact.translation.z, grid.transform.translation.z)
        XCTAssertEqual(contact.rotation.vector, grid.transform.rotation.vector)
        // Quarter turns change even-footprint phase only; this odd footprint snaps 0.64 to 0.6.
        XCTAssertEqual(contact.translation.y, 0.5, accuracy: 0.00001)
        let narrow = try waterTestGeometry(halfExtent: 0.28)
        let edge = Transform(translation: [0.26, 0.2, 0])
        XCTAssertNotNil(narrow.resolving(edge, supportToBuildRoot: matrix_identity_float4x4))
        let outside = try XCTUnwrap(GridSnapResolver.resolve(rawLocalTransform: edge, footprint: .init(width: 3, depth: 1), snapBehavior: .water, settings: .default, requestedQuarterTurns: 0))
        XCTAssertEqual(outside.transform.translation.x, 0.3, accuracy: 0.00001)
        XCTAssertNil(narrow.resolving(outside.transform, supportToBuildRoot: matrix_identity_float4x4))
    }

    private func registeredWater(in manager: WorldManager, root: Entity) throws -> (Model, ModelEntity, Entity, UUID) {
        let entry = try XCTUnwrap(try manifest().first { $0.id == "calm_low_level_water" })
        let model = Model(entry: entry, assetURL: rootURL(for: entry))
        let entity = ModelEntity(mesh: .generateBox(size: [2, 0.2, 2])); root.addChild(entity)
        let id = UUID(), preparation = UUID()
        manager.register(entity, model: model, instanceID: id)
        entity.components.set(PlacementSupportCollision(preparationID: preparation, isReady: true))
        entity.components.set(WaterPlacementSurface(preparationID: preparation, geometry: try waterTestGeometry()))
        let helper = Entity(); helper.components.set(WaterSurfaceHitComponent(preparationID: preparation)); entity.addChild(helper)
        return (model, entity, helper, id)
    }

    private func rootURL(for entry: AssetManifestEntry) -> URL { root.appendingPathComponent("App Ready USDZ/\(entry.fileName)") }

    func testOrderedHitsSkipSameTileDecorationButNeverForegroundLand() throws {
        let (manager, buildRoot) = activeManager()
        let (waterModel, tile, helper, waterID) = try registeredWater(in: manager, root: buildRoot)
        let boat = Model(entry: try XCTUnwrap(try manifest().first { $0.id == "fishing_boat" }), assetURL: URL(fileURLWithPath: "unused"))
        let decoration = ModelEntity(mesh: .generateSphere(radius: 0.1)); tile.addChild(decoration)
        let surface = PlacementSurfaceHit(entity: helper, position: [0, 0.2, 0], normal: [0, 1, 0], distance: 3)
        let foam = PlacementSurfaceHit(entity: decoration, position: [0, 0.8, 0], normal: [0, 1, 0], distance: 1)
        func candidate(_ hits: [PlacementSurfaceHit], models: [Model] = []) -> PlacementTargetPolicy.ObjectCandidate? {
            NativePlacementManager.objectCandidate(from: hits, models: [waterModel] + models, pendingModel: boat, worldManager: manager, cameraPosition: [0, 2, 0])
        }
        XCTAssertEqual(candidate([surface, foam])?.instanceID, waterID)
        XCTAssertEqual(candidate([foam, surface])?.position.y, 0.2)
        XCTAssertNil(candidate([foam])) // No exact surface hit; do not fall through its convex outline.
        XCTAssertNil(NativePlacementManager.objectCandidate(from: [surface], models: [waterModel], pendingModel: boat, worldManager: manager, cameraPosition: [0, -1, 0]))
        let landModel = Model(entry: try XCTUnwrap(try manifest().first { $0.id == "forest_island" }), assetURL: URL(fileURLWithPath: "unused"))
        let land = ModelEntity(mesh: .generateBox(size: 1)); buildRoot.addChild(land); manager.register(land, model: landModel)
        land.components.set(PlacementSupportCollision(preparationID: UUID(), isReady: true))
        let landHit = PlacementSurfaceHit(entity: land, position: [0, 0.4, 0], normal: [0, 1, 0], distance: 2)
        XCTAssertEqual(candidate([surface, landHit, foam], models: [landModel])?.category, .land)
        let cliff = PlacementSurfaceHit(entity: land, position: [0, 0.4, 0], normal: [1, 0, 0], distance: 2)
        XCTAssertNil(candidate([surface, foam, cliff], models: [landModel]))
        land.components.remove(PlacementSupportCollision.self)
        XCTAssertNil(candidate([surface, foam, landHit], models: [landModel]))
        let transient = Entity(); transient.components.set(NonSelectableComponent()); tile.addChild(transient)
        XCTAssertNil(candidate([.init(entity: transient, position: .zero, normal: [0, 1, 0], distance: 0)]))
        tile.isEnabled = false
        XCTAssertNil(candidate([surface]))
        tile.isEnabled = true
        // A helper from an older preparation cannot revive targeting.
        tile.components.set(PlacementSupportCollision(preparationID: UUID(), isReady: true))
        XCTAssertNil(candidate([surface]))
        tile.components.set(PlacementSupportCollision(preparationID: UUID(), isReady: false))
        XCTAssertNil(candidate([surface]))
        tile.removeFromParent()
        XCTAssertNil(candidate([surface]))
    }

    func testWaterCaptureParityOffsetsStalenessAndIndependentRestoredBoats() throws {
        let (manager, buildRoot) = activeManager()
        let (_, tile, _, waterID) = try registeredWater(in: manager, root: buildRoot)
        let surface = try XCTUnwrap(tile.components[WaterPlacementSurface.self] as? WaterPlacementSurface)
        let boats = try manifest().filter { $0.placementRole == .vehicle && $0.snapBehavior == .water }
        XCTAssertEqual(boats.count, 5)
        for entry in boats {
            let model = Model(entry: entry, assetURL: rootURL(for: entry))
            model.modelEntity = ModelEntity(mesh: .generateBox(size: [0.8, 0.4, 0.3]))
            let geometry = try XCTUnwrap(model.preparedPlacementGeometry())
            for mode in [PlacementMode.free, .grid] {
                for offset in [-1, 0, 2] {
                    let settings = PlacementSettings(); settings.selectedModel = model; settings.setPlacementMode(mode)
                    for _ in 0..<abs(offset) { settings.adjustPendingHeight(offset < 0 ? .lower : .raise) }
                    let raw = Transform(translation: [0.13, 0.8, -0.17])
                    let grid = mode == .grid
                        ? try XCTUnwrap(GridSnapResolver.resolve(rawLocalTransform: raw, footprint: entry.gridFootprint, snapBehavior: entry.snapBehavior, settings: .default, requestedQuarterTurns: 1)).transform
                        : raw
                    let contact = try XCTUnwrap(surface.geometry.resolving(grid, supportToBuildRoot: tile.transform.matrix))
                    let guide = try XCTUnwrap(settings.transformByApplyingPendingHeight(to: contact))
                    let aligned = try XCTUnwrap(geometry.rootTransform(for: contact))
                    let registered = try XCTUnwrap(settings.transformByApplyingPendingHeight(to: aligned))
                    var solution = PendingPlacementSolution(id: UUID(), selectedAssetID: entry.id, rawWorldTransform: matrix_identity_float4x4,
                                                            rootLocalTransform: guide, targetSource: .placedObject, supportingObjectID: waterID,
                                                            capturedSurfaceHeight: contact.translation.y, gridCoordinateX: nil, gridCoordinateZ: nil,
                                                            isValid: true, capturedAt: Date())
                    solution.preparedModelID = geometry.id; solution.preparedRootTransform = registered
                    solution.waterSupportSnapshot = .init(instanceID: waterID, preparationID: surface.preparationID, supportTransform: tile.transform.matrix)
                    settings.publish(solution)
                    let captured = try XCTUnwrap(settings.capturePlacement(for: model)).solution
                    XCTAssertTrue(manager.isPlacementSupportValid(source: captured.targetSource, instanceID: waterID, waterSnapshot: captured.waterSupportSnapshot))
                    let placed = try XCTUnwrap(model.makePlacementEntity(resolvedTransform: try XCTUnwrap(captured.preparedRootTransform), preparationID: try XCTUnwrap(captured.preparedModelID)))
                    buildRoot.addChild(placed); manager.register(placed, model: model)
                    XCTAssertEqual(placed.visualBounds(relativeTo: buildRoot).min.y, guide.translation.y, accuracy: 0.00001)
                    XCTAssertEqual(guide.translation.y, 0.2 + Float(offset) * VerticalAdjustmentConfiguration.stepMeters, accuracy: 0.00001)
                    let world = try XCTUnwrap(ScenePersistenceHelper.makeWorld(from: manager))
                    let encoded = try JSONEncoder().encode(world)
                    XCTAssertFalse(String(decoding: encoded, as: UTF8.self).contains("supportingObjectID"))
                    XCTAssertFalse(String(decoding: encoded, as: UTF8.self).contains("preparationID"))
                    let decoded = try JSONDecoder().decode(SavedWorld.self, from: encoded)
                    XCTAssertEqual(decoded.schemaVersion, 2)
                    let saved = try XCTUnwrap(decoded.placedAssets.first { $0.catalogAssetID == entry.id })
                    let restoredRoot = Entity(); restoredRoot.position = [5, 1, -3]
                    let restored = try XCTUnwrap(model.modelEntity?.clone(recursive: true)); restoredRoot.addChild(restored)
                    XCTAssertTrue(SavedPlacedAssetRestorer.apply(saved, to: restored, under: restoredRoot))
                    XCTAssertEqual(restored.transform.matrix.columns.3, placed.transform.matrix.columns.3)
                    XCTAssertEqual(restored.scale, placed.scale)
                    XCTAssertEqual(restored.orientation.vector, placed.orientation.vector)
                    let boatTransform = placed.transform
                    tile.position.y += 0.1
                    XCTAssertFalse(manager.isPlacementSupportValid(source: captured.targetSource, instanceID: waterID, waterSnapshot: captured.waterSupportSnapshot))
                    XCTAssertEqual(placed.transform.matrix.columns.3, boatTransform.matrix.columns.3)
                    tile.position.y -= 0.1
                    manager.remove(entity: placed)
                }
            }
        }
        let survivor = ModelEntity(mesh: .generateBox(size: 0.1)); buildRoot.addChild(survivor)
        manager.register(survivor, model: Model(entry: boats[0], assetURL: rootURL(for: boats[0])))
        manager.remove(entity: tile)
        XCTAssertTrue(survivor.parent === buildRoot)
        XCTAssertNotNil(manager.placedAssets.values.first { $0.entity === survivor })
    }

    @MainActor
    func testSevenBundledWaterSurfacesPrepareAndRemainTargetableAfterRestore() async throws {
        let entries = try manifest().filter { $0.category == .water && $0.placementRole == .water }
        let expectedWaterline: [String: Float] = ["calm_low_level_water": 1, "shallow_lagoon_ripples": 0.5,
                                                "high_tide_ocean_swell": 3, "choppy_storm_seas": 3.5,
                                                "boiling_magical_springs": 3.5, "swampy_green_bubbling_water": 1.5,
                                                "turquoise_river": 2]
        XCTAssertEqual(entries.count, 7)
        let boat = Model(entry: try XCTUnwrap(try manifest().first { $0.id == "fishing_boat" }), assetURL: URL(fileURLWithPath: "unused"))
        for entry in entries {
            let model = Model(entry: entry, assetURL: rootURL(for: entry))
            let loaded = expectation(description: "Native water import \(entry.id)")
            model.asyncLoadModelEntity { success, error in XCTAssertTrue(success, String(describing: error)); loaded.fulfill() }
            await fulfillment(of: [loaded], timeout: 30)
            let tile = try XCTUnwrap(model.makePlacementEntity(using: Transform(translation: [0, 0.4, 0])))
            let view = ARView(frame: .zero, cameraMode: .nonAR, automaticallyConfigureSession: false)
            let anchor = AnchorEntity(world: SIMD3<Float>.zero); view.scene.addAnchor(anchor)
            let buildRoot = Entity(); anchor.addChild(buildRoot); buildRoot.addChild(tile)
            let manager = WorldManager(); manager.activate(anchor: anchor, buildRoot: buildRoot); manager.register(tile, model: model)
            let tileReady = await PlacementCollisionGeometry.prepareSupport(tile, water: true)
            XCTAssertTrue(tileReady)
            let surface = try XCTUnwrap(tile.components[WaterPlacementSurface.self] as? WaterPlacementSurface)
            let expected = tile.convert(position: [0, try XCTUnwrap(expectedWaterline[entry.id]), 0], to: buildRoot).y
            XCTAssertEqual(try XCTUnwrap(surface.geometry.height(at: [tile.position.x, tile.position.z], supportToBuildRoot: tile.transform.matrix)), expected, accuracy: 0.0001, entry.id)
            if entry.id == "boiling_magical_springs" {
                let outer = tile.convert(position: [14, 2.5, 0], to: buildRoot)
                XCTAssertEqual(try XCTUnwrap(surface.geometry.height(at: [outer.x, outer.z], supportToBuildRoot: tile.transform.matrix)), outer.y, accuracy: 0.0001)
            }
            let saved = SavedPlacedAsset(id: UUID(), catalogAssetID: entry.id, assetFileName: entry.fileName, displayName: entry.displayName,
                                         category: entry.category, localTransform: CodableTransform(tile.transform))
            tile.removeFromParent()
            let restored = try XCTUnwrap(model.modelEntity?.clone(recursive: true)); buildRoot.addChild(restored)
            XCTAssertTrue(SavedPlacedAssetRestorer.apply(saved, to: restored, under: buildRoot))
            manager.register(restored, model: model, instanceID: saved.id)
            let restoredReady = await PlacementCollisionGeometry.prepareSupport(restored, water: true)
            XCTAssertTrue(restoredReady)
            let origin = SIMD3<Float>(restored.position.x, expected + 2, restored.position.z)
            let hits = view.scene.raycast(origin: origin, direction: [0, -1, 0], length: 10, query: .all).map {
                PlacementSurfaceHit(entity: $0.entity, position: $0.position, normal: $0.normal, distance: $0.distance)
            }
            let candidate = try XCTUnwrap(NativePlacementManager.objectCandidate(from: hits, models: [model], pendingModel: boat, worldManager: manager, cameraPosition: origin), entry.id)
            XCTAssertEqual(candidate.instanceID, saved.id)
            XCTAssertTrue(candidate.isWaterSurface)
            XCTAssertEqual(candidate.position.y, expected, accuracy: 0.0001, entry.id)
            let surfaceHit = try XCTUnwrap(hits.first { $0.entity.components[WaterSurfaceHitComponent.self] != nil })
            XCTAssertNotNil(PlacedObjectResolver.registeredRoot(from: surfaceHit.entity, buildRoot: buildRoot))
        }
    }


    @MainActor
    func testMetadataPreparationEntryPointRunsForNewAndRestoredWaterOnly() async throws {
        let entry = try XCTUnwrap(try manifest().first { $0.id == "calm_low_level_water" })
        let model = Model(entry: entry, assetURL: rootURL(for: entry))
        let root = Entity()
        for restored in [false, true] {
            let tile = ModelEntity(mesh: .generateBox(size: [2, 0.2, 2])); root.addChild(tile)
            if restored {
                let saved = SavedPlacedAsset(id: UUID(), catalogAssetID: entry.id, assetFileName: entry.fileName,
                                             displayName: entry.displayName, category: entry.category,
                                             localTransform: CodableTransform(Transform(scale: [0.7, 1.2, 0.7], rotation: simd_quatf(angle: 0, axis: [0, 1, 0]), translation: [0.1, 0.4, -0.2])))
                XCTAssertTrue(SavedPlacedAssetRestorer.apply(saved, to: tile, under: root))
            }
            let before = tile.transform.matrix
            PlacementCollisionGeometry.prepare(tile, category: model.category, role: model.placementRole)
            for _ in 0..<1000 {
                if (tile.components[PlacementSupportCollision.self] as? PlacementSupportCollision)?.isReady == true { break }
                try await Task.sleep(nanoseconds: 10_000_000)
            }
            XCTAssertTrue((tile.components[PlacementSupportCollision.self] as? PlacementSupportCollision)?.isReady == true)
            XCTAssertNotNil(tile.components[WaterPlacementSurface.self])
            XCTAssertEqual(tile.transform.matrix.columns.3, before.columns.3)
            XCTAssertEqual(tile.transform.matrix.columns.0, before.columns.0)
            tile.removeFromParent()
        }
        let coral = ModelEntity(mesh: .generateBox(size: 1)); root.addChild(coral)
        PlacementCollisionGeometry.prepare(coral, category: .plants, role: .plant)
        XCTAssertNil(coral.components[PlacementSupportCollision.self])
        XCTAssertNil(coral.components[WaterPlacementSurface.self])
    }

    // MARK: - Dock deck support

    private func deckRectangle(y: Float, x: ClosedRange<Float>, z: ClosedRange<Float>, downward: Bool = false) -> [DeckSurfaceGeometry.Triangle] {
        let upward = waterRectangle(y: y, x: x, z: z)
        guard downward else { return upward }
        return upward.map { DeckSurfaceGeometry.Triangle(a: $0.a, b: $0.c, c: $0.b) }
    }

    /// A small synthetic dock: planks with 2 cm gaps at y 0.5, a downward underside, a narrower
    /// frame sheet, a railing top and post caps above the deck. Railing/posts set the bounds' top.
    private func deckFixtureTriangles() -> [DeckSurfaceGeometry.Triangle] {
        var triangles: [DeckSurfaceGeometry.Triangle] = []
        var x: Float = 0
        while x < 2.99 {
            triangles += deckRectangle(y: 0.5, x: x...(x + 0.28), z: -0.5...0.5)
            triangles += deckRectangle(y: 0.46, x: x...(x + 0.28), z: -0.5...0.5, downward: true)
            x += 0.3
        }
        triangles += deckRectangle(y: 0.3, x: 0.2...2.8, z: -0.2...0.2) // Frame below the deck.
        triangles += deckRectangle(y: 0.9, x: 0...3, z: 0.42...0.46)     // Railing top over the deck edge.
        triangles += deckRectangle(y: 1.0, x: 0...0.06, z: 0.4...0.48)   // Post caps.
        triangles += deckRectangle(y: 1.0, x: 2.92...2.98, z: 0.4...0.48)
        return triangles
    }

    private func deckFixtureGeometry() throws -> DeckSurfaceGeometry {
        try XCTUnwrap(DeckSurfaceGeometry.select(from: deckFixtureTriangles()))
    }

    func testOnlyDockOptsIntoDeckSupportAndKeepsGroundSnap() throws {
        let entries = try manifest()
        XCTAssertEqual(entries.filter { $0.supportsPlacedAssets == true }.map(\.id), ["dock"])
        let dock = try XCTUnwrap(entries.first { $0.id == "dock" })
        XCTAssertEqual(dock.snapBehavior, .ground)
        XCTAssertEqual(dock.placementRole, .structure)
        XCTAssertTrue(Model(entry: dock, assetURL: rootURL(for: dock)).supportsPlacedAssets)
        for entry in entries where entry.id != "dock" {
            XCTAssertNil(entry.supportsPlacedAssets, entry.id) // Absent keys default to off.
            XCTAssertFalse(Model(entry: entry, assetURL: rootURL(for: entry)).supportsPlacedAssets, entry.id)
        }
        let chest = try XCTUnwrap(entries.first { $0.id == "chest" }), rock = try XCTUnwrap(entries.first { $0.id == "rock" })
        for pending in entries {
            let eligible = PlacementTargetPolicy.isSupportCapable(category: dock.category, placementRole: dock.placementRole,
                                                                   pendingRole: pending.placementRole, pendingSnap: pending.snapBehavior,
                                                                   supportsPlacedAssets: true)
            XCTAssertEqual(eligible, PlacementTargetPolicy.targetsStructureDeck(role: pending.placementRole, snap: pending.snapBehavior), pending.id)
            if pending.placementRole == .structure || pending.placementRole == .base || pending.snapBehavior != .ground {
                XCTAssertFalse(eligible, pending.id) // No general stacking, islands or boats on the deck.
            }
            // Every other structure, and the Dock without the flag, stays disabled.
            for structure in entries where structure.placementRole == .structure && structure.id != "dock" {
                XCTAssertFalse(PlacementTargetPolicy.isSupportCapable(category: structure.category, placementRole: structure.placementRole,
                                                                       pendingRole: pending.placementRole, pendingSnap: pending.snapBehavior,
                                                                       supportsPlacedAssets: structure.supportsPlacedAssets ?? false), structure.id)
            }
            XCTAssertFalse(PlacementTargetPolicy.isSupportCapable(category: dock.category, placementRole: dock.placementRole,
                                                                   pendingRole: pending.placementRole, pendingSnap: pending.snapBehavior))
        }
        XCTAssertTrue(PlacementTargetPolicy.targetsStructureDeck(role: chest.placementRole, snap: chest.snapBehavior))
        XCTAssertTrue(PlacementTargetPolicy.targetsStructureDeck(role: rock.placementRole, snap: rock.snapBehavior))
        XCTAssertFalse(PlacementTargetPolicy.isStructureSupport(placementRole: .decor, supportsPlacedAssets: true))
        let misuse = AssetManifestEntry(id: "x", fileName: "x.usdz", displayName: "X", category: .decor, thumbnailFileName: "x.png",
                                        defaultScale: 1, rotationXDegrees: 0, placementRole: .decor, gridFootprint: .init(width: 1, depth: 1),
                                        snapBehavior: .ground, supportsPlacedAssets: true)
        XCTAssertFalse(misuse.validationErrors.isEmpty)
    }

    func testDeckGeometryUsesPlankTopsNotRailingsUndersideGapsOrBounds() throws {
        let deck = try deckFixtureGeometry()
        let identity = matrix_identity_float4x4
        XCTAssertEqual(deck.deckHeight, 0.5, accuracy: 0.00001)
        XCTAssertEqual(try XCTUnwrap(deck.height(at: [1.5, 0], supportToBuildRoot: identity)), 0.5, accuracy: 0.00001)
        XCTAssertEqual(try XCTUnwrap(deck.height(at: [0.29, 0], supportToBuildRoot: identity)), 0.5, accuracy: 0.00001) // Plank gap.
        XCTAssertEqual(try XCTUnwrap(deck.height(at: [0.03, 0.44], supportToBuildRoot: identity)), 0.5, accuracy: 0.00001) // Under post/railing.
        for outside: SIMD2<Float> in [[-0.1, 0], [3.1, 0], [1.5, 0.6], [1.5, -0.6]] {
            XCTAssertNil(deck.height(at: outside, supportToBuildRoot: identity), "\(outside)")
        }
        XCTAssertNil(deck.height(at: [.nan, 0], supportToBuildRoot: identity))
        // A Dock that has been moved and turned resolves in build-root space.
        let edited = Transform(scale: [0.5, 0.5, 0.5], rotation: simd_quatf(angle: .pi / 2, axis: [0, 1, 0]), translation: [1, 0.2, -1])
        let local = edited.matrix * SIMD4<Float>(1.5, 0.5, 0, 1)
        XCTAssertEqual(try XCTUnwrap(deck.height(at: [local.x, local.z], supportToBuildRoot: edited.matrix)), 0.45, accuracy: 0.00001)
        // Fail closed when no single sheet clearly dominates, or there is only an underside.
        XCTAssertNil(DeckSurfaceGeometry.select(from: deckRectangle(y: 0.5, x: 0...1, z: 0...1) + deckRectangle(y: 0.8, x: 2...3, z: 0...1)))
        XCTAssertNil(DeckSurfaceGeometry.select(from: deckRectangle(y: 0.5, x: 0...3, z: 0...1, downward: true)))
        XCTAssertNil(DeckSurfaceGeometry.select(from: [.init(a: [.nan, 0, 0], b: [1, 0, 0], c: [0, 0, 1])]))
        // A hole wider than a plank gap (where a fixture stands) stays a hole.
        let holed = deckRectangle(y: 0.5, x: 0...1, z: -0.5...0.5) + deckRectangle(y: 0.5, x: 1.6...3, z: -0.5...0.5)
        XCTAssertNil(try XCTUnwrap(DeckSurfaceGeometry.select(from: holed)).height(at: [1.3, 0], supportToBuildRoot: identity))
    }

    func testGridDeckHeightIsResolvedAtSnappedPointAndOffDeckIsInvalid() throws {
        let deck = try deckFixtureGeometry()
        let raw = Transform(translation: [1.43, 0.5, 0.07])
        let free = try XCTUnwrap(deck.resolving(raw, supportToBuildRoot: matrix_identity_float4x4))
        XCTAssertEqual(free.translation, raw.translation)
        let grid = try XCTUnwrap(GridSnapResolver.resolve(rawLocalTransform: raw, footprint: .init(width: 1, depth: 1), snapBehavior: .ground,
                                                          settings: .default, requestedQuarterTurns: 1))
        let contact = try XCTUnwrap(deck.resolving(grid.transform, supportToBuildRoot: matrix_identity_float4x4))
        XCTAssertEqual(contact.translation.x, grid.transform.translation.x)
        XCTAssertEqual(contact.translation.z, grid.transform.translation.z)
        XCTAssertEqual(contact.rotation.vector, grid.transform.rotation.vector)
        XCTAssertEqual(contact.translation.y, 0.5, accuracy: 0.00001)
        // A hit near the edge whose snapped point leaves the deck is invalid, not the floor.
        let edge = Transform(translation: [2.97, 0.5, 0])
        XCTAssertNotNil(deck.resolving(edge, supportToBuildRoot: matrix_identity_float4x4))
        let outside = try XCTUnwrap(GridSnapResolver.resolve(rawLocalTransform: edge, footprint: .init(width: 3, depth: 1), snapBehavior: .ground,
                                                             settings: .default, requestedQuarterTurns: 0))
        XCTAssertGreaterThan(outside.transform.translation.x, 2.98) // Deck ends at x 2.98.
        XCTAssertNil(deck.resolving(outside.transform, supportToBuildRoot: matrix_identity_float4x4))
    }

    private func registeredDock(in manager: WorldManager, root: Entity) throws -> (Model, ModelEntity, Entity, UUID) {
        let entry = try XCTUnwrap(try manifest().first { $0.id == "dock" })
        let model = Model(entry: entry, assetURL: rootURL(for: entry))
        let entity = ModelEntity(mesh: .generateBox(size: [3, 1, 1])); root.addChild(entity)
        let id = UUID(), preparation = UUID()
        manager.register(entity, model: model, instanceID: id)
        entity.components.set(PlacementSupportCollision(preparationID: preparation, isReady: true))
        entity.components.set(DeckPlacementSurface(preparationID: preparation, geometry: try deckFixtureGeometry()))
        let helper = Entity(); helper.components.set(DeckSurfaceHitComponent(preparationID: preparation)); entity.addChild(helper)
        return (model, entity, helper, id)
    }

    func testOrderedHitsUseDeckNotRailingUndersideOrStructuresBehindLand() throws {
        let (manager, buildRoot) = activeManager()
        let (dockModel, dock, helper, dockID) = try registeredDock(in: manager, root: buildRoot)
        let entries = try manifest()
        let chest = Model(entry: try XCTUnwrap(entries.first { $0.id == "chest" }), assetURL: URL(fileURLWithPath: "unused"))
        let boat = Model(entry: try XCTUnwrap(entries.first { $0.id == "fishing_boat" }), assetURL: URL(fileURLWithPath: "unused"))
        let railing = ModelEntity(mesh: .generateBox(size: 0.1)); dock.addChild(railing)
        let deckHit = PlacementSurfaceHit(entity: helper, position: [1, 0.5, 0.4], normal: [0, 1, 0], distance: 3)
        let railTop = PlacementSurfaceHit(entity: railing, position: [1, 0.9, 0.44], normal: [0, 1, 0], distance: 1)
        let railSide = PlacementSurfaceHit(entity: railing, position: [1, 0.7, 0.46], normal: [0, 0, 1], distance: 1)
        func candidate(_ hits: [PlacementSurfaceHit], pending: Model? = nil, models: [Model] = [], camera: SIMD3<Float> = [1, 2, 2]) -> PlacementTargetPolicy.ObjectCandidate? {
            NativePlacementManager.objectCandidate(from: hits, models: [dockModel] + models, pendingModel: pending ?? chest, worldManager: manager, cameraPosition: camera)
        }
        // Railing geometry neither supports nor masks the deck behind it.
        let target = try XCTUnwrap(candidate([railTop, deckHit]))
        XCTAssertEqual(target.instanceID, dockID); XCTAssertTrue(target.isDeckSurface); XCTAssertEqual(target.position.y, 0.5)
        XCTAssertEqual(candidate([railSide, deckHit])?.position.y, 0.5)
        XCTAssertNil(candidate([railTop])) // Railing alone: no false support, no bounds top.
        XCTAssertNil(candidate([.init(entity: dock, position: [1, 0.46, 0], normal: [0, -1, 0], distance: 1)], camera: [1, -1, 0])) // Underside.
        XCTAssertNil(candidate([deckHit], camera: [1, -1, 0])) // Deck seen from below.
        let policyTarget = try XCTUnwrap(PlacementTargetPolicy.select(objectCandidate: target, planeTarget: planeTarget(),
                                                                     pendingRole: chest.placementRole, pendingSnap: chest.snapBehavior))
        XCTAssertTrue(policyTarget.isDeckSurface); XCTAssertEqual(policyTarget.supportingObjectID, dockID)
        var notDeck = target; notDeck.isDeckSurface = false
        XCTAssertEqual(PlacementTargetPolicy.select(objectCandidate: notDeck, planeTarget: planeTarget(), pendingRole: chest.placementRole,
                                                    pendingSnap: chest.snapBehavior)?.source, .arPlane)
        XCTAssertEqual(PlacementTargetPolicy.select(purpose: .savedWorldRoot, objectCandidate: target, planeTarget: planeTarget(),
                                                    pendingRole: chest.placementRole, pendingSnap: chest.snapBehavior)?.source, .arPlane)
        // A boat or another structure is not a deck prop: the Dock blocks and falls back as before.
        XCTAssertNil(candidate([deckHit], pending: boat))
        // Foreground land wins; a rejected land side face still blocks the deck behind it.
        let landModel = Model(entry: try XCTUnwrap(entries.first { $0.id == "forest_island" }), assetURL: URL(fileURLWithPath: "unused"))
        let land = ModelEntity(mesh: .generateBox(size: 1)); buildRoot.addChild(land); manager.register(land, model: landModel)
        land.components.set(PlacementSupportCollision(preparationID: UUID(), isReady: true))
        XCTAssertEqual(candidate([.init(entity: land, position: [0, 0.4, 0], normal: [0, 1, 0], distance: 2), deckHit], models: [landModel])?.category, .land)
        XCTAssertNil(candidate([.init(entity: land, position: [0, 0.4, 0], normal: [1, 0, 0], distance: 2), deckHit], models: [landModel]))
        // Land behind the Dock is still reachable past the Dock's decoration (no deck hit).
        XCTAssertEqual(candidate([railTop, .init(entity: land, position: [0, 0.4, 0], normal: [0, 1, 0], distance: 4)], models: [landModel])?.category, .land)
        // Another structure does not offer its top.
        let hutModel = Model(entry: try XCTUnwrap(entries.first { $0.id == "beach_hut" }), assetURL: URL(fileURLWithPath: "unused"))
        let hut = ModelEntity(mesh: .generateBox(size: 1)); buildRoot.addChild(hut); manager.register(hut, model: hutModel)
        hut.components.set(PlacementSupportCollision(preparationID: UUID(), isReady: true))
        XCTAssertNil(candidate([.init(entity: hut, position: [0, 1, 0], normal: [0, 1, 0], distance: 1), deckHit], models: [hutModel]))
        // Temporary visuals, stale preparations, unready, disabled and detached Docks are rejected.
        let transient = Entity(); transient.components.set(NonSelectableComponent()); dock.addChild(transient)
        XCTAssertNil(candidate([.init(entity: transient, position: .zero, normal: [0, 1, 0], distance: 0)]))
        dock.components.set(PlacementSupportCollision(preparationID: UUID(), isReady: true))
        XCTAssertNil(candidate([deckHit]))
        dock.components.set(PlacementSupportCollision(preparationID: UUID(), isReady: false))
        XCTAssertNil(candidate([deckHit]))
        let surface = try XCTUnwrap(dock.components[DeckPlacementSurface.self] as? DeckPlacementSurface)
        dock.components.set(PlacementSupportCollision(preparationID: surface.preparationID, isReady: true))
        dock.isEnabled = false
        XCTAssertNil(candidate([deckHit]))
        dock.isEnabled = true
        manager.remove(entity: dock)
        XCTAssertNil(candidate([deckHit]))
    }

    func testDeckCaptureParityOffsetsStalenessAndIndependentProps() throws {
        let (manager, buildRoot) = activeManager()
        let (_, dock, _, dockID) = try registeredDock(in: manager, root: buildRoot)
        dock.position = [0.2, 0.3, -0.1] // A Dock raised above the floor.
        let surface = try XCTUnwrap(dock.components[DeckPlacementSurface.self] as? DeckPlacementSurface)
        let props = try manifest().filter { ["chest", "rock"].contains($0.id) }
        XCTAssertEqual(props.count, 2)
        var placedProps: [ModelEntity] = []
        for entry in props {
            let model = Model(entry: entry, assetURL: rootURL(for: entry))
            model.modelEntity = ModelEntity(mesh: .generateBox(size: [0.2, 0.15, 0.2]))
            let geometry = try XCTUnwrap(model.preparedPlacementGeometry())
            for mode in [PlacementMode.free, .grid] {
                for offset in [-1, 0, 2] {
                    let settings = PlacementSettings(); settings.selectedModel = model; settings.setPlacementMode(mode)
                    for _ in 0..<abs(offset) { settings.adjustPendingHeight(offset < 0 ? .lower : .raise) }
                    let raw = Transform(translation: [1.63, 0.8, -0.03])
                    let grid = mode == .grid
                        ? try XCTUnwrap(GridSnapResolver.resolve(rawLocalTransform: raw, footprint: entry.gridFootprint, snapBehavior: entry.snapBehavior, settings: .default, requestedQuarterTurns: 1)).transform
                        : raw
                    let contact = try XCTUnwrap(surface.geometry.resolving(grid, supportToBuildRoot: dock.transform.matrix))
                    XCTAssertEqual(contact.translation.y, 0.8, accuracy: 0.00001) // 0.5 deck + 0.3 raise, not bounds max.
                    let guide = try XCTUnwrap(settings.transformByApplyingPendingHeight(to: contact))
                    let registered = try XCTUnwrap(settings.transformByApplyingPendingHeight(to: try XCTUnwrap(geometry.rootTransform(for: contact))))
                    var solution = PendingPlacementSolution(id: UUID(), selectedAssetID: entry.id, rawWorldTransform: matrix_identity_float4x4,
                                                            rootLocalTransform: guide, targetSource: .placedObject, supportingObjectID: dockID,
                                                            capturedSurfaceHeight: contact.translation.y, gridCoordinateX: nil, gridCoordinateZ: nil,
                                                            isValid: true, capturedAt: Date())
                    solution.preparedModelID = geometry.id; solution.preparedRootTransform = registered
                    solution.deckSupportSnapshot = .init(instanceID: dockID, preparationID: surface.preparationID, supportTransform: dock.transform.matrix)
                    settings.publish(solution)
                    let captured = try XCTUnwrap(settings.capturePlacement(for: model)).solution
                    XCTAssertTrue(manager.isPlacementSupportValid(source: captured.targetSource, instanceID: dockID, deckSnapshot: captured.deckSupportSnapshot))
                    XCTAssertFalse(manager.isPlacementSupportValid(source: .arPlane, instanceID: nil, deckSnapshot: captured.deckSupportSnapshot))
                    let placed = try XCTUnwrap(model.makePlacementEntity(resolvedTransform: try XCTUnwrap(captured.preparedRootTransform), preparationID: try XCTUnwrap(captured.preparedModelID)))
                    buildRoot.addChild(placed); manager.register(placed, model: model)
                    // Guide and Place share one transform; the offset is applied once, upright.
                    XCTAssertEqual(placed.visualBounds(relativeTo: buildRoot).min.y, guide.translation.y, accuracy: 0.00001)
                    XCTAssertEqual(guide.translation.y, 0.8 + Float(offset) * VerticalAdjustmentConfiguration.stepMeters, accuracy: 0.00001)
                    // Upright: the resolved contact adds yaw only (catalog rotation is separate).
                    XCTAssertEqual(contact.rotation.vector.x, 0, accuracy: 0.00001)
                    XCTAssertEqual(contact.rotation.vector.z, 0, accuracy: 0.00001)
                    XCTAssertTrue(placed.parent === buildRoot)
                    // Moving the Dock after capture invalidates the capture, not the prop.
                    let propTransform = placed.transform
                    dock.position.y += 0.1
                    XCTAssertFalse(manager.isPlacementSupportValid(source: captured.targetSource, instanceID: dockID, deckSnapshot: captured.deckSupportSnapshot))
                    XCTAssertEqual(placed.transform.matrix.columns.3, propTransform.matrix.columns.3)
                    dock.position.y -= 0.1
                    placedProps.append(placed)
                }
            }
        }
        // Save → restore keeps each root-local transform exactly; no support data is written.
        let world = try XCTUnwrap(ScenePersistenceHelper.makeWorld(from: manager))
        let encoded = try JSONEncoder().encode(world)
        let json = String(decoding: encoded, as: UTF8.self)
        XCTAssertFalse(json.contains("supportingObjectID")); XCTAssertFalse(json.contains("preparationID")); XCTAssertFalse(json.contains("deck"))
        let decoded = try JSONDecoder().decode(SavedWorld.self, from: encoded)
        XCTAssertEqual(decoded.schemaVersion, 2)
        for placed in placedProps {
            let record = try XCTUnwrap(manager.placedAssets.values.first { $0.entity === placed })
            let saved = try XCTUnwrap(decoded.placedAssets.first { $0.id == record.id })
            let restoredRoot = Entity(); restoredRoot.position = [5, 1, -3]
            let restored = ModelEntity(mesh: .generateBox(size: [0.2, 0.15, 0.2])); restoredRoot.addChild(restored)
            XCTAssertTrue(SavedPlacedAssetRestorer.apply(saved, to: restored, under: restoredRoot))
            XCTAssertEqual(restored.transform.matrix.columns.3, placed.transform.matrix.columns.3)
            XCTAssertEqual(restored.orientation.vector, placed.orientation.vector)
        }
        // Deleting the Dock leaves every prop in place under build-root.
        let before = placedProps.map { $0.transform.matrix.columns.3 }
        manager.remove(entity: dock)
        XCTAssertEqual(placedProps.map { $0.transform.matrix.columns.3 }, before)
        XCTAssertTrue(placedProps.allSatisfy { $0.parent === buildRoot })
    }

    @MainActor
    func testBundledDockDeckPreparesAndRemainsTargetableAfterRestore() async throws {
        let entries = try manifest()
        let entry = try XCTUnwrap(entries.first { $0.id == "dock" })
        let chest = Model(entry: try XCTUnwrap(entries.first { $0.id == "chest" }), assetURL: URL(fileURLWithPath: "unused"))
        let model = Model(entry: entry, assetURL: rootURL(for: entry))
        let loaded = expectation(description: "Native dock import")
        model.asyncLoadModelEntity { success, error in XCTAssertTrue(success, String(describing: error)); loaded.fulfill() }
        await fulfillment(of: [loaded], timeout: 30)
        let view = ARView(frame: .zero, cameraMode: .nonAR, automaticallyConfigureSession: false)
        let anchor = AnchorEntity(world: SIMD3<Float>.zero); view.scene.addAnchor(anchor)
        let buildRoot = Entity(); anchor.addChild(buildRoot)
        let manager = WorldManager(); manager.activate(anchor: anchor, buildRoot: buildRoot)
        // Raised above the floor so a wrong (bounds or floor) height cannot pass.
        let placedDock = try XCTUnwrap(model.makePlacementEntity(using: Transform(translation: [0, 0.4, 0])))
        buildRoot.addChild(placedDock); manager.register(placedDock, model: model)
        let saved = SavedPlacedAsset(id: UUID(), catalogAssetID: entry.id, assetFileName: entry.fileName, displayName: entry.displayName,
                                     category: entry.category, localTransform: CodableTransform(placedDock.transform))
        for restore in [false, true] {
            var dock = placedDock
            if restore {
                placedDock.removeFromParent()
                dock = try XCTUnwrap(model.modelEntity?.clone(recursive: true)); buildRoot.addChild(dock)
                XCTAssertTrue(SavedPlacedAssetRestorer.apply(saved, to: dock, under: buildRoot))
                manager.register(dock, model: model, instanceID: saved.id)
            }
            dock.generateCollisionShapes(recursive: true) // Selection collisions, as configure() does.
            let ready = await PlacementCollisionGeometry.prepareSupport(dock, deck: true)
            XCTAssertTrue(ready)
            let surface = try XCTUnwrap(dock.components[DeckPlacementSurface.self] as? DeckPlacementSurface)
            // Inspected dock.usdz values (file units x 1000): bounds x -0.5...5.711, y -0.325...5.109
            // (lamp post), z -1.45...1.341; plank tops at y 1.77. Points are mapped through the
            // Dock's own bounds so the test does not depend on how the importer applies units.
            let authoredLow = SIMD3<Float>(-0.5, -0.325, -1.45), authoredHigh = SIMD3<Float>(5.711, 5.109, 1.341)
            let bounds = dock.visualBounds(relativeTo: dock)
            func local(_ authored: SIMD3<Float>) -> SIMD3<Float> {
                bounds.min + (authored - authoredLow) / (authoredHigh - authoredLow) * bounds.extents
            }
            XCTAssertEqual(surface.geometry.deckHeight, local([0, 1.77, 0]).y, accuracy: bounds.extents.y * 0.002)
            let deckY = dock.convert(position: local([2.65, 1.77, 0]), to: buildRoot).y
            let topY = dock.visualBounds(relativeTo: buildRoot).max.y
            XCTAssertGreaterThan(topY - deckY, 0.05)
            func ray(_ authored: SIMD3<Float>, up: Bool = false) -> (PlacementTargetPolicy.ObjectCandidate?, SIMD3<Float>) {
                let p = dock.convert(position: local(authored), to: buildRoot)
                let origin = SIMD3<Float>(p.x, up ? p.y - 1 : topY + 1, p.z)
                let hits = view.scene.raycast(origin: origin, direction: [0, up ? 1 : -1, 0], length: 10, query: .all).map {
                    PlacementSurfaceHit(entity: $0.entity, position: $0.position, normal: $0.normal, distance: $0.distance)
                }
                return (NativePlacementManager.objectCandidate(from: hits, models: [model], pendingModel: chest, worldManager: manager, cameraPosition: origin), p)
            }
            for authored: SIMD3<Float> in [[2.65, 0, 0], [0.33, 0, 0], [3.0, 0, -0.5]] { // Plank, plank gap, plank.
                let (hit, _) = ray(authored)
                let candidate = try XCTUnwrap(hit, "\(authored) restore=\(restore)")
                XCTAssertTrue(candidate.isDeckSurface)
                XCTAssertEqual(candidate.position.y, deckY, accuracy: 0.0005)
            }
            // Railing top over the deck edge: the deck below it, never the railing height.
            let (railing, _) = ray([2.65, 0, 1.18])
            XCTAssertEqual(try XCTUnwrap(railing).position.y, deckY, accuracy: 0.0005)
            XCTAssertNotNil(PlacedObjectResolver.registeredRoot(from: dock.children.first { $0.components[DeckSurfaceHitComponent.self] != nil }!, buildRoot: buildRoot))
            // Beyond the deck and from below: no Dock support.
            XCTAssertNil(ray([7.0, 0, 0]).0)
            XCTAssertNil(ray([2.65, 0, 0], up: true).0)
            let off = dock.convert(position: local([7.0, 1.77, 0]), to: buildRoot)
            XCTAssertNil(surface.geometry.height(at: [off.x, off.z], supportToBuildRoot: dock.transform.matrix))
        }
    }

    @MainActor
    func testDeckPreparationRunsOnlyForOptedInStructures() async throws {
        let entries = try manifest()
        let dock = try XCTUnwrap(entries.first { $0.id == "dock" }), hut = try XCTUnwrap(entries.first { $0.id == "beach_hut" })
        let root = Entity()
        let dockEntity = ModelEntity(mesh: .generateBox(size: [3, 0.2, 1])); root.addChild(dockEntity)
        PlacementCollisionGeometry.prepare(dockEntity, category: dock.category, role: dock.placementRole, supportsPlacedAssets: true)
        XCTAssertNotNil(dockEntity.components[PlacementSupportCollision.self])
        for _ in 0..<1000 {
            if (dockEntity.components[PlacementSupportCollision.self] as? PlacementSupportCollision)?.isReady == true { break }
            try await Task.sleep(nanoseconds: 10_000_000)
        }
        XCTAssertNotNil(dockEntity.components[DeckPlacementSurface.self])
        let hutEntity = ModelEntity(mesh: .generateBox(size: 1)); root.addChild(hutEntity)
        PlacementCollisionGeometry.prepare(hutEntity, category: hut.category, role: hut.placementRole, supportsPlacedAssets: hut.supportsPlacedAssets ?? false)
        XCTAssertNil(hutEntity.components[PlacementSupportCollision.self])
        let unflagged = ModelEntity(mesh: .generateBox(size: 1)); root.addChild(unflagged)
        PlacementCollisionGeometry.prepare(unflagged, category: dock.category, role: dock.placementRole)
        XCTAssertNil(unflagged.components[PlacementSupportCollision.self])
    }

    // MARK: - Per-instance animation pause

    private func loopClip() throws -> AnimationResource {
        let bob = FromToByAnimation<Transform>(from: Transform(translation: [0, 0, 0]), to: Transform(translation: [0, 0.1, 0]),
                                               duration: 2, bindTarget: .transform)
        return try AnimationResource.generate(with: bob)
    }

    /// Two placed copies of one animated catalog asset plus one static asset, in a live scene.
    @MainActor
    private func animatedScene() throws -> (WorldManager, Entity, [(UUID, ModelEntity)], (UUID, ModelEntity), AnimationResource) {
        let view = ARView(frame: .zero, cameraMode: .nonAR, automaticallyConfigureSession: false)
        let anchor = AnchorEntity(world: SIMD3<Float>.zero); view.scene.addAnchor(anchor)
        let buildRoot = Entity(); anchor.addChild(buildRoot)
        let manager = WorldManager(); manager.activate(anchor: anchor, buildRoot: buildRoot)
        let entries = try manifest()
        let crabs = Model(entry: try XCTUnwrap(entries.first { $0.id == "crabs" }), assetURL: URL(fileURLWithPath: "unused"))
        let rock = Model(entry: try XCTUnwrap(entries.first { $0.id == "rock" }), assetURL: URL(fileURLWithPath: "unused"))
        let clip = try loopClip()
        var copies: [(UUID, ModelEntity)] = []
        for x: Float in [0, 0.5] {
            let entity = ModelEntity(mesh: .generateBox(size: 0.1)); entity.position.x = x; buildRoot.addChild(entity)
            let id = UUID(); manager.register(entity, model: crabs, instanceID: id)
            XCTAssertTrue(manager.startAnimations(on: entity, animations: [clip]))
            copies.append((id, entity))
        }
        let still = ModelEntity(mesh: .generateBox(size: 0.1)); buildRoot.addChild(still)
        let stillID = UUID(); manager.register(still, model: rock, instanceID: stillID)
        XCTAssertFalse(manager.startAnimations(on: still, animations: []))
        return (manager, buildRoot, copies, (stillID, still), clip)
    }

    @MainActor
    func testPausingOneInstanceHoldsItsPoseAndLeavesTheOtherCopyPlaying() throws {
        let (manager, _, copies, (stillID, _), _) = try animatedScene()
        let (a, b) = (copies[0].0, copies[1].0)
        XCTAssertTrue(manager.hasAnimations(instanceID: a)); XCTAssertTrue(manager.hasAnimations(instanceID: b))
        XCTAssertFalse(manager.hasAnimations(instanceID: stillID)) // Static asset: no control.
        XCTAssertFalse(manager.setAnimationPaused(true, instanceID: stillID))
        let controllerA = try XCTUnwrap(manager.animationControllers[a]?.first)
        let controllerB = try XCTUnwrap(manager.animationControllers[b]?.first)
        controllerA.time = 0.7 // A mid-loop pose.
        XCTAssertTrue(manager.select(instanceID: a))
        XCTAssertTrue(manager.setAnimationPaused(true, instanceID: a))
        XCTAssertTrue(manager.isAnimationPaused(instanceID: a)); XCTAssertTrue(controllerA.isPaused)
        XCTAssertFalse(manager.isAnimationPaused(instanceID: b)); XCTAssertFalse(controllerB.isPaused)
        XCTAssertTrue(controllerB.isPlaying)
        let held = controllerA.time
        // Switching selection and coming back keeps the pause, keyed by instance, not catalog ID.
        XCTAssertTrue(manager.select(instanceID: b)); manager.clearSelection()
        XCTAssertTrue(manager.select(instanceID: a))
        XCTAssertTrue(manager.isAnimationPaused(instanceID: a)); XCTAssertFalse(manager.isAnimationPaused(instanceID: b))
        XCTAssertEqual(controllerA.time, held, accuracy: 0.0001)
        // Resume continues from the held time with the same handle: no restart, no new playback.
        XCTAssertTrue(manager.setAnimationPaused(false, instanceID: a))
        XCTAssertTrue(manager.animationControllers[a]?.first === controllerA)
        XCTAssertFalse(controllerA.isPaused)
        XCTAssertEqual(controllerA.time, held, accuracy: 0.0001)
        XCTAssertFalse(manager.isAnimationPaused(instanceID: a))
    }

    @MainActor
    func testLateStartAppliesPauseAndEditsStillWorkWhilePaused() throws {
        let (manager, _, copies, _, clip) = try animatedScene()
        let (id, entity) = copies[0]
        XCTAssertTrue(manager.setAnimationPaused(true, instanceID: id))
        // A playback setup that completes later starts already paused, never advancing.
        XCTAssertTrue(manager.startAnimations(on: entity, animations: [clip]))
        XCTAssertTrue(try XCTUnwrap(manager.animationControllers[id]?.first).isPaused)
        XCTAssertEqual(manager.animationControllers[id]?.count, 1) // Old handles replaced, not stacked.
        XCTAssertTrue(manager.select(instanceID: id))
        let before = entity.transform
        entity.transform = SelectionTransformEditor.rotated(entity.transform, radians: .pi / 8)
        entity.transform = SelectionTransformEditor.scaled(entity.transform, factor: 1.1)
        XCTAssertNotEqual(entity.transform.matrix, before.matrix)
        XCTAssertTrue(manager.adjustSelectedHeight(.raise))
        XCTAssertTrue(manager.isAnimationPaused(instanceID: id))
        // An unregistered template or placement preview has no playback owner.
        let preview = ModelEntity(mesh: .generateBox(size: 0.1))
        XCTAssertFalse(manager.startAnimations(on: preview, animations: [clip]))
    }

    @MainActor
    func testDeleteAndClearReleasePlaybackAndPauseStateWhichIsNeverSaved() throws {
        let (manager, _, copies, _, _) = try animatedScene()
        let (a, b) = (copies[0].0, copies[1].0)
        XCTAssertTrue(manager.setAnimationPaused(true, instanceID: a))
        XCTAssertTrue(manager.setAnimationPaused(true, instanceID: b))
        let world = try XCTUnwrap(ScenePersistenceHelper.makeWorld(from: manager))
        let json = String(decoding: try JSONEncoder().encode(world), as: UTF8.self).lowercased()
        XCTAssertFalse(json.contains("pause")); XCTAssertFalse(json.contains("animation")); XCTAssertFalse(json.contains("playback"))
        let controllerA = try XCTUnwrap(manager.animationControllers[a]?.first)
        XCTAssertTrue(manager.select(instanceID: a)); XCTAssertTrue(manager.removeSelected())
        XCTAssertNil(manager.animationControllers[a]); XCTAssertFalse(manager.isAnimationPaused(instanceID: a))
        XCTAssertFalse(controllerA.isPlaying)
        XCTAssertTrue(manager.isAnimationPaused(instanceID: b)) // The other copy is untouched.
        manager.remove(entity: copies[1].1)
        XCTAssertNil(manager.animationControllers[b]); XCTAssertFalse(manager.isAnimationPaused(instanceID: b))
        let (cleared, _, more, _, _) = try animatedScene()
        XCTAssertTrue(cleared.setAnimationPaused(true, instanceID: more[0].0))
        cleared.resetActiveWorld()
        XCTAssertTrue(cleared.animationControllers.isEmpty); XCTAssertTrue(cleared.pausedAnimationInstanceIDs.isEmpty)
    }

    // MARK: - Scene-level animation pause

    @MainActor
    func testScenePauseCombinesWithInstancePauseAndResumesOnlyUnpausedObjects() throws {
        let (manager, _, copies, _, _) = try animatedScene()
        let (a, b) = (copies[0].0, copies[1].0)
        let controllerA = try XCTUnwrap(manager.animationControllers[a]?.first)
        let controllerB = try XCTUnwrap(manager.animationControllers[b]?.first)
        controllerB.time = 0.9
        XCTAssertTrue(manager.setAnimationPaused(true, instanceID: a)) // A individually paused.
        manager.setSceneAnimationsPaused(true)
        XCTAssertTrue(controllerA.isPaused); XCTAssertTrue(controllerB.isPaused)
        XCTAssertTrue(manager.isAnimationEffectivelyPaused(instanceID: b))
        XCTAssertFalse(manager.isAnimationPaused(instanceID: b)) // B's own preference is unchanged.
        let heldB = controllerB.time
        // The object control changes only its own preference while the scene holds playback.
        XCTAssertTrue(manager.setAnimationPaused(false, instanceID: a))
        XCTAssertFalse(manager.isAnimationPaused(instanceID: a))
        XCTAssertTrue(controllerA.isPaused, "Scene pause still holds A")
        XCTAssertTrue(manager.setAnimationPaused(true, instanceID: a))
        // Releasing the scene resumes only B, on the same handle from its held time.
        manager.setSceneAnimationsPaused(false)
        XCTAssertTrue(controllerA.isPaused)
        XCTAssertFalse(controllerB.isPaused)
        XCTAssertTrue(manager.animationControllers[b]?.first === controllerB)
        XCTAssertEqual(controllerB.time, heldB, accuracy: 0.0001)
        XCTAssertTrue(manager.setAnimationPaused(false, instanceID: a))
        XCTAssertFalse(controllerA.isPaused)
    }

    @MainActor
    func testObjectsAttachedDuringScenePauseStartPausedThenPlay() throws {
        let (manager, buildRoot, copies, _, clip) = try animatedScene()
        XCTAssertTrue(manager.setAnimationPaused(true, instanceID: copies[0].0))
        manager.setSceneAnimationsPaused(true)
        // A third object placed (or a late asynchronous load finishing) while paused.
        let crabs = Model(entry: try XCTUnwrap(try manifest().first { $0.id == "crabs" }), assetURL: URL(fileURLWithPath: "unused"))
        let third = ModelEntity(mesh: .generateBox(size: 0.1)); buildRoot.addChild(third)
        let thirdID = UUID(); manager.register(third, model: crabs, instanceID: thirdID)
        XCTAssertTrue(manager.startAnimations(on: third, animations: [clip]))
        let controller = try XCTUnwrap(manager.animationControllers[thirdID]?.first)
        XCTAssertTrue(controller.isPaused, "Starts paused; never advances a frame")
        XCTAssertEqual(controller.time, 0, accuracy: 0.0001)
        manager.setSceneAnimationsPaused(false)
        XCTAssertFalse(controller.isPaused) // New object begins playing.
        XCTAssertTrue(try XCTUnwrap(manager.animationControllers[copies[0].0]?.first).isPaused) // Individually paused stays.
        XCTAssertFalse(try XCTUnwrap(manager.animationControllers[copies[1].0]?.first).isPaused)
    }

    @MainActor
    func testScenePauseWorksInEmptySceneSurvivesClearRestoreAndResetsWithSession() throws {
        let manager = WorldManager()
        manager.setSceneAnimationsPaused(true) // No world and no selection yet.
        XCTAssertTrue(manager.sceneAnimationsPaused)
        let view = ARView(frame: .zero, cameraMode: .nonAR, automaticallyConfigureSession: false)
        func newWorld() -> Entity {
            let anchor = AnchorEntity(world: SIMD3<Float>.zero); view.scene.addAnchor(anchor)
            let root = Entity(); anchor.addChild(root); manager.activate(anchor: anchor, buildRoot: root); return root
        }
        let crabs = Model(entry: try XCTUnwrap(try manifest().first { $0.id == "crabs" }), assetURL: URL(fileURLWithPath: "unused"))
        var root = newWorld()
        let first = ModelEntity(mesh: .generateBox(size: 0.1)); root.addChild(first); manager.register(first, model: crabs)
        XCTAssertTrue(manager.startAnimations(on: first, animations: [try loopClip()]))
        let saved = try XCTUnwrap(ScenePersistenceHelper.makeWorld(from: manager))
        let json = String(decoding: try JSONEncoder().encode(saved), as: UTF8.self).lowercased()
        XCTAssertFalse(json.contains("pause")); XCTAssertFalse(json.contains("animation"))
        // Clear → Restore in the same builder session keeps the scene pause.
        manager.resetActiveWorld()
        XCTAssertTrue(manager.sceneAnimationsPaused)
        XCTAssertTrue(manager.animationControllers.isEmpty)
        root = newWorld()
        XCTAssertTrue(manager.sceneAnimationsPaused)
        let restored = ModelEntity(mesh: .generateBox(size: 0.1)); root.addChild(restored)
        manager.register(restored, model: crabs, instanceID: try XCTUnwrap(saved.placedAssets.first).id)
        XCTAssertTrue(manager.startAnimations(on: restored, animations: [try loopClip()]))
        XCTAssertTrue(try XCTUnwrap(manager.animationControllers.values.first?.first).isPaused)
        // Ending or starting a builder session resets it; restored objects then play.
        manager.resetBuilderSessionAnimationState()
        XCTAssertFalse(manager.sceneAnimationsPaused)
        XCTAssertFalse(try XCTUnwrap(manager.animationControllers.values.first?.first).isPaused)
        XCTAssertFalse(WorldManager().sceneAnimationsPaused)
    }

    // MARK: - Session virtual lighting

    @MainActor
    func testSceneLightingDefaultsDoNotAddSceneEntities() {
        let lighting = SceneLightingController()
        let anchor = AnchorEntity(world: .zero)
        let root = Entity(); root.name = "build-root"; anchor.addChild(root)
        lighting.beginSession()
        lighting.attach(to: anchor)
        XCTAssertEqual(lighting.configuration, .default)
        XCTAssertEqual(anchor.children.count, 1)
        lighting.reset()
        XCTAssertTrue(root.parent === anchor)
        XCTAssertEqual(anchor.children.count, 1)
        lighting.endSession()
        XCTAssertEqual(lighting.configuration, .default)
    }

#if DEBUG
    @MainActor
    func testWarmLightingTogglesReuseOneNonSelectableLightAndResetExactly() throws {
        let lighting = SceneLightingController()
        let anchor = AnchorEntity(world: .zero)
        let root = Entity(); anchor.addChild(root)
        lighting.beginSession(); lighting.attach(to: anchor)
        lighting.apply(.warmTest)
        let light = try XCTUnwrap(anchor.children.compactMap { $0 as? DirectionalLight }.first)
        XCTAssertNotNil(light.components[NonSelectableComponent.self])
        XCTAssertNil(light.components[CollisionComponent.self])
        XCTAssertNil(light.components[LocalModelComponent.self])
        XCTAssertEqual(light.light.intensity, 1500)
        for _ in 0..<10 {
            lighting.reset()
            XCTAssertEqual(anchor.children.count, 1)
            lighting.apply(.warmTest)
            lighting.apply(.warmTest)
            XCTAssertEqual(anchor.children.count, 2)
            XCTAssertTrue(light.parent === anchor)
        }
        XCTAssertEqual(root.children.count, 0)
        lighting.reset()
        XCTAssertNil(light.parent)
        XCTAssertEqual(lighting.configuration, .default)
    }

    @MainActor
    func testLightingSurvivesClearRestoreWithoutChangingSavedObjectsOrPause() throws {
        let scene = SceneManager(), manager = WorldManager()
        scene.lighting.beginSession()
        scene.lighting.apply(.warmTest) // Also works before the first world anchor exists.
        let old = AnchorEntity(world: .zero)
        scene.activeAnchor = old
        let light = try XCTUnwrap(old.children.compactMap { $0 as? DirectionalLight }.first)
        scene.clearCurrentScene()
        XCTAssertNil(light.parent)
        XCTAssertEqual(scene.lighting.configuration, .warmTest)
        let restored = AnchorEntity(world: SIMD3<Float>(1, 0, 2)), root = Entity()
        root.name = "build-root"; restored.addChild(root)
        manager.activate(anchor: restored, buildRoot: root)
        let (_, object) = registeredObject(id: "tree", name: "Tree", in: manager, root: root)
        let original = object.transform.matrix
        let before = try XCTUnwrap(ScenePersistenceHelper.makeWorld(from: manager))
        scene.activeAnchor = restored
        scene.activeAnchor = restored
        manager.setSceneAnimationsPaused(true)
        XCTAssertTrue(light.parent === restored)
        XCTAssertEqual(restored.children.count, 2)
        XCTAssertEqual(root.children.count, 1)
        XCTAssertTrue(object.parent === root)
        XCTAssertEqual(object.transform.matrix, original)
        let after = try XCTUnwrap(ScenePersistenceHelper.makeWorld(from: manager))
        XCTAssertEqual(before.placedAssets.count, 1)
        XCTAssertEqual(after.placedAssets.count, 1)
        XCTAssertEqual(before.placedAssets.first?.id, after.placedAssets.first?.id)
        scene.lighting.reset()
        XCTAssertTrue(manager.sceneAnimationsPaused)
        XCTAssertEqual(restored.children.count, 1)
        XCTAssertEqual(object.transform.matrix, original)
    }

    @MainActor
    func testLightingSessionCleanupReleasesLightAndRejectsLateAttachment() {
        let lighting = SceneLightingController()
        let anchor = AnchorEntity(world: .zero)
        lighting.beginSession(); lighting.attach(to: anchor); lighting.apply(.warmTest)
        weak var releasedLight: Entity = anchor.children.first
        XCTAssertNotNil(releasedLight)
        lighting.endSession(); lighting.endSession()
        XCTAssertNil(releasedLight)
        XCTAssertEqual(anchor.children.count, 0)
        lighting.attach(to: anchor); lighting.apply(.warmTest)
        XCTAssertEqual(anchor.children.count, 0)
        XCTAssertEqual(lighting.configuration, .default)
        lighting.beginSession(); lighting.attach(to: anchor)
        XCTAssertEqual(lighting.configuration, .default)
        XCTAssertEqual(anchor.children.count, 0)
    }
#endif


    @MainActor
    func testDefaultAsyncModelInitializerReportsFailureAndAllowsRetry() async throws {
        let entry = try XCTUnwrap(manifest().first)
        let missing = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString).appendingPathExtension("usdz")
        let model = Model(entry: entry, assetURL: missing)
        for _ in 0..<2 {
            let failed = expectation(description: "Async initializer failure completes its waiter")
            model.asyncLoadModelEntity { success, error in
                XCTAssertTrue(Thread.isMainThread)
                XCTAssertFalse(success)
                XCTAssertNotNil(error)
                failed.fulfill()
            }
            await fulfillment(of: [failed], timeout: 10)
            XCTAssertNil(model.modelEntity)
        }
    }


    // MARK: - Local-time scene lighting

    private func lightingCalendar(hoursFromGMT: Int = 0) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: hoursFromGMT * 3600)!
        return calendar
    }

    private func lightingDate(hour: Int, minute: Int = 0, second: Int = 0) -> Date {
        lightingCalendar().date(from: DateComponents(year: 2026, month: 12, day: 16,
                                                    hour: hour, minute: minute, second: second))!
    }

    func testLightingProfilesAndLocalTimeInterpolationIncludingMidnight() {
        let calendar = lightingCalendar()
        for (hour, time) in [(0, SceneTimeOfDay.night), (7, .morning), (12, .day), (18, .evening), (22, .night)] {
            XCTAssertEqual(SceneLightingProfile.automatic(at: lightingDate(hour: hour), calendar: calendar), time.profile)
        }
        let midnightBefore = SceneLightingProfile.automatic(at: lightingDate(hour: 23, minute: 59, second: 59), calendar: calendar)
        let midnightAfter = SceneLightingProfile.automatic(at: lightingDate(hour: 0), calendar: calendar)
        XCTAssertEqual(midnightBefore, midnightAfter)
        let halfway = SceneLightingProfile.automatic(at: lightingDate(hour: 6), calendar: calendar)
        let night = SceneTimeOfDay.night.profile, morning = SceneTimeOfDay.morning.profile
        for axis in 0..<3 {
            XCTAssertEqual(halfway.color[axis], (night.color[axis] + morning.color[axis]) / 2, accuracy: 0.000001)
        }
        XCTAssertEqual(halfway.intensity, (night.intensity + morning.intensity) / 2)
        XCTAssertEqual(halfway.environmentOffset, (night.environmentOffset + morning.environmentOffset) / 2)
        XCTAssertNotEqual(SceneTimeOfDay.morning.profile, SceneTimeOfDay.evening.profile)
        XCTAssertLessThan(night.intensity, SceneTimeOfDay.day.profile.intensity)
        XCTAssertGreaterThan(night.intensity, 0) // Readability still needs the actual AR visual check.
        XCTAssertEqual(SceneLightingProfile.automatic(at: lightingDate(hour: 12), calendar: lightingCalendar(hoursFromGMT: 6)), SceneTimeOfDay.evening.profile)
    }

    @MainActor
    func testManualLightingHoldsAndAutoResamplesCurrentClock() {
        var date = lightingDate(hour: 7)
        let calendar = lightingCalendar()
        let lighting = SceneLightingController(now: { date }, calendar: { calendar })
        lighting.beginSession(); lighting.apply(.automatic)
        XCTAssertTrue(lighting.isObservingClock)
        XCTAssertEqual(lighting.resolvedProfile, SceneTimeOfDay.morning.profile)
        for time in SceneTimeOfDay.allCases {
            lighting.apply(.manual(time))
            XCTAssertFalse(lighting.isObservingClock)
            date = lightingDate(hour: 22)
            lighting.refreshFromClock()
            XCTAssertEqual(lighting.resolvedProfile, time.profile)
        }
        lighting.apply(.automatic)
        XCTAssertEqual(lighting.resolvedProfile, SceneTimeOfDay.night.profile)
        date = lightingDate(hour: 12); lighting.refreshFromClock()
        XCTAssertEqual(lighting.resolvedProfile, SceneTimeOfDay.day.profile)
        lighting.reset()
        XCTAssertNil(lighting.resolvedProfile)
        XCTAssertFalse(lighting.isObservingClock)
        lighting.apply(.automatic); lighting.endSession()
        XCTAssertFalse(lighting.isObservingClock)
        lighting.beginSession(); lighting.refreshFromClock()
        XCTAssertEqual(lighting.configuration, .default)
        XCTAssertNil(lighting.resolvedProfile)
    }

    @MainActor
    func testLightingClockAndForegroundNotificationsResampleAndStopAtSessionEnd() async {
        var date = lightingDate(hour: 7)
        var calendar = lightingCalendar()
        let center = NotificationCenter()
        let lighting = SceneLightingController(now: { date }, calendar: { calendar }, notifications: center)
        lighting.beginSession(); lighting.apply(.automatic)
        let notifications: [Notification.Name] = [UIApplication.didBecomeActiveNotification,
            UIApplication.significantTimeChangeNotification, .NSSystemClockDidChange, .NSSystemTimeZoneDidChange]
        for (index, name) in notifications.enumerated() {
            let updated = expectation(description: "Refresh on \(name.rawValue)")
            let subscription = lighting.$resolvedProfile.dropFirst().sink { _ in updated.fulfill() }
            date = lightingDate(hour: index.isMultiple(of: 2) ? 12 : 7)
            calendar = lightingCalendar(hoursFromGMT: index == 3 ? 5 : 0)
            center.post(name: name, object: nil)
            await fulfillment(of: [updated], timeout: 2)
            XCTAssertEqual(lighting.resolvedProfile, SceneLightingProfile.automatic(at: date, calendar: calendar))
            subscription.cancel()
        }
        lighting.endSession()
        let unexpected = expectation(description: "Ended session ignores clock notifications")
        unexpected.isInverted = true
        let subscription = lighting.$resolvedProfile.dropFirst().sink { _ in unexpected.fulfill() }
        center.post(name: UIApplication.didBecomeActiveNotification, object: nil)
        await fulfillment(of: [unexpected], timeout: 0.1)
        XCTAssertFalse(lighting.isObservingClock)
        XCTAssertNil(lighting.resolvedProfile)
        subscription.cancel()
    }

    @MainActor
    func testTimeOfDayReusesLightAndPreservesManualAcrossRestoreAndPause() throws {
        let scene = SceneManager(), manager = WorldManager()
        scene.lighting.beginSession()
        let anchor = AnchorEntity(world: .zero), root = Entity()
        anchor.addChild(root); manager.activate(anchor: anchor, buildRoot: root); scene.activeAnchor = anchor
        let (_, object) = registeredObject(id: "tree", name: "Tree", in: manager, root: root)
        let transform = object.transform.matrix
        scene.lighting.apply(.manual(.morning))
        let light = try XCTUnwrap(anchor.children.compactMap { $0 as? DirectionalLight }.first)
        for time in SceneTimeOfDay.allCases {
            scene.lighting.apply(.manual(time))
            XCTAssertEqual(anchor.children.count, 2)
            XCTAssertTrue(light.parent === anchor)
            XCTAssertEqual(light.light.intensity, time.profile.intensity)
        }
        manager.setSceneAnimationsPaused(true)
        XCTAssertEqual(scene.lighting.configuration, .manual(.night))
        XCTAssertEqual(object.transform.matrix, transform)
        XCTAssertEqual(try XCTUnwrap(ScenePersistenceHelper.makeWorld(from: manager)).placedAssets.count, 1)
        scene.clearCurrentScene()
        let restored = AnchorEntity(world: SIMD3<Float>(1, 0, 2))
        scene.activeAnchor = restored
        XCTAssertTrue(light.parent === restored)
        XCTAssertEqual(scene.lighting.configuration, .manual(.night))
        XCTAssertFalse(scene.lighting.isObservingClock)
        scene.lighting.endSession()
        XCTAssertNil(light.parent)
    }

    @MainActor
    func testLightingRestoresOriginalVirtualEnvironmentIntensity() {
        let view = ARView(frame: .zero, cameraMode: .nonAR, automaticallyConfigureSession: false)
        view.environment.lighting.intensityExponent = 0.75
        let lighting = SceneLightingController()
        lighting.beginSession(); lighting.bind(to: view)
        XCTAssertEqual(view.environment.lighting.intensityExponent, 0.75)
        lighting.apply(.manual(.night))
        XCTAssertEqual(view.environment.lighting.intensityExponent, -0.75)
        lighting.bind(to: view) // Rebinding cannot capture the modified value as the baseline.
        lighting.reset()
        XCTAssertEqual(view.environment.lighting.intensityExponent, 0.75)
        lighting.apply(.manual(.evening)); lighting.endSession()
        XCTAssertEqual(view.environment.lighting.intensityExponent, 0.75)
        XCTAssertEqual(lighting.configuration, .default)
    }


#if DEBUG
    // MARK: - Unverified runtime material probe (no production emission selectors)

    @MainActor
    private func materialProbeScene() -> (WorldManager, Model, ModelEntity, UUID, ModelEntity, ModelEntity) {
        let manager = WorldManager(), anchor = AnchorEntity(world: .zero), root = Entity()
        root.name = "build-root"; anchor.addChild(root); manager.activate(anchor: anchor, buildRoot: root)
        manager.environmentalMaterials.beginSession()
        let entry = AssetManifestEntry(id: "lighthouse", fileName: "lighthouse.usdz", displayName: "Lighthouse",
                                       category: .structures, thumbnailFileName: "lighthouse.png", defaultScale: 1,
                                       rotationXDegrees: 0, placementRole: .structure, gridFootprint: .init(width: 1, depth: 1), snapBehavior: .ground)
        let model = Model(entry: entry, assetURL: URL(fileURLWithPath: "/unused-fixture.usdz"))
        var material = PhysicallyBasedMaterial()
        material.emissiveIntensity = 0.4
        material.roughness = .init(floatLiteral: 0.62)
        let source = ModelEntity(mesh: .generateBox(size: 0.1), materials: [material]); source.name = "fixture-renderer"
        model.modelEntity = source
        let a = source.clone(recursive: true), b = source.clone(recursive: true)
        root.addChild(a); root.addChild(b)
        let id = UUID(); manager.register(a, model: model, instanceID: id); manager.register(b, model: model)
        return (manager, model, source, id, a, b)
    }

    func testRuntimeMaterialSelectorRejectsMissingAmbiguousChangedAndUnsupportedSlots() throws {
        let root = Entity(), renderer = ModelEntity(mesh: .generateBox(size: 0.1), materials: [PhysicallyBasedMaterial()])
        renderer.name = "observed"; root.addChild(renderer)
        let slot = try XCTUnwrap(RuntimeMaterialDiagnostics.slots(in: root).first)
        XCTAssertTrue(try RuntimeMaterialDiagnostics.resolve(RuntimeMaterialSelector(slot), in: root) === renderer)
        renderer.name = "changed"
        XCTAssertThrowsError(try RuntimeMaterialDiagnostics.resolve(RuntimeMaterialSelector(slot), in: root)) {
            XCTAssertEqual($0 as? RuntimeMaterialProbeError, .missingEntity)
        }
        renderer.name = "observed"
        let duplicate = renderer.clone(recursive: true); root.addChild(duplicate)
        XCTAssertThrowsError(try RuntimeMaterialDiagnostics.resolve(RuntimeMaterialSelector(slot), in: root)) {
            XCTAssertEqual($0 as? RuntimeMaterialProbeError, .ambiguousEntity)
        }
        duplicate.removeFromParent()
        var component = try XCTUnwrap(renderer.components[ModelComponent.self]); component.materials = []
        renderer.components.set(component)
        XCTAssertThrowsError(try RuntimeMaterialDiagnostics.resolve(RuntimeMaterialSelector(slot), in: root)) {
            XCTAssertEqual($0 as? RuntimeMaterialProbeError, .missingMaterial)
        }
        component.materials = [SimpleMaterial()]; renderer.components.set(component)
        XCTAssertThrowsError(try RuntimeMaterialDiagnostics.resolve(RuntimeMaterialSelector(slot), in: root)) {
            XCTAssertEqual($0 as? RuntimeMaterialProbeError, .changedMaterialType)
        }
        XCTAssertFalse(try XCTUnwrap(RuntimeMaterialDiagnostics.slots(in: root).first).supportsEmissionPreview)
    }

    @MainActor
    func testMaterialPreviewIsInstanceLocalRestoresAndKeepsSavedTransforms() throws {
        let (manager, _, source, id, a, b) = materialProbeScene()
        let selector = RuntimeMaterialSelector(try XCTUnwrap(RuntimeMaterialDiagnostics.slots(in: a).first))
        let probe = RuntimeMaterialProbe(), before = a.transform.matrix
        let savedBefore = try XCTUnwrap(ScenePersistenceHelper.makeWorld(from: manager))
        try probe.preview(selector, instanceID: id, manager: manager)
        XCTAssertEqual((a.model?.materials.first as? PhysicallyBasedMaterial)?.emissiveIntensity, 2)
        XCTAssertEqual((a.model?.materials.first as? PhysicallyBasedMaterial)?.roughness.scale, 0.62)
        XCTAssertEqual((b.model?.materials.first as? PhysicallyBasedMaterial)?.emissiveIntensity, 0.4)
        XCTAssertEqual((source.model?.materials.first as? PhysicallyBasedMaterial)?.emissiveIntensity, 0.4)
        XCTAssertEqual(a.transform.matrix, before)
        let savedAfter = try XCTUnwrap(ScenePersistenceHelper.makeWorld(from: manager))
        XCTAssertEqual(try JSONEncoder().encode(savedBefore.placedAssets), try JSONEncoder().encode(savedAfter.placedAssets))
        probe.reset(); probe.reset()
        XCTAssertEqual((a.model?.materials.first as? PhysicallyBasedMaterial)?.emissiveIntensity, 0.4)
        XCTAssertNil(probe.activeInstanceID)
        var component = try XCTUnwrap(a.model); component.materials = [SimpleMaterial()]; a.model = component
        let unsupported = RuntimeMaterialSelector(try XCTUnwrap(RuntimeMaterialDiagnostics.slots(in: a).first))
        XCTAssertThrowsError(try probe.preview(unsupported, instanceID: id, manager: manager)) {
            XCTAssertEqual($0 as? RuntimeMaterialProbeError, .unsupportedMaterial)
        }
    }

    @MainActor
    func testMaterialProbePrunesDeletedClearedAndReplacedInstances() throws {
        let (manager, model, _, id, entity, _) = materialProbeScene()
        let selector = RuntimeMaterialSelector(try XCTUnwrap(RuntimeMaterialDiagnostics.slots(in: entity).first))
        let probe = RuntimeMaterialProbe()
        try probe.preview(selector, instanceID: id, manager: manager)
        manager.remove(entity: entity); probe.prune(using: manager)
        XCTAssertNil(probe.activeInstanceID)
        XCTAssertEqual((entity.model?.materials.first as? PhysicallyBasedMaterial)?.emissiveIntensity, 0.4)
        XCTAssertThrowsError(try probe.preview(selector, instanceID: id, manager: manager))
        let replacement = entity.clone(recursive: true)
        try XCTUnwrap(manager.buildRoot).addChild(replacement); manager.register(replacement, model: model, instanceID: id)
        try probe.preview(selector, instanceID: id, manager: manager)
        let newer = entity.clone(recursive: true)
        try XCTUnwrap(manager.buildRoot).addChild(newer)
        manager.register(newer, model: model, instanceID: id)
        probe.prune(using: manager) // Same UUID, different entity: never restore into the replacement.
        XCTAssertNil(probe.activeInstanceID)
        XCTAssertEqual((replacement.model?.materials.first as? PhysicallyBasedMaterial)?.emissiveIntensity, 0.4)
        XCTAssertEqual((newer.model?.materials.first as? PhysicallyBasedMaterial)?.emissiveIntensity, 0.4)
        try probe.preview(selector, instanceID: id, manager: manager)
        manager.resetActiveWorld(); probe.prune(using: manager)
        XCTAssertNil(probe.activeInstanceID)
        XCTAssertEqual((newer.model?.materials.first as? PhysicallyBasedMaterial)?.emissiveIntensity, 0.4)
    }

    @MainActor
    func testMaterialProbeDoesNotTouchPausedPlaybackOrLightingMode() throws {
        let (manager, _, _, id, entity, _) = materialProbeScene()
        let definition = FromToByAnimation<Transform>(from: .identity, to: Transform(translation: [0.1, 0, 0]), duration: 2, bindTarget: .transform)
        let clip = try AnimationResource.generate(with: definition)
        XCTAssertTrue(manager.startAnimations(on: entity, animations: [clip]))
        XCTAssertTrue(manager.setAnimationPaused(true, instanceID: id))
        manager.setSceneAnimationsPaused(true)
        let handle = try XCTUnwrap(manager.animationControllers[id]?.first); handle.time = 0.7
        let lighting = SceneLightingController(); lighting.beginSession()
        let probe = RuntimeMaterialProbe()
        let selector = RuntimeMaterialSelector(try XCTUnwrap(RuntimeMaterialDiagnostics.slots(in: entity).first))
        for configuration in [SceneLightingController.Configuration.default, .automatic, .manual(.day), .manual(.night)] {
            lighting.apply(configuration)
            try probe.preview(selector, instanceID: id, manager: manager)
            XCTAssertTrue(handle.isPaused)
            XCTAssertTrue(manager.animationControllers[id]?.first === handle)
            XCTAssertEqual(handle.time, 0.7, accuracy: 0.0001)
            probe.reset()
            XCTAssertEqual(lighting.configuration, configuration)
        }
        lighting.endSession(); probe.reset()
        XCTAssertNil(probe.activeInstanceID)
    }

    @MainActor
    func testShippedPilotsCanBeInspectedOnProductionLoadedPlacedAndRestoredCopies() async throws {
        let entries = try manifest()
        for id in RuntimeMaterialDiagnostics.pilotIDs.sorted() {
            let entry = try XCTUnwrap(entries.first { $0.id == id })
            let model = Model(entry: entry, assetURL: root.appendingPathComponent("App Ready USDZ/\(entry.fileName)"))
            let loaded = expectation(description: "Load shipped material pilot \(id)")
            model.asyncLoadModelEntity { success, error in
                XCTAssertTrue(success, String(describing: error)); loaded.fulfill()
            }
            await fulfillment(of: [loaded], timeout: 30)
            let source = try XCTUnwrap(model.modelEntity)
            XCTAssertFalse(RuntimeMaterialDiagnostics.slots(in: source).isEmpty, id)
            let placed = try XCTUnwrap(model.makePlacementEntity(using: .identity))
            let manager = WorldManager(), anchor = AnchorEntity(world: .zero), buildRoot = Entity()
            anchor.addChild(buildRoot); manager.activate(anchor: anchor, buildRoot: buildRoot)
            buildRoot.addChild(placed); let instanceID = UUID(); manager.register(placed, model: model, instanceID: instanceID)
            RuntimeMaterialDiagnostics.log(placed, assetID: id, stage: "test-placed-clone")
            let saved = try XCTUnwrap(ScenePersistenceHelper.makeWorld(from: manager)?.placedAssets.first)
            let restoredRoot = Entity(), restored = source.clone(recursive: true)
            restoredRoot.addChild(restored)
            XCTAssertTrue(SavedPlacedAssetRestorer.apply(saved, to: restored, under: restoredRoot))
            let restoredManager = WorldManager(), restoredAnchor = AnchorEntity(world: SIMD3<Float>(1, 0, 2))
            restoredAnchor.addChild(restoredRoot)
            restoredManager.activate(anchor: restoredAnchor, buildRoot: restoredRoot)
            restoredManager.register(restored, model: model, instanceID: saved.id)
            RuntimeMaterialDiagnostics.log(restored, assetID: id, stage: "test-restored-clone")
            for entity in [placed, restored] {
                let slots = RuntimeMaterialDiagnostics.slots(in: entity)
                XCTAssertFalse(slots.isEmpty, id)
                // No guessed SearchBeam/Part5/Mesh_5 selectors and no automatic override.
                // This records import structure, not visual semantic independence.
            }
            XCTAssertEqual(restored.transform.matrix, placed.transform.matrix)
        }
    }
    @MainActor
    func testShippedExpansionCandidatesExposeSlotsOnLoadedPlacedAndRestoredCopies() async throws {
        let entries = try manifest()
        for id in RuntimeMaterialDiagnostics.candidateIDs.sorted() {
            let entry = try XCTUnwrap(entries.first { $0.id == id })
            let model = Model(entry: entry, assetURL: root.appendingPathComponent("App Ready USDZ/\(entry.fileName)"))
            let loaded = expectation(description: "Load shipped material pilot \(id)")
            model.asyncLoadModelEntity { success, error in
                XCTAssertTrue(success, String(describing: error)); loaded.fulfill()
            }
            await fulfillment(of: [loaded], timeout: 30)
            let source = try XCTUnwrap(model.modelEntity)
            XCTAssertFalse(RuntimeMaterialDiagnostics.slots(in: source).isEmpty, id)
            let placed = try XCTUnwrap(model.makePlacementEntity(using: .identity))
            let manager = WorldManager(), anchor = AnchorEntity(world: .zero), buildRoot = Entity()
            anchor.addChild(buildRoot); manager.activate(anchor: anchor, buildRoot: buildRoot)
            buildRoot.addChild(placed); let instanceID = UUID(); manager.register(placed, model: model, instanceID: instanceID)
            RuntimeMaterialDiagnostics.log(placed, assetID: id, stage: "test-placed-clone")
            let saved = try XCTUnwrap(ScenePersistenceHelper.makeWorld(from: manager)?.placedAssets.first)
            let restoredRoot = Entity(), restored = source.clone(recursive: true)
            restoredRoot.addChild(restored)
            XCTAssertTrue(SavedPlacedAssetRestorer.apply(saved, to: restored, under: restoredRoot))
            let restoredManager = WorldManager(), restoredAnchor = AnchorEntity(world: SIMD3<Float>(1, 0, 2))
            restoredAnchor.addChild(restoredRoot)
            restoredManager.activate(anchor: restoredAnchor, buildRoot: restoredRoot)
            restoredManager.register(restored, model: model, instanceID: saved.id)
            RuntimeMaterialDiagnostics.log(restored, assetID: id, stage: "test-restored-clone")
            for entity in [placed, restored] {
                let slots = RuntimeMaterialDiagnostics.slots(in: entity)
                XCTAssertFalse(slots.isEmpty, id)
                // No guessed SearchBeam/Part5/Mesh_5 selectors and no automatic override.
                // This records import structure, not visual semantic independence.
            }
            XCTAssertEqual(restored.transform.matrix, placed.transform.matrix)
        }
    }
    func testExpansionEligibilityDoesNotExpandProductionRegistry() throws {
        XCTAssertEqual(RuntimeMaterialDiagnostics.candidateIDs.count, 16)
        XCTAssertEqual(RuntimeMaterialDiagnostics.inspectableIDs.count, 18)
        XCTAssertFalse(RuntimeMaterialDiagnostics.inspectableIDs.contains("rock"))
        XCTAssertTrue(RuntimeMaterialDiagnostics.candidateIDs.isSubset(of: Set(try manifest().map(\.id))))
        XCTAssertEqual(EnvironmentalMaterialConfiguration.registry.count, 5)
        XCTAssertEqual(Set(EnvironmentalMaterialConfiguration.registry.map(\.assetID)), RuntimeMaterialDiagnostics.pilotIDs)
    }

    @MainActor
    func testCandidateReportsRoundTripReplaceBoundAndClearWithoutApproval() throws {
        let reports = RuntimeMaterialReports()
        var finding = RuntimeMaterialFinding(assetID: "dock", instanceID: UUID(), entityPath: ["quoted\"/node"],
            childIndices: [1, 2], materialIndex: 3, materialType: "observed", previewSupported: false,
            visibleRegion: "Unknown\nfixture", isolated: "Not checked", unrelatedGeometry: "Not checked",
            animationFunctional: "Not checked", phase: "Placed")
        reports.record(finding)
        XCTAssertEqual(try JSONDecoder().decode([RuntimeMaterialFinding].self, from: Data(reports.json().utf8)), [finding])
        finding.visibleRegion = "Deck also affected"; reports.record(finding)
        XCTAssertEqual(reports.findings.count, 1)
        finding.phase = "Restored"; reports.record(finding)
        XCTAssertEqual(reports.findings.count, 2)
        for _ in 0..<260 { finding.instanceID = UUID(); reports.record(finding) }
        XCTAssertEqual(reports.findings.count, 256)
        reports.clear(); XCTAssertTrue(reports.findings.isEmpty)
    }

    @MainActor
    func testCandidatePreviewRestoresAndDoesNotRegisterProductionBinding() throws {
        let (manager, _, source, copies) = emissionFixture("log_cabin")
        let (id, entity) = copies[0]
        let slot = try XCTUnwrap(RuntimeMaterialDiagnostics.slots(in: entity).first)
        let probe = RuntimeMaterialProbe()
        try probe.preview(RuntimeMaterialSelector(slot), instanceID: id, manager: manager)
        XCTAssertEqual((source.model?.materials[0] as? PhysicallyBasedMaterial)?.emissiveIntensity, 0.4)
        XCTAssertEqual((copies[1].1.model?.materials[0] as? PhysicallyBasedMaterial)?.emissiveIntensity, 0.4)
        manager.environmentalMaterials.apply(.night)
        probe.reset()
        XCTAssertEqual((entity.model?.materials[0] as? PhysicallyBasedMaterial)?.emissiveIntensity, 0.4)
        XCTAssertEqual(manager.environmentalMaterials.bindingCount, 0)
        try probe.preview(RuntimeMaterialSelector(slot), instanceID: id, manager: manager)
        manager.environmentalMaterials.endSession(); probe.prune(using: manager)
        XCTAssertNil(probe.activeInstanceID)
    }

#endif

    // MARK: - Production environmental emission

    @MainActor
    private func emissionFixture(_ assetID: String, owner: EnvironmentalMaterialController? = nil)
        -> (WorldManager, Model, ModelEntity, [(UUID, ModelEntity)]) {
        let materials = owner ?? EnvironmentalMaterialController(verify: { _, _ in true })
        let manager = WorldManager(environmentalMaterials: materials)
        materials.beginSession()
        let anchor = AnchorEntity(world: .zero), buildRoot = Entity(); buildRoot.name = "build-root"
        anchor.addChild(buildRoot); manager.activate(anchor: anchor, buildRoot: buildRoot)
        let entry = AssetManifestEntry(id: assetID, fileName: assetID + ".usdz", displayName: assetID,
            category: .structures, thumbnailFileName: assetID + ".png", defaultScale: 1, rotationXDegrees: 0,
            placementRole: .structure, gridFootprint: .init(width: 1, depth: 1), snapBehavior: .ground)
        let model = Model(entry: entry, assetURL: URL(fileURLWithPath: "/fixture/" + assetID + ".usdz"))
        var original = PhysicallyBasedMaterial()
        original.emissiveIntensity = 0.4; original.baseColor = .init(tint: .brown)
        original.roughness = .init(floatLiteral: 0.62); original.metallic = .init(floatLiteral: 0.31)
        original.blending = .transparent(opacity: .init(floatLiteral: 0.16)); original.faceCulling = .none
        let count = EnvironmentalMaterialConfiguration.registry.first { $0.assetID == assetID }?.materialCount ?? 5
        let source = ModelEntity(mesh: .generateBox(size: 0.1), materials: Array(repeating: original, count: count))
        model.modelEntity = source
        let copies = (0..<2).map { _ -> (UUID, ModelEntity) in
            let entity = source.clone(recursive: true); buildRoot.addChild(entity)
            let id = UUID(); manager.register(entity, model: model, instanceID: id)
            return (id, entity)
        }
        return (manager, model, source, copies)
    }

    func testEnvironmentalRegistryContainsOnlyFiveVerifiedRootSlotsAndSharedLevels() {
        let registry = EnvironmentalMaterialConfiguration.registry
        XCTAssertEqual(registry.count, 5)
        XCTAssertEqual(Set(registry.map(\.assetID)), ["small_cottage", "campfire", "lighthouse"])
        XCTAssertEqual(registry.filter { $0.assetID == "small_cottage" }.map(\.index), [4])
        XCTAssertEqual(registry.filter { $0.assetID == "campfire" }.map(\.index), [4, 5, 6])
        XCTAssertEqual(registry.filter { $0.assetID == "lighthouse" }.map(\.index), [6])
        for config in registry {
            XCTAssertEqual(config.selector, .root); XCTAssertEqual(config.supportedType, .physicallyBased)
            XCTAssertTrue((0..<config.materialCount).contains(config.index)); XCTAssertEqual(config.sha256.count, 64)
        }
        XCTAssertEqual(SceneTimeOfDay.morning.profile.emission, .morning)
        XCTAssertEqual(SceneTimeOfDay.day.profile.emission, .day)
        XCTAssertEqual(SceneTimeOfDay.evening.profile.emission, .evening)
        XCTAssertEqual(SceneTimeOfDay.night.profile.emission, .night)
        XCTAssertEqual(EnvironmentalEmissionLevels.day.flame, 0.30)
        XCTAssertEqual(EnvironmentalEmissionLevels.day.innerFire, 0.40)
        XCTAssertEqual(EnvironmentalEmissionLevels.day.sparks, 0.20)
        XCTAssertEqual(EnvironmentalEmissionLevels.day.window, 0)
        XCTAssertEqual(EnvironmentalEmissionLevels.evening.searchlight, 0.65)
    }

    @MainActor
    func testEmissionUsesAuthoredBaselineWithoutAccumulationAndPreservesSurfaceProperties() throws {
        for assetID in ["small_cottage", "campfire", "lighthouse"] {
            let (manager, _, source, copies) = emissionFixture(assetID)
            let owner = manager.environmentalMaterials
            let configs = EnvironmentalMaterialConfiguration.registry.filter { $0.assetID == assetID }
            XCTAssertEqual(owner.bindingCount, configs.count * 2)
            for time in SceneTimeOfDay.allCases {
                owner.apply(time.profile.emission)
                for (_, copy) in copies {
                    let model = try XCTUnwrap(copy.model)
                    for config in configs {
                        let material = try XCTUnwrap(model.materials[config.index] as? PhysicallyBasedMaterial)
                        let strength = time.profile.emission.value(for: config.role)
                        let expected: Float = strength == 0 ? 0.4 : (config.response == .authoredPlusBoost ? 0.4 : 0) + config.maximum * strength
                        XCTAssertEqual(material.emissiveIntensity, expected, accuracy: 0.00001)
                        XCTAssertEqual(material.roughness.scale, 0.62); XCTAssertEqual(material.metallic.scale, 0.31)
                        XCTAssertEqual(material.faceCulling, .none)
                        XCTAssertEqual(material.baseColor.tint, .brown)
                        if case .transparent(let opacity) = material.blending { XCTAssertEqual(opacity.scale, 0.16) }
                        else { XCTFail("Original transparency lost") }
                    }
                    for index in model.materials.indices where !configs.contains(where: { $0.index == index }) {
                        XCTAssertEqual((model.materials[index] as? PhysicallyBasedMaterial)?.emissiveIntensity, 0.4)
                    }
                }
            }
            for _ in 0..<20 { owner.apply(.morning); owner.apply(.night) }
            let count = owner.assignmentCount; owner.apply(.night); owner.apply(.night)
            XCTAssertEqual(owner.assignmentCount, count)
            XCTAssertEqual(owner.bindingCount, configs.count * 2)
            XCTAssertEqual((source.model?.materials[configs[0].index] as? PhysicallyBasedMaterial)?.emissiveIntensity, 0.4)
            owner.apply(nil)
            for (_, copy) in copies {
                for config in configs { XCTAssertEqual((copy.model?.materials[config.index] as? PhysicallyBasedMaterial)?.emissiveIntensity, 0.4) }
            }
        }
    }

    @MainActor
    func testEmissionRejectsChangedPackagesLayoutsTypesAndUnsupportedAssets() throws {
        let rejectedOwner = EnvironmentalMaterialController(verify: { _, _ in false })
        let (rejected, _, _, rejectedCopies) = emissionFixture("campfire", owner: rejectedOwner)
        rejected.environmentalMaterials.apply(.night)
        XCTAssertEqual(rejectedOwner.bindingCount, 0)
        XCTAssertEqual(rejectedOwner.rejections.count, 2)
        XCTAssertEqual((rejectedCopies[0].1.model?.materials[4] as? PhysicallyBasedMaterial)?.emissiveIntensity, 0.4)
        let (unsupported, _, _, _) = emissionFixture("rock")
        unsupported.environmentalMaterials.apply(.night); XCTAssertEqual(unsupported.environmentalMaterials.bindingCount, 0)
        let (manager, model, source, copies) = emissionFixture("small_cottage")
        var changed = try XCTUnwrap(copies[0].1.model); changed.materials.append(PhysicallyBasedMaterial())
        copies[0].1.model = changed
        var wrongType = try XCTUnwrap(copies[1].1.model); wrongType.materials[4] = SimpleMaterial()
        copies[1].1.model = wrongType
        manager.environmentalMaterials.apply(.night)
        XCTAssertEqual(manager.environmentalMaterials.bindingCount, 0)
        XCTAssertEqual(manager.environmentalMaterials.rejections.count, 2)
        XCTAssertTrue(copies[1].1.model?.materials[4] is SimpleMaterial)
        let missing = source.clone(recursive: true); missing.components.remove(ModelComponent.self)
        try XCTUnwrap(manager.buildRoot).addChild(missing); let id = UUID(); manager.register(missing, model: model, instanceID: id)
        XCTAssertNotNil(manager.environmentalMaterials.rejections[id])
    }

    @MainActor
    func testLightingOwnerDrivesAutoManualEmissionAndSessionReset() throws {
        var now = lightingDate(hour: 7)
        let calendar = lightingCalendar()
        let lighting = SceneLightingController(now: { now }, calendar: { calendar })
        let (manager, _, _, copies) = emissionFixture("small_cottage")
        let owner = manager.environmentalMaterials
        lighting.beginSession(); lighting.bindMaterials(to: owner)
        XCTAssertNil(owner.levels)
        lighting.apply(.manual(.night)); XCTAssertEqual(owner.levels, .night)
        now = lightingDate(hour: 12); lighting.refreshFromClock(); XCTAssertEqual(owner.levels, .night)
        lighting.apply(.automatic); XCTAssertEqual(owner.levels, .day)
        now = lightingDate(hour: 6); lighting.refreshFromClock()
        XCTAssertEqual(try XCTUnwrap(owner.levels).window, 0.575, accuracy: 0.000001)
        now = lightingDate(hour: 23, minute: 59, second: 59); lighting.refreshFromClock()
        let before = owner.levels
        now = lightingDate(hour: 0); lighting.refreshFromClock(); XCTAssertEqual(owner.levels, before)
        lighting.endSession(); XCTAssertEqual(owner.bindingCount, 0); XCTAssertNil(owner.levels)
        XCTAssertFalse(lighting.isObservingClock)
        XCTAssertEqual((copies[0].1.model?.materials[4] as? PhysicallyBasedMaterial)?.emissiveIntensity, 0.4)
    }

    @MainActor
    func testEmissionPlacementRestoreReusedIDsEditingPersistenceAndCleanup() throws {
        let (manager, model, source, copies) = emissionFixture("campfire")
        let owner = manager.environmentalMaterials; owner.apply(.night)
        let (id, original) = copies[0]
        XCTAssertTrue(manager.select(instanceID: id))
        original.transform.rotation = simd_quatf(angle: 0.4, axis: [0, 1, 0]); original.scale *= 1.2
        XCTAssertTrue(manager.adjustSelectedHeight(.raise)); XCTAssertTrue(manager.adjustSelectedHeight(.raise))
        XCTAssertTrue(manager.undoSelectedHeightAdjustment()); XCTAssertTrue(manager.resetSelectedHeight())
        let transform = original.transform.matrix
        let before = try XCTUnwrap(ScenePersistenceHelper.makeWorld(from: manager))
        owner.apply(.day); owner.apply(.evening); owner.apply(nil); owner.apply(.night)
        let after = try XCTUnwrap(ScenePersistenceHelper.makeWorld(from: manager))
        XCTAssertEqual(try JSONEncoder().encode(before.placedAssets), try JSONEncoder().encode(after.placedAssets))
        XCTAssertEqual(original.transform.matrix, transform)
        let saved = try XCTUnwrap(before.placedAssets.first { $0.id == id })
        manager.resetActiveWorld(); XCTAssertEqual(owner.bindingCount, 0); XCTAssertEqual(owner.levels, .night)
        XCTAssertEqual((original.model?.materials[4] as? PhysicallyBasedMaterial)?.emissiveIntensity, 0.4)
        let anchor = AnchorEntity(world: SIMD3<Float>(1, 0, 2)), root = Entity(); anchor.addChild(root)
        manager.activate(anchor: anchor, buildRoot: root)
        let restored = source.clone(recursive: true); root.addChild(restored)
        XCTAssertTrue(SavedPlacedAssetRestorer.apply(saved, to: restored, under: root))
        manager.register(restored, model: model, instanceID: id)
        XCTAssertEqual((restored.model?.materials[4] as? PhysicallyBasedMaterial)?.emissiveIntensity, 2)
        XCTAssertEqual(restored.transform.matrix, transform)
        XCTAssertEqual(owner.bindingCount, 3)
        manager.register(restored, model: model, instanceID: id); XCTAssertEqual(owner.bindingCount, 3)
        let replacement = source.clone(recursive: true); root.addChild(replacement)
        manager.register(replacement, model: model, instanceID: id)
        XCTAssertEqual((restored.model?.materials[4] as? PhysicallyBasedMaterial)?.emissiveIntensity, 0.4)
        XCTAssertEqual((replacement.model?.materials[4] as? PhysicallyBasedMaterial)?.emissiveIntensity, 2)
        manager.remove(entity: replacement); XCTAssertEqual(owner.bindingCount, 0)
        XCTAssertEqual((replacement.model?.materials[4] as? PhysicallyBasedMaterial)?.emissiveIntensity, 0.4)
    }

    @MainActor
    func testEmissionDoesNotChangePausedHandlesAndNewObjectsInheritProfile() throws {
        let (manager, model, source, copies) = emissionFixture("campfire")
        let (id, entity) = copies[0]
        let animation = FromToByAnimation<Transform>(from: .identity, to: Transform(translation: [0.1, 0, 0]), duration: 2, bindTarget: .transform)
        let clip = try AnimationResource.generate(with: animation)
        XCTAssertTrue(manager.startAnimations(on: entity, animations: [clip]))
        XCTAssertTrue(manager.setAnimationPaused(true, instanceID: id)); manager.setSceneAnimationsPaused(true)
        let handle = try XCTUnwrap(manager.animationControllers[id]?.first); handle.time = 0.7
        for levels in [EnvironmentalEmissionLevels.day, .morning, .evening, .night] {
            manager.environmentalMaterials.apply(levels)
            XCTAssertTrue(handle.isPaused); XCTAssertTrue(manager.animationControllers[id]?.first === handle)
            XCTAssertEqual(handle.time, 0.7, accuracy: 0.00001)
            XCTAssertTrue(manager.sceneAnimationsPaused)
        }
        let new = source.clone(recursive: true); try XCTUnwrap(manager.buildRoot).addChild(new)
        let newID = UUID(); manager.register(new, model: model, instanceID: newID)
        XCTAssertTrue(manager.startAnimations(on: new, animations: [clip]))
        XCTAssertTrue(try XCTUnwrap(manager.animationControllers[newID]?.first).isPaused)
        XCTAssertEqual((new.model?.materials[4] as? PhysicallyBasedMaterial)?.emissiveIntensity, 2)
    }

#if DEBUG
    @MainActor
    func testDebugPreviewAndProductionEmissionShareOneAuthoredBaseline() throws {
        for assetID in ["small_cottage", "campfire", "lighthouse"] {
            let (manager, _, source, copies) = emissionFixture(assetID)
            let (id, entity) = copies[0]
            let owner = manager.environmentalMaterials; owner.apply(.night)
            let index = try XCTUnwrap(EnvironmentalMaterialConfiguration.registry.first { $0.assetID == assetID }).index
            let slot = try XCTUnwrap(RuntimeMaterialDiagnostics.slots(in: entity).first { $0.entityPath.isEmpty && $0.index == index })
            let probe = RuntimeMaterialProbe(); try probe.preview(RuntimeMaterialSelector(slot), instanceID: id, manager: manager)
            owner.apply(.morning)
            XCTAssertEqual((entity.model?.materials[index] as? PhysicallyBasedMaterial)?.emissiveIntensity, 2)
            probe.reset()
            let config = try XCTUnwrap(EnvironmentalMaterialConfiguration.registry.first { $0.assetID == assetID })
            let morning = (config.response == .authoredPlusBoost ? Float(0.4) : 0) + config.maximum * EnvironmentalEmissionLevels.morning.value(for: config.role)
            XCTAssertEqual(try XCTUnwrap(entity.model?.materials[index] as? PhysicallyBasedMaterial).emissiveIntensity, morning, accuracy: 0.00001)
            XCTAssertEqual((source.model?.materials[index] as? PhysicallyBasedMaterial)?.emissiveIntensity, 0.4)
            try probe.preview(RuntimeMaterialSelector(slot), instanceID: id, manager: manager)
            owner.apply(nil); probe.prune(using: manager)
            XCTAssertNil(probe.activeInstanceID)
            XCTAssertEqual((entity.model?.materials[index] as? PhysicallyBasedMaterial)?.emissiveIntensity, 0.4)
            XCTAssertEqual(owner.bindingCount, EnvironmentalMaterialConfiguration.registry.filter { $0.assetID == assetID }.count * 2)
        }
    }
#endif

    @MainActor
    func testShippedVerifiedEmissionContractsThroughProductionLoadPlaceAndRestore() async throws {
        for assetID in ["small_cottage", "campfire", "lighthouse"] {
            let entry = try XCTUnwrap(try manifest().first { $0.id == assetID })
            let model = Model(entry: entry, assetURL: root.appendingPathComponent("App Ready USDZ/\(entry.fileName)"))
            let loaded = expectation(description: "Production emission load \(assetID)")
            model.asyncLoadModelEntity { ok, error in XCTAssertTrue(ok, String(describing: error)); loaded.fulfill() }
            await fulfillment(of: [loaded], timeout: 30)
            let source = try XCTUnwrap(model.modelEntity), sourceComponent = try XCTUnwrap(model.modelEntity?.model)
            let configs = EnvironmentalMaterialConfiguration.registry.filter { $0.assetID == assetID }
            guard let contract = configs.first, sourceComponent.materials.count == contract.materialCount else {
                XCTFail("Shipped root material layout changed for \(assetID)"); continue
            }
            let original = try configs.map { try XCTUnwrap(sourceComponent.materials[$0.index] as? PhysicallyBasedMaterial) }
            let manager = WorldManager(), lighting = SceneLightingController()
            let anchor = AnchorEntity(world: .zero), buildRoot = Entity(); anchor.addChild(buildRoot)
            manager.activate(anchor: anchor, buildRoot: buildRoot)
            lighting.beginSession(); lighting.bindMaterials(to: manager.environmentalMaterials); lighting.apply(.manual(.night))
            let placed = try XCTUnwrap(model.makePlacementEntity(using: .identity)); buildRoot.addChild(placed)
            let id = UUID(); manager.register(placed, model: model, instanceID: id)
            XCTAssertNil(manager.environmentalMaterials.rejections[id])
            XCTAssertEqual(manager.environmentalMaterials.bindingCount, configs.count)
            for (config, baseline) in zip(configs, original) {
                let result = try XCTUnwrap(placed.model?.materials[config.index] as? PhysicallyBasedMaterial)
                XCTAssertEqual(result.emissiveIntensity, config.response == .authoredPlusBoost ? baseline.emissiveIntensity + config.maximum : config.maximum, accuracy: 0.0001)
            }
            let saved = try XCTUnwrap(ScenePersistenceHelper.makeWorld(from: manager)?.placedAssets.first)
            manager.resetActiveWorld()
            let nextAnchor = AnchorEntity(world: SIMD3<Float>(1, 0, 2)), nextRoot = Entity(); nextAnchor.addChild(nextRoot)
            manager.activate(anchor: nextAnchor, buildRoot: nextRoot)
            let restored = source.clone(recursive: true); nextRoot.addChild(restored)
            XCTAssertTrue(SavedPlacedAssetRestorer.apply(saved, to: restored, under: nextRoot))
            manager.register(restored, model: model, instanceID: saved.id)
            XCTAssertNil(manager.environmentalMaterials.rejections[saved.id])
            XCTAssertEqual(manager.environmentalMaterials.bindingCount, configs.count)
            XCTAssertEqual(restored.transform.matrix, placed.transform.matrix)
            lighting.reset()
            for (config, baseline) in zip(configs, original) {
                XCTAssertEqual((restored.model?.materials[config.index] as? PhysicallyBasedMaterial)?.emissiveIntensity, baseline.emissiveIntensity)
                XCTAssertEqual((source.model?.materials[config.index] as? PhysicallyBasedMaterial)?.emissiveIntensity, baseline.emissiveIntensity)
            }
            lighting.endSession(); XCTAssertEqual(manager.environmentalMaterials.bindingCount, 0)
        }
    }

    @MainActor
    func testEmissionRejectsLateRegistrationAfterSessionTeardown() throws {
        let (manager, model, source, copies) = emissionFixture("campfire")
        let owner = manager.environmentalMaterials
        owner.apply(.night); owner.endSession()
        XCTAssertEqual(owner.bindingCount, 0)
        XCTAssertNil(owner.levels)
        let late = source.clone(recursive: true); try XCTUnwrap(manager.buildRoot).addChild(late)
        manager.register(late, model: model)
        owner.apply(.night)
        XCTAssertEqual(owner.bindingCount, 0)
        XCTAssertNil(owner.levels)
        XCTAssertEqual((late.model?.materials[4] as? PhysicallyBasedMaterial)?.emissiveIntensity, 0.4)
        XCTAssertEqual((copies[0].1.model?.materials[4] as? PhysicallyBasedMaterial)?.emissiveIntensity, 0.4)
    }

#if DEBUG
    @MainActor
    private func architectureFixture(_ assetID: String, count: Int = 10, owner: EnvironmentalMaterialController = EnvironmentalMaterialController(verify: { _, _ in true })) throws
        -> (WorldManager, Model, ModelEntity, UUID, ModelEntity) {
        let manager = WorldManager(environmentalMaterials: owner), anchor = AnchorEntity(world: .zero), buildRoot = Entity()
        anchor.addChild(buildRoot); manager.activate(anchor: anchor, buildRoot: buildRoot); owner.beginSession()
        let entry = try XCTUnwrap(try manifest().first { $0.id == assetID })
        let model = Model(entry: entry, assetURL: URL(fileURLWithPath: "/fixture/" + entry.fileName))
        var baseline = PhysicallyBasedMaterial(); baseline.emissiveIntensity = 0.4
        baseline.baseColor = .init(tint: .brown); baseline.roughness = .init(floatLiteral: 0.62)
        baseline.metallic = .init(floatLiteral: 0.31); baseline.blending = .transparent(opacity: .init(floatLiteral: 0.16))
        let source = ModelEntity(mesh: .generateBox(size: 0.1), materials: Array(repeating: baseline, count: count))
        model.modelEntity = source
        let placed = source.clone(recursive: true); buildRoot.addChild(placed)
        let id = UUID(); manager.register(placed, model: model, instanceID: id)
        return (manager, model, source, id, placed)
    }

    func testArchitecturalContractsAreExactlyNineDebugProposalsWithExactPackageHashes() throws {
        let expected = ["log_cabin":5, "beach_hut":5, "fishing_shack":5, "windmill":5, "dock":3,
                        "lighthouse":2, "watch_tower":4, "fishing_boat":5, "pirate_ship":6]
        let candidates = EnvironmentalMaterialConfiguration.architecturalCandidates
        XCTAssertEqual(candidates.count, 9)
        XCTAssertEqual(Dictionary(uniqueKeysWithValues: candidates.map { ($0.assetID, $0.index) }), expected)
        for candidate in candidates {
            XCTAssertEqual(candidate.approval, .proposed)
            let config = candidate.configuration(observedCount: 23) // Arbitrary observed fixture layout, not USD mesh count.
            XCTAssertEqual(config.approval, .proposed); XCTAssertEqual(config.materialCount, 23)
            XCTAssertEqual(config.role, .window)
            XCTAssertEqual(config.maximum, candidate.lantern ? 2 : 1.8)
            if case .fixed(let rgb) = config.colour {
                XCTAssertEqual(rgb, candidate.lantern ? SIMD3<Float>(1, 0.72, 0.36) : SIMD3<Float>(1, 0.82, 0.55))
            } else { XCTFail("Expected explicit architectural colour") }
            let entry = try XCTUnwrap(try manifest().first { $0.id == candidate.assetID })
            XCTAssertEqual(entry.fileName, candidate.filename)
            let service = EnvironmentalMaterialController()
            // Real hash is checked by the service in the shipped-load test below; compare exact pinned document identities here.
            let report = try String(contentsOf: root.appendingPathComponent("Docs/ArchitecturalIllumination.md"), encoding: .utf8)
            XCTAssertTrue(report.contains(candidate.sha256)); XCTAssertEqual(candidate.sha256.count, 64)
            XCTAssertFalse(service.isSessionActive)
        }
        XCTAssertEqual(EnvironmentalMaterialConfiguration.registry.count, 5)
        XCTAssertTrue(EnvironmentalMaterialConfiguration.registry.allSatisfy { $0.approval == .verifiedProduction })
    }

    @MainActor
    func testArchitecturalProfilesRestoreWithoutAccumulationAndPreserveTemplateAndSurface() throws {
        for assetID in ["log_cabin", "dock", "watch_tower", "pirate_ship"] {
            let (manager, model, source, id, placed) = try architectureFixture(assetID)
            let owner = manager.environmentalMaterials
            let candidate = try XCTUnwrap(EnvironmentalMaterialConfiguration.architecturalCandidates.first { $0.assetID == assetID })
            let index = candidate.index
            owner.apply(.night); XCTAssertEqual(owner.bindingCount, 0)
            owner.setArchitecturalPreview(true)
            XCTAssertEqual(owner.architecturalObservations[id]?.materialCount, 10)
            XCTAssertEqual(owner.architecturalObservations[id]?.packageMatched, true)
            XCTAssertEqual(owner.architecturalObservations[id]?.status, "pending")
            let sibling = source.clone(recursive: true); try XCTUnwrap(manager.buildRoot).addChild(sibling)
            for _ in 0..<3 {
                for levels in [EnvironmentalEmissionLevels.morning, .day, .evening, .night] {
                    owner.apply(levels)
                    let material = try XCTUnwrap(placed.model?.materials[index] as? PhysicallyBasedMaterial)
                    let strength = levels.window, maximum: Float = candidate.lantern ? 2 : 1.8
                    XCTAssertEqual(material.emissiveIntensity, strength > 0 ? strength * maximum : 0.4, accuracy: 0.00001)
                    XCTAssertEqual(material.roughness.scale, 0.62); XCTAssertEqual(material.metallic.scale, 0.31)
                    XCTAssertEqual(material.baseColor.tint, .brown)
                    if case .transparent(let opacity) = material.blending { XCTAssertEqual(opacity.scale, 0.16) }
                    else { XCTFail("Transparency changed") }
                    for other in [source, sibling] {
                        XCTAssertEqual((other.model?.materials[index] as? PhysicallyBasedMaterial)?.emissiveIntensity, 0.4)
                    }
                }
            }
            let assignments = owner.assignmentCount; owner.apply(.night); XCTAssertEqual(owner.assignmentCount, assignments)
            let newID = UUID(); manager.register(sibling, model: model, instanceID: newID)
            XCTAssertEqual((sibling.model?.materials[index] as? PhysicallyBasedMaterial)?.emissiveIntensity, candidate.lantern ? 2 : 1.8)
            owner.setArchitecturalPreview(false)
            XCTAssertEqual(owner.bindingCount, 0)
            for entity in [placed, sibling] { XCTAssertEqual((entity.model?.materials[index] as? PhysicallyBasedMaterial)?.emissiveIntensity, 0.4) }
            owner.setArchitecturalPreview(true); owner.apply(nil)
            XCTAssertEqual((placed.model?.materials[index] as? PhysicallyBasedMaterial)?.emissiveIntensity, 0.4)
        }
    }

    @MainActor
    func testArchitecturalValidationFailsClosedWithoutFallbackAndReportsActualLayout() throws {
        let badPackage = EnvironmentalMaterialController(verify: { _, _ in false })
        let (badManager, _, _, badID, badPlaced) = try architectureFixture("log_cabin", owner: badPackage)
        badPackage.setArchitecturalPreview(true)
        XCTAssertEqual(badPackage.architecturalObservations[badID]?.reason, "Package identity mismatch")
        XCTAssertEqual(badPackage.bindingCount, 0)
        XCTAssertTrue(badManager.entity(for: badID) === badPlaced)
        for failure in ["index", "renderer", "type", "layout"] {
            let (manager, _, _, id, placed) = try architectureFixture("log_cabin", count: failure == "index" ? 5 : 10)
            let owner = manager.environmentalMaterials
            if failure == "renderer" { placed.components.remove(ModelComponent.self) }
            if failure == "type" { var model = try XCTUnwrap(placed.model); model.materials[5] = SimpleMaterial(); placed.model = model }
            owner.apply(.night); owner.setArchitecturalPreview(true)
            if failure == "layout" {
                var model = try XCTUnwrap(placed.model); model.materials.append(PhysicallyBasedMaterial()); placed.model = model
                owner.apply(.morning)
            }
            XCTAssertEqual(owner.architecturalObservations[id]?.status, "rejected", failure)
            XCTAssertEqual(owner.bindingCount, 0, failure)
            if let model = placed.model {
                for index in model.materials.indices where index != 5 {
                    if let material = model.materials[index] as? PhysicallyBasedMaterial, index < 10 {
                        XCTAssertEqual(material.emissiveIntensity, 0.4)
                    }
                }
            }
        }
    }

    @MainActor
    func testArchitecturalLighthousePreviewAndInspectorKeepProductionBeamIndependent() throws {
        let (manager, _, source, id, placed) = try architectureFixture("lighthouse", count: 7)
        let owner = manager.environmentalMaterials; owner.apply(.night)
        owner.setArchitecturalPreview(true)
        XCTAssertEqual((placed.model?.materials[2] as? PhysicallyBasedMaterial)?.emissiveIntensity, 1.8)
        XCTAssertEqual((placed.model?.materials[6] as? PhysicallyBasedMaterial)?.emissiveIntensity, 1.9)
        let slot = try XCTUnwrap(RuntimeMaterialDiagnostics.slots(in: placed).first { $0.index == 2 })
        let probe = RuntimeMaterialProbe(); try probe.preview(RuntimeMaterialSelector(slot), instanceID: id, manager: manager)
        owner.apply(.morning)
        XCTAssertEqual((placed.model?.materials[2] as? PhysicallyBasedMaterial)?.emissiveIntensity, 2)
        probe.reset()
        XCTAssertEqual(try XCTUnwrap(placed.model?.materials[2] as? PhysicallyBasedMaterial).emissiveIntensity, 0.27, accuracy: 0.00001)
        owner.setArchitecturalPreview(false)
        XCTAssertEqual((placed.model?.materials[2] as? PhysicallyBasedMaterial)?.emissiveIntensity, 0.4)
        XCTAssertEqual(try XCTUnwrap(placed.model?.materials[6] as? PhysicallyBasedMaterial).emissiveIntensity, 0.625, accuracy: 0.00001)
        XCTAssertEqual((source.model?.materials[6] as? PhysicallyBasedMaterial)?.emissiveIntensity, 0.4)
        XCTAssertEqual(owner.bindingCount, 1)
        // Enabling while a magenta inspector owns the slot must not capture magenta as baseline.
        try probe.preview(RuntimeMaterialSelector(slot), instanceID: id, manager: manager)
        owner.setArchitecturalPreview(true); probe.reset(); owner.apply(nil)
        XCTAssertEqual((placed.model?.materials[2] as? PhysicallyBasedMaterial)?.emissiveIntensity, 0.4)
    }

    @MainActor
    func testArchitecturalRejectionRestoreUUIDReusePauseAndSessionCleanup() throws {
        let (manager, model, source, id, placed) = try architectureFixture("windmill")
        let owner = manager.environmentalMaterials
        let lighting = SceneLightingController(); lighting.beginSession(); lighting.bindMaterials(to: owner)
        lighting.apply(.manual(.night)); lighting.setArchitecturalPreview(true)
        placed.position = [0.1, 0.2, 0.3]
        let animation = FromToByAnimation<Transform>(from: .identity, to: Transform(translation: [0.1, 0, 0]), duration: 2, bindTarget: .transform)
        let clip = try AnimationResource.generate(with: animation)
        XCTAssertTrue(manager.startAnimations(on: placed, animations: [clip]))
        manager.setAnimationPaused(true, instanceID: id); manager.setSceneAnimationsPaused(true)
        let handle = try XCTUnwrap(manager.animationControllers[id]?.first); handle.time = 0.7
        for profile in [SceneTimeOfDay.day, .evening, .night] {
            lighting.apply(.manual(profile)); XCTAssertTrue(handle.isPaused)
            XCTAssertTrue(manager.animationControllers[id]?.first === handle); XCTAssertEqual(handle.time, 0.7, accuracy: 0.00001)
        }
        let saved = try XCTUnwrap(ScenePersistenceHelper.makeWorld(from: manager)?.placedAssets.first)
        owner.removeAll() // Same clear semantics: active preview/mode retained, metadata and baselines released.
        XCTAssertTrue(owner.architecturalPreviewEnabled); XCTAssertEqual(owner.bindingCount, 0)
        let restored = source.clone(recursive: true); try XCTUnwrap(manager.buildRoot).addChild(restored)
        XCTAssertTrue(SavedPlacedAssetRestorer.apply(saved, to: restored, under: try XCTUnwrap(manager.buildRoot)))
        manager.register(restored, model: model, instanceID: saved.id)
        XCTAssertEqual(restored.transform.matrix, placed.transform.matrix)
        XCTAssertEqual((restored.model?.materials[5] as? PhysicallyBasedMaterial)?.emissiveIntensity, 1.8)
        XCTAssertTrue(manager.startAnimations(on: restored, animations: [clip]))
        XCTAssertTrue(try XCTUnwrap(manager.animationControllers[id]?.first).isPaused)
        owner.rejectArchitectural(id)
        XCTAssertEqual(owner.architecturalObservations[id]?.status, "rejected")
        owner.setArchitecturalPreview(false); owner.setArchitecturalPreview(true)
        XCTAssertEqual((restored.model?.materials[5] as? PhysicallyBasedMaterial)?.emissiveIntensity, 0.4)
        owner.remove(id); XCTAssertNil(owner.architecturalObservations[id])
        lighting.endSession()
        XCTAssertFalse(lighting.architecturalPreviewEnabled); XCTAssertFalse(owner.architecturalPreviewEnabled)
        XCTAssertTrue(owner.architecturalObservations.isEmpty); XCTAssertEqual(owner.bindingCount, 0)
    }

    @MainActor
    func testShippedArchitecturalCandidatesThroughProductionLoadPlaceRestoreAndRealPackageGate() async throws {
        for candidate in EnvironmentalMaterialConfiguration.architecturalCandidates {
            let entry = try XCTUnwrap(try manifest().first { $0.id == candidate.assetID })
            let model = Model(entry: entry, assetURL: root.appendingPathComponent("App Ready USDZ/\(entry.fileName)"))
            let loaded = expectation(description: candidate.assetID)
            model.asyncLoadModelEntity { ok, error in XCTAssertTrue(ok, String(describing: error)); loaded.fulfill() }
            await fulfillment(of: [loaded], timeout: 30)
            let source = try XCTUnwrap(model.modelEntity)
            let manager = WorldManager(), anchor = AnchorEntity(world: .zero), buildRoot = Entity()
            anchor.addChild(buildRoot); manager.activate(anchor: anchor, buildRoot: buildRoot)
            let owner = manager.environmentalMaterials; owner.beginSession(); owner.apply(.night); owner.setArchitecturalPreview(true)
            let placed = try XCTUnwrap(model.makePlacementEntity(using: .identity)); buildRoot.addChild(placed)
            let id = UUID(); manager.register(placed, model: model, instanceID: id)
            let observation = try XCTUnwrap(owner.architecturalObservations[id])
            XCTAssertTrue(observation.packageMatched, candidate.assetID)
            // Fail for runtime layout drift; this is an import gate, not semantic visual approval.
            XCTAssertEqual(observation.status, "pending", "\(candidate.assetID): \(String(describing: observation.reason))")
            XCTAssertEqual(observation.materialCount, placed.model?.materials.count)
            XCTAssertTrue(observation.automaticPreviewApplied)
            let saved = try XCTUnwrap(ScenePersistenceHelper.makeWorld(from: manager)?.placedAssets.first)
            owner.removeAll()
            let restored = source.clone(recursive: true); buildRoot.addChild(restored)
            XCTAssertTrue(SavedPlacedAssetRestorer.apply(saved, to: restored, under: buildRoot))
            manager.register(restored, model: model, instanceID: saved.id)
            XCTAssertEqual(restored.transform.matrix, placed.transform.matrix)
            XCTAssertEqual(owner.architecturalObservations[id]?.automaticPreviewApplied, true)
            owner.endSession()
        }
    }

    @MainActor
    func testArchitecturalUUIDReuseAndDetachedInstanceDoNotKeepOldBaseline() throws {
        let (manager, model, source, id, old) = try architectureFixture("log_cabin")
        let owner = manager.environmentalMaterials; owner.apply(.night); owner.setArchitecturalPreview(true)
        let replacement = source.clone(recursive: true)
        var component = try XCTUnwrap(replacement.model)
        var different = try XCTUnwrap(component.materials[5] as? PhysicallyBasedMaterial)
        different.emissiveIntensity = 0.8; component.materials[5] = different; replacement.model = component
        try XCTUnwrap(manager.buildRoot).addChild(replacement)
        manager.register(replacement, model: model, instanceID: id)
        XCTAssertEqual((old.model?.materials[5] as? PhysicallyBasedMaterial)?.emissiveIntensity, 0.4)
        owner.setArchitecturalPreview(false)
        XCTAssertEqual((replacement.model?.materials[5] as? PhysicallyBasedMaterial)?.emissiveIntensity, 0.8)
        owner.setArchitecturalPreview(true)
        replacement.removeFromParent(); owner.apply(.morning)
        XCTAssertEqual(owner.bindingCount, 0); XCTAssertNil(owner.architecturalObservations[id])
        owner.setArchitecturalPreview(false); owner.setArchitecturalPreview(true)
        XCTAssertEqual(owner.bindingCount, 0)
    }

    func testNaturalCandidateContractsAreExactlySevenAndNeverProduction() throws {
        let expected = ["boiling_magical_springs":2, "swampy_green_bubbling_water":1, "jellyfish":2,
                        "large_mushroom":3, "mushrooms":1, "coral":1, "volcano_island":2]
        let candidates = EnvironmentalMaterialConfiguration.naturalCandidates
        XCTAssertEqual(Dictionary(uniqueKeysWithValues: candidates.map { ($0.assetID, $0.index) }), expected)
        XCTAssertEqual(EnvironmentalMaterialConfiguration.debugCandidates.count, 16)
        XCTAssertEqual(EnvironmentalMaterialConfiguration.architecturalCandidates.count, 9)
        XCTAssertEqual(EnvironmentalMaterialConfiguration.registry.count, 5)
        for candidate in candidates {
            XCTAssertEqual(candidate.approval, .proposed); XCTAssertTrue(candidate.isNatural)
            XCTAssertFalse(EnvironmentalMaterialConfiguration.registry.contains { $0.assetID == candidate.assetID })
            let entry = try XCTUnwrap(try manifest().first { $0.id == candidate.assetID })
            XCTAssertEqual(entry.fileName, candidate.filename)
            let config = candidate.configuration(observedCount: 19)
            XCTAssertEqual(config.materialCount, 19); XCTAssertEqual(config.approval, .proposed)
            if case .baseColour = config.colour {} else { XCTFail("Use authored base tint for natural emission") }
        }
    }

    @MainActor
    func testNaturalProfilesUseSharedClockInterpolationAndRemainContinuousAtMidnight() throws {
        let periods: [(EnvironmentalEmissionLevels, [Float])] = [
            (.morning, [0.2, 0.1, 0.1, 0.1, 0.7]), (.day, [0.1, 0, 0, 0, 0.6]),
            (.evening, [0.55, 0.45, 0.5, 0.4, 0.85]), (.night, [1, 1, 1, 0.8, 1])]
        let roles: [EnvironmentalMaterialRole] = [.magicalWater, .bioluminescence, .magicalMushroom, .fluorescentCoral, .lava]
        for (levels, expected) in periods {
            XCTAssertEqual(roles.map { levels.value(for: $0) }, expected)
        }
        let mixed = EnvironmentalEmissionLevels.day.interpolated(to: .night, fraction: 0.5)
        XCTAssertEqual(mixed.value(for: .magicalWater), 0.55, accuracy: 0.00001)
        XCTAssertEqual(mixed.window, 0.5)
        let calendar = lightingCalendar()
        let before = SceneLightingProfile.automatic(at: lightingDate(hour: 23, minute: 59), calendar: calendar)
        let after = SceneLightingProfile.automatic(at: lightingDate(hour: 0, minute: 1), calendar: calendar)
        for role in roles { XCTAssertEqual(before.emission.value(for: role), after.emission.value(for: role), accuracy: 0.01) }
        var now = lightingDate(hour: 7)
        let lighting = SceneLightingController(now: { now }, calendar: { calendar })
        lighting.beginSession(); lighting.apply(.manual(.evening))
        let held = lighting.resolvedProfile?.emission
        now = lightingDate(hour: 12); lighting.refreshFromClock()
        XCTAssertEqual(lighting.resolvedProfile?.emission, held)
        lighting.apply(.automatic)
        XCTAssertEqual(lighting.resolvedProfile?.emission, SceneLightingProfile.automatic(at: now, calendar: calendar).emission)
        lighting.endSession()
    }

    @MainActor
    func testNaturalPreviewPreservesPropertiesAndInspectorPrecedenceForAllSeven() throws {
        for candidate in EnvironmentalMaterialConfiguration.naturalCandidates {
            let (manager, _, source, id, placed) = try architectureFixture(candidate.assetID)
            let owner = manager.environmentalMaterials, index = candidate.index
            owner.apply(.night); owner.setNaturalPreview(true)
            let slot = try XCTUnwrap(RuntimeMaterialDiagnostics.slots(in: placed).first { $0.index == index })
            let probe = RuntimeMaterialProbe()
            try probe.preview(RuntimeMaterialSelector(slot), instanceID: id, manager: manager)
            owner.apply(.evening)
            XCTAssertEqual((placed.model?.materials[index] as? PhysicallyBasedMaterial)?.emissiveIntensity, 2)
            probe.reset()
            for _ in 0..<3 {
                for levels in [EnvironmentalEmissionLevels.morning, .day, .evening, .night] {
                    owner.apply(levels)
                    let material = try XCTUnwrap(placed.model?.materials[index] as? PhysicallyBasedMaterial)
                    let strength = levels.value(for: try XCTUnwrap(candidate.naturalRole))
                    XCTAssertEqual(material.emissiveIntensity, strength > 0 ? strength * (candidate.maximumOverride ?? 0) : 0.4, accuracy: 0.00001)
                    XCTAssertEqual(material.baseColor.tint, .brown); XCTAssertEqual(material.roughness.scale, 0.62)
                    XCTAssertEqual(material.metallic.scale, 0.31)
                    if case .transparent(let opacity) = material.blending { XCTAssertEqual(opacity.scale, 0.16) }
                    else { XCTFail("Transparency lost") }
                    XCTAssertEqual((source.model?.materials[index] as? PhysicallyBasedMaterial)?.emissiveIntensity, 0.4)
                }
            }
            let assignments = owner.assignmentCount; owner.apply(.night); XCTAssertEqual(owner.assignmentCount, assignments)
            XCTAssertEqual(owner.architecturalObservations[id]?.batch, "natural")
            XCTAssertEqual(try JSONDecoder().decode([ArchitecturalMaterialObservation].self, from: Data(owner.naturalReport().utf8)).count, 1)
            XCTAssertEqual(try JSONDecoder().decode([ArchitecturalMaterialObservation].self, from: Data(owner.architecturalReport().utf8)).count, 0)
            owner.apply(nil); XCTAssertEqual((placed.model?.materials[index] as? PhysicallyBasedMaterial)?.emissiveIntensity, 0.4)
            owner.apply(.night); owner.setNaturalPreview(false)
            XCTAssertEqual((placed.model?.materials[index] as? PhysicallyBasedMaterial)?.emissiveIntensity, 0.4)
            XCTAssertEqual(owner.bindingCount, 0)
        }
    }

    @MainActor
    func testNaturalAndArchitecturalTogglesAndRejectionsAreIndependent() throws {
        let (manager, _, source, _, cabin) = try architectureFixture("log_cabin")
        let owner = manager.environmentalMaterials
        let entry = try XCTUnwrap(try manifest().first { $0.id == "jellyfish" })
        let model = Model(entry: entry, assetURL: URL(fileURLWithPath: "/fixture/" + entry.fileName))
        model.modelEntity = source
        let jelly = source.clone(recursive: true); try XCTUnwrap(manager.buildRoot).addChild(jelly)
        let id = UUID(); manager.register(jelly, model: model, instanceID: id)
        owner.apply(.night); owner.setArchitecturalPreview(true); owner.setNaturalPreview(true)
        XCTAssertEqual((cabin.model?.materials[5] as? PhysicallyBasedMaterial)?.emissiveIntensity, 1.8)
        XCTAssertEqual((jelly.model?.materials[2] as? PhysicallyBasedMaterial)?.emissiveIntensity, 0.8)
        owner.setArchitecturalPreview(false)
        XCTAssertEqual((jelly.model?.materials[2] as? PhysicallyBasedMaterial)?.emissiveIntensity, 0.8)
        owner.setArchitecturalPreview(true); owner.setNaturalPreview(false)
        XCTAssertEqual((cabin.model?.materials[5] as? PhysicallyBasedMaterial)?.emissiveIntensity, 1.8)
        owner.setNaturalPreview(true); owner.rejectArchitectural(id)
        XCTAssertEqual((jelly.model?.materials[2] as? PhysicallyBasedMaterial)?.emissiveIntensity, 0.4)
        XCTAssertEqual((cabin.model?.materials[5] as? PhysicallyBasedMaterial)?.emissiveIntensity, 1.8)
        owner.removeAll(); XCTAssertTrue(owner.naturalPreviewEnabled); XCTAssertTrue(owner.architecturalPreviewEnabled)
        owner.endSession(); XCTAssertFalse(owner.naturalPreviewEnabled); XCTAssertFalse(owner.architecturalPreviewEnabled)
    }

    @MainActor
    func testNaturalCandidatesRejectPackagesAndMissingIndicesWithoutTryingAlternates() throws {
        for candidate in EnvironmentalMaterialConfiguration.naturalCandidates {
            let badOwner = EnvironmentalMaterialController(verify: { _, _ in false })
            let (manager, _, _, id, entity) = try architectureFixture(candidate.assetID, owner: badOwner)
            badOwner.setNaturalPreview(true)
            XCTAssertEqual(badOwner.architecturalObservations[id]?.reason, "Package identity mismatch")
            XCTAssertEqual(badOwner.bindingCount, 0); XCTAssertTrue(manager.entity(for: id) === entity)
            let (short, _, _, shortID, shortEntity) = try architectureFixture(candidate.assetID, count: candidate.index)
            short.environmentalMaterials.setNaturalPreview(true)
            XCTAssertEqual(short.environmentalMaterials.architecturalObservations[shortID]?.reason, "Proposed index unavailable; no fallback")
            XCTAssertTrue(short.entity(for: shortID) === shortEntity)
        }
    }

    @MainActor
    func testShippedNaturalCandidatesUseRealPackageGateOnPlacedAndRestoredClones() async throws {
        for candidate in EnvironmentalMaterialConfiguration.naturalCandidates {
            let entry = try XCTUnwrap(try manifest().first { $0.id == candidate.assetID })
            let model = Model(entry: entry, assetURL: root.appendingPathComponent("App Ready USDZ/\(entry.fileName)"))
            let loaded = expectation(description: candidate.assetID)
            model.asyncLoadModelEntity { ok, error in XCTAssertTrue(ok, String(describing: error)); loaded.fulfill() }
            await fulfillment(of: [loaded], timeout: 30)
            let source = try XCTUnwrap(model.modelEntity)
            let manager = WorldManager(), anchor = AnchorEntity(world: .zero), buildRoot = Entity()
            anchor.addChild(buildRoot); manager.activate(anchor: anchor, buildRoot: buildRoot)
            let owner = manager.environmentalMaterials; owner.beginSession(); owner.apply(.night); owner.setNaturalPreview(true)
            let placed = try XCTUnwrap(model.makePlacementEntity(using: .identity)); buildRoot.addChild(placed)
            let id = UUID(); manager.register(placed, model: model, instanceID: id)
            let observation = try XCTUnwrap(owner.architecturalObservations[id])
            XCTAssertTrue(observation.packageMatched)
            // Numeric packing is still a proposal. A missing slot must be reported and left unmodified.
            if observation.automaticPreviewApplied {
                XCTAssertEqual(observation.materialCount, placed.model?.materials.count)
                let saved = try XCTUnwrap(ScenePersistenceHelper.makeWorld(from: manager)?.placedAssets.first)
                owner.removeAll()
                let restored = source.clone(recursive: true); buildRoot.addChild(restored)
                XCTAssertTrue(SavedPlacedAssetRestorer.apply(saved, to: restored, under: buildRoot))
                manager.register(restored, model: model, instanceID: saved.id)
                XCTAssertEqual(restored.transform.matrix, placed.transform.matrix)
                XCTAssertEqual(owner.architecturalObservations[id]?.automaticPreviewApplied, true)
            } else {
                XCTAssertEqual(observation.status, "rejected"); XCTAssertNotNil(observation.reason)
                XCTAssertEqual(owner.bindingCount, 0)
            }
            owner.endSession()
        }
    }

    @MainActor
    func testNaturalPauseRestoreAndSessionResetKeepTransformsAndClockIndependent() throws {
        let (manager, model, source, id, placed) = try architectureFixture("jellyfish")
        let owner = manager.environmentalMaterials
        let lighting = SceneLightingController(); lighting.beginSession(); lighting.bindMaterials(to: owner)
        lighting.apply(.manual(.night)); lighting.setNaturalPreview(true)
        let animation = FromToByAnimation<Transform>(from: .identity, to: Transform(translation: [0.1, 0, 0]), duration: 2, bindTarget: .transform)
        let clip = try AnimationResource.generate(with: animation)
        XCTAssertTrue(manager.startAnimations(on: placed, animations: [clip]))
        manager.setSceneAnimationsPaused(true)
        let handle = try XCTUnwrap(manager.animationControllers[id]?.first); handle.time = 0.7
        placed.position = [0.1, -0.2, 0.3]; placed.scale = [0.8, 0.8, 0.8]
        let saved = try XCTUnwrap(ScenePersistenceHelper.makeWorld(from: manager)?.placedAssets.first)
        for time in [SceneTimeOfDay.day, .evening, .night] {
            lighting.apply(.manual(time)); XCTAssertTrue(handle.isPaused)
            XCTAssertTrue(manager.animationControllers[id]?.first === handle); XCTAssertEqual(handle.time, 0.7, accuracy: 0.00001)
        }
        owner.removeAll(); XCTAssertTrue(owner.naturalPreviewEnabled)
        let restored = source.clone(recursive: true); try XCTUnwrap(manager.buildRoot).addChild(restored)
        XCTAssertTrue(SavedPlacedAssetRestorer.apply(saved, to: restored, under: try XCTUnwrap(manager.buildRoot)))
        manager.register(restored, model: model, instanceID: id)
        XCTAssertEqual(restored.transform.matrix, placed.transform.matrix)
        XCTAssertEqual((restored.model?.materials[2] as? PhysicallyBasedMaterial)?.emissiveIntensity, 0.8)
        XCTAssertTrue(manager.startAnimations(on: restored, animations: [clip]))
        XCTAssertTrue(try XCTUnwrap(manager.animationControllers[id]?.first).isPaused)
        owner.remove(id); XCTAssertNil(owner.architecturalObservations[id])
        lighting.endSession(); XCTAssertFalse(lighting.naturalPreviewEnabled); XCTAssertFalse(owner.naturalPreviewEnabled)
        XCTAssertEqual(owner.bindingCount, 0); XCTAssertTrue(owner.architecturalObservations.isEmpty)
    }

    private func localLightSource(_ assetID: String, at position: SIMD3<Float>, in parent: Entity) -> (UUID, ModelEntity) {
        let entity = ModelEntity(mesh: .generateBox(size: 0.1), materials: [PhysicallyBasedMaterial()])
        entity.position = position; parent.addChild(entity)
        let id = UUID(); entity.components.set(LocalModelComponent(instanceID: id, catalogAssetID: assetID, assetFileName: assetID + ".usdz"))
        return (id, entity)
    }

    func testLocalizedLightBudgetRanksFrontThenDistanceAndDoesNotDuplicateEntities() throws {
        let owner = LocalizedLightBindings(verify: { _, _ in true }), parent = Entity()
        let (near, a) = localLightSource("campfire", at: [0, 0, -0.25], in: parent)
        let (far, b) = localLightSource("dock", at: [0, 0, -0.7], in: parent)
        let (behind, c) = localLightSource("watch_tower", at: [0, 0, 0.1], in: parent)
        for (id, root, asset) in [(near, a, "campfire"), (far, b, "dock"), (behind, c, "watch_tower")] {
            owner.register(root, instanceID: id, assetID: asset, url: URL(fileURLWithPath: "/fixture/\(asset).usdz"))
        }
        owner.apply(.night); owner.setEnabled(true); owner.setBudget(2)
        owner.updateCamera(matrix_identity_float4x4, timestamp: 1)
        XCTAssertEqual(owner.activeInstanceIDs, [near, far]); XCTAssertEqual(owner.activeCount, 2)
        let first = try XCTUnwrap(a.children.compactMap { $0 as? PointLight }.first)
        for sample in 2...5 { owner.updateCamera(matrix_identity_float4x4, timestamp: Double(sample)) }
        XCTAssertTrue(a.children.compactMap { $0 as? PointLight }.first === first)
        XCTAssertEqual(a.children.count, 1)
        XCTAssertNotNil(first.components[NonSelectableComponent.self]); XCTAssertNil(first.components[CollisionComponent.self])
        XCTAssertNil(first.components[LocalModelComponent.self])
        owner.setBudget(100); XCTAssertEqual(owner.budget, 3); XCTAssertEqual(owner.activeCount, 3)
        owner.setBudget(-1); XCTAssertEqual(owner.activeCount, 0)
        owner.setBudget(1); XCTAssertEqual(owner.activeInstanceIDs, [near])
        a.position.z = -3; owner.updateCamera(matrix_identity_float4x4, timestamp: 6)
        XCTAssertEqual(owner.activeInstanceIDs, [far])
        b.isEnabled = false; owner.updateCamera(matrix_identity_float4x4, timestamp: 7)
        XCTAssertEqual(owner.activeInstanceIDs, [behind])
        owner.removeAll(); XCTAssertEqual(owner.activeCount, 0); XCTAssertTrue(c.children.isEmpty)
    }

    func testLocalizedLightsUseProfilesAndFollowTransformsWithoutTouchingMaterials() throws {
        let owner = LocalizedLightBindings(verify: { _, _ in true }), parent = Entity()
        let (fireID, fire) = localLightSource("campfire", at: [0, 0, -0.5], in: parent)
        let (dockID, dock) = localLightSource("dock", at: [0.2, 0, -0.5], in: parent)
        owner.register(fire, instanceID: fireID, assetID: "campfire", url: URL(fileURLWithPath: "/campfire.usdz"))
        owner.register(dock, instanceID: dockID, assetID: "dock", url: URL(fileURLWithPath: "/dock.usdz"))
        owner.setEnabled(true); owner.updateCamera(matrix_identity_float4x4, timestamp: 0)
        XCTAssertEqual(owner.activeCount, 0) // Default has no local lights.
        owner.apply(.day); owner.updateCamera(matrix_identity_float4x4, timestamp: 1)
        XCTAssertEqual(owner.activeInstanceIDs, [fireID])
        XCTAssertEqual(try XCTUnwrap(fire.children.compactMap { $0 as? PointLight }.first).light.intensity, 27, accuracy: 0.0001)
        owner.apply(.night); XCTAssertEqual(owner.activeCount, 2)
        let light = try XCTUnwrap(dock.children.compactMap { $0 as? PointLight }.first)
        XCTAssertEqual(light.light.intensity, 35); XCTAssertEqual(light.light.attenuationRadius, 0.3)
        let origin = try XCTUnwrap(LocalizedLightBindings.configurations.first { $0.assetID == "dock" }).localPosition
        dock.scale = [10, 10, 10]; dock.orientation = simd_quatf(angle: .pi / 3, axis: [0, 1, 0]); dock.position.y = 0.2
        owner.updateCamera(matrix_identity_float4x4, timestamp: 2)
        XCTAssertEqual(light.position(relativeTo: nil), dock.convert(position: origin, to: nil))
        XCTAssertEqual(light.scale(relativeTo: nil).x, 1, accuracy: 0.0001)
        XCTAssertEqual((dock.model?.materials[0] as? PhysicallyBasedMaterial)?.emissiveIntensity, 0)
        owner.apply(nil); XCTAssertEqual(owner.activeCount, 0)
        owner.apply(.night); XCTAssertEqual(owner.activeCount, 2)
        owner.setEnabled(false); XCTAssertEqual(owner.activeCount, 0)
        owner.endSession(); XCTAssertEqual(owner.registeredCount, 0); XCTAssertFalse(owner.enabled)
    }

    func testLocalizedLightsRejectPackagesAndBlockUnsynchronizedLighthouse() throws {
        let parent = Entity(), rejected = LocalizedLightBindings(verify: { _, _ in false })
        let (id, root) = localLightSource("campfire", at: [0, 0, -0.3], in: parent)
        rejected.register(root, instanceID: id, assetID: "campfire", url: URL(fileURLWithPath: "/campfire.usdz"))
        rejected.setEnabled(true); rejected.apply(.night); rejected.updateCamera(matrix_identity_float4x4, timestamp: 1)
        XCTAssertEqual(rejected.activeCount, 0); XCTAssertTrue(try rejected.report().contains("Package identity mismatch"))
        let bindings = LocalizedLightBindings(verify: { _, _ in true })
        let (lighthouseID, lighthouse) = localLightSource("lighthouse", at: [0, 0, -0.3], in: parent)
        bindings.register(lighthouse, instanceID: lighthouseID, assetID: "lighthouse", url: URL(fileURLWithPath: "/lighthouse.usdz"))
        bindings.setEnabled(true); bindings.apply(.night); bindings.updateCamera(matrix_identity_float4x4, timestamp: 1)
        XCTAssertEqual(bindings.activeCount, 0); XCTAssertTrue(lighthouse.children.isEmpty)
        XCTAssertTrue(try bindings.report().contains("Spotlight disabled"))
        bindings.remove(lighthouseID); XCTAssertEqual(bindings.registeredCount, 0)
    }

    @MainActor
    func testLocalizedOwnerRegistrationRestoreAndPauseAreIndependentOfEmissionAndSaves() throws {
        let entry = try XCTUnwrap(try manifest().first { $0.id == "campfire" })
        let model = Model(entry: entry, assetURL: root.appendingPathComponent("App Ready USDZ/\(entry.fileName)"))
        let manager = WorldManager(), anchor = AnchorEntity(world: .zero), buildRoot = Entity()
        anchor.addChild(buildRoot); manager.activate(anchor: anchor, buildRoot: buildRoot)
        let owner = manager.environmentalMaterials; owner.beginSession()
        let source = ModelEntity(mesh: .generateBox(size: 0.1), materials: Array(repeating: PhysicallyBasedMaterial(), count: 12))
        model.modelEntity = source
        let placed = source.clone(recursive: true); placed.position.z = -0.4; buildRoot.addChild(placed)
        let id = UUID(); manager.register(placed, model: model, instanceID: id)
        let lighting = SceneLightingController(); lighting.beginSession(); lighting.bindMaterials(to: owner)
        lighting.apply(.manual(.night)); lighting.setLocalizedPreview(true)
        owner.localizedLights.updateCamera(matrix_identity_float4x4, timestamp: 1)
        XCTAssertEqual(owner.localizedLights.activeCount, 1)
        let saved = try XCTUnwrap(ScenePersistenceHelper.makeWorld(from: manager)?.placedAssets.first)
        XCTAssertEqual(ScenePersistenceHelper.makeWorld(from: manager)?.placedAssets.count, 1)
        let animation = FromToByAnimation<Transform>(from: .identity, to: Transform(translation: [0.1, 0, 0]), duration: 2, bindTarget: .transform)
        let clip = try AnimationResource.generate(with: animation)
        XCTAssertTrue(manager.startAnimations(on: placed, animations: [clip])); manager.setSceneAnimationsPaused(true)
        let handle = try XCTUnwrap(manager.animationControllers[id]?.first); handle.time = 0.7
        lighting.apply(.manual(.evening)); lighting.setLocalizedPreview(false); lighting.setLocalizedPreview(true)
        XCTAssertTrue(handle.isPaused); XCTAssertEqual(handle.time, 0.7, accuracy: 0.0001)
        XCTAssertEqual((placed.model?.materials[4] as? PhysicallyBasedMaterial)?.emissiveIntensity, 1.6)
        owner.removeAll(); XCTAssertEqual(owner.localizedLights.activeCount, 0)
        let restored = source.clone(recursive: true); buildRoot.addChild(restored)
        XCTAssertTrue(SavedPlacedAssetRestorer.apply(saved, to: restored, under: buildRoot))
        manager.register(restored, model: model, instanceID: id)
        XCTAssertEqual(owner.localizedLights.activeCount, 1)
        owner.remove(id); XCTAssertTrue(restored.children.isEmpty)
        lighting.endSession(); XCTAssertFalse(lighting.localizedPreviewEnabled)
        XCTAssertEqual(owner.localizedLights.registeredCount, 0)
    }

    @MainActor
    func testShippedLocalizedOriginsThroughProductionLoaderAndPreparedClones() async throws {
        for assetID in ["campfire", "dock", "watch_tower", "lighthouse"] {
            let entry = try XCTUnwrap(try manifest().first { $0.id == assetID })
            let model = Model(entry: entry, assetURL: root.appendingPathComponent("App Ready USDZ/\(entry.fileName)"))
            let loaded = expectation(description: "Localized origin \(assetID)")
            model.asyncLoadModelEntity { ok, error in XCTAssertTrue(ok, String(describing: error)); loaded.fulfill() }
            await fulfillment(of: [loaded], timeout: 30)
            let placed = try XCTUnwrap(model.makePlacementEntity(using: .identity))
            let parent = Entity(); parent.addChild(placed)
            let id = UUID(); placed.components.set(LocalModelComponent(instanceID: id, catalogAssetID: assetID, assetFileName: entry.fileName))
            let bindings = LocalizedLightBindings()
            bindings.register(placed, instanceID: id, assetID: assetID, url: model.assetURL)
            bindings.setEnabled(true); bindings.apply(.night)
            var camera = matrix_identity_float4x4; camera.columns.3 = SIMD4(placed.position.x, placed.position.y, placed.position.z + 0.5, 1)
            bindings.updateCamera(camera, timestamp: 1)
            XCTAssertEqual(bindings.activeCount, assetID == "lighthouse" ? 0 : 1, try bindings.report())
            bindings.endSession(); XCTAssertTrue(placed.children.compactMap { $0 as? PointLight }.isEmpty)
        }
    }
#endif

}
