import SwiftUI
import RealityKit
import ARKit

struct ARViewContainer: UIViewRepresentable {
    @EnvironmentObject var placementSettings: PlacementSettings
    @EnvironmentObject var sessionSettings: SessionSettings
    @EnvironmentObject var sceneManager: SceneManager
    @EnvironmentObject var modelsViewModel: ModelsViewModel
    @EnvironmentObject var worldManager: WorldManager

    func makeUIView(context: Context) -> CustomARView {
#if DEBUG
        sceneManager.materialReports.clear()
#endif
        sceneManager.lighting.beginSession()
        sceneManager.clearCurrentScene()
        worldManager.resetActiveWorld()
        worldManager.resetBuilderSessionAnimationState()
        sceneManager.lighting.bindMaterials(to: worldManager.environmentalMaterials)
        placementSettings.resetPendingHeight()
        let view = CustomARView(frame:.zero,sessionSettings:sessionSettings,worldManager:worldManager)
        sceneManager.lighting.bind(to: view)
        sceneManager.weather.beginSession(lighting: sceneManager.lighting, world: worldManager)
        sceneManager.weather.attach(to: sceneManager.activeAnchor)
        sceneManager.arView=view
        placementSettings.sceneObserver=view.scene.subscribe(to:SceneEvents.Update.self) { event in
            sceneManager.weather.tick(event.deltaTime)
            self.updateScene(for:view)
        }
        return view
    }
    func updateUIView(_ uiView: CustomARView, context: Context) {}

    private func updateScene(for arView: CustomARView) {
#if DEBUG
        if let frame = arView.session.currentFrame {
            worldManager.environmentalMaterials.localizedLights.updateCamera(frame.camera.transform, timestamp: frame.timestamp)
        }
#endif
        worldManager.validateHeightEditSession()
        if let model = placementSettings.selectedModel {
            worldManager.beginPlacingAsset(catalogAssetID: model.id)
        } else if let world = worldManager.pendingWorldForPlacement {
            placementSettings.resetPendingHeight()
            worldManager.beginPlacingSavedWorld(id: world.id)
        } else if case .placingAsset = worldManager.interactionState {
            worldManager.finishPlacement()
        }
        // Consume the exact guide solution captured by the Place button before another frame can
        // publish a different raycast result.
        if let confirmed=placementSettings.modelConfirmedForPlacement.popLast() { place(confirmed,in:arView) }
        worldManager.setGridConfiguration(SavedGridConfiguration(cellSizeMeters: placementSettings.gridSettings.cellSizeMeters,
                                                                  rotationStepDegrees: placementSettings.gridSettings.rotationStepDegrees,
                                                                  wasEnabled: placementSettings.placementMode == .grid))
        let isPlacingWorld = worldManager.pendingWorldForPlacement != nil
        let requiresHorizontalSurface = isPlacingWorld || (placementSettings.placementMode == .grid && placementSettings.selectedModel?.snapBehavior != .free)
        arView.nativePlacementManager.update(in: arView,
                                             isPlacementActive: placementSettings.selectedModel != nil || isPlacingWorld,
                                             alignment: requiresHorizontalSurface ? .horizontal : .any,
                                             purpose: isPlacingWorld ? .savedWorldRoot : .newAsset,
                                             models: modelsViewModel.models, pendingModel: placementSettings.selectedModel,
                                             worldManager: worldManager)
        placementSettings.isPlacementAvailable=arView.nativePlacementManager.isPlacementAvailable
        placementSettings.placementStatusMessage=placementSettings.isPlacementAvailable ? "Ready to place" : "Scan a surface"
        updateGridPreview(in: arView)
        if sceneManager.shouldPlacePendingWorld, let world=worldManager.pendingWorldForPlacement, let matrix=arView.nativePlacementManager.latestPlacementTransform {
            sceneManager.shouldPlacePendingWorld=false; place(world,at:matrix,in:arView)
        }
    }

    private func updateGridPreview(in arView: CustomARView) {
        guard let model = placementSettings.selectedModel,
              let target = arView.nativePlacementManager.placementTarget else {
            placementSettings.publish(nil)
            arView.gridVisuals.hidePreview()
            if placementSettings.placementMode == .free { arView.gridVisuals.hideGrid() }
            return
        }
        guard worldManager.isPlacementSupportValid(source: target.source, instanceID: target.supportingObjectID),
              let geometry = model.preparedPlacementGeometry() else {
            placementSettings.publish(nil)
            placementSettings.isPlacementAvailable = false
            placementSettings.placementStatusMessage = "Placement unavailable"
            arView.gridVisuals.hidePreview()
            return
        }
        let rawWorld = target.worldTransform
        let rootWorld = worldManager.buildRoot?.transformMatrix(relativeTo: nil) ?? rawWorld
        guard let localMatrix = WorldTransformMath.localMatrix(world: rawWorld, rootWorld: rootWorld) else {
            placementSettings.publish(nil); arView.gridVisuals.hidePreview(); return
        }
        let rawLocal = Transform(matrix: localMatrix)
        var result: GridSnapResult
        if placementSettings.placementMode == .grid {
            guard let snapped = GridSnapResolver.resolve(rawLocalTransform: rawLocal, footprint: model.gridFootprint,
                                                         snapBehavior: model.snapBehavior, settings: placementSettings.gridSettings,
                                                         requestedQuarterTurns: placementSettings.requestedQuarterTurns) else {
                placementSettings.publish(nil)
                placementSettings.isPlacementAvailable = false
                placementSettings.placementStatusMessage = "Placement unavailable"
                arView.gridVisuals.hidePreview()
                return
            }
            result = snapped
            arView.gridVisuals.showGrid(settings: placementSettings.gridSettings, root: worldManager.buildRoot,
                                        candidateWorldTransform: rawWorld, in: arView)
        } else {
            result = GridSnapResult(transform: rawLocal, effectiveFootprint: model.gridFootprint, gridCoordinateX: 0, gridCoordinateZ: 0)
            arView.gridVisuals.hideGrid()
        }
        var waterSnapshot: WaterPlacementSnapshot?
        if target.isWaterSurface {
            guard let buildRoot = worldManager.buildRoot, let supportID = target.supportingObjectID,
                  let support = worldManager.entity(for: supportID), support.parent === buildRoot,
                  let surface = support.components[WaterPlacementSurface.self],
                  let ready = support.components[PlacementSupportCollision.self],
                  ready.isReady, ready.preparationID == surface.preparationID,
                  let contact = surface.geometry.resolving(result.transform, supportToBuildRoot: support.transformMatrix(relativeTo: buildRoot)) else {
                placementSettings.publish(nil)
                placementSettings.isPlacementAvailable = false
                placementSettings.placementStatusMessage = "Move boat inside water surface"
                arView.nativePlacementManager.updateIndicator(worldTransform: nil)
                arView.gridVisuals.hidePreview()
                return
            }
            // Grid changes X/Z first. Re-evaluate coverage and the local waterline there, before
            // bottom alignment or the explicit height offset. Outside the tile is invalid, not floor.
            result = GridSnapResult(transform: contact, effectiveFootprint: result.effectiveFootprint,
                                    gridCoordinateX: result.gridCoordinateX, gridCoordinateZ: result.gridCoordinateZ)
            waterSnapshot = WaterPlacementSnapshot(instanceID: supportID, preparationID: surface.preparationID,
                                                   supportTransform: support.transform.matrix)
        }
        var deckSnapshot: DeckPlacementSnapshot?
        if target.isDeckSurface {
            guard let buildRoot = worldManager.buildRoot, let supportID = target.supportingObjectID,
                  let support = worldManager.entity(for: supportID), support.parent === buildRoot,
                  let surface = support.components[DeckPlacementSurface.self],
                  let ready = support.components[PlacementSupportCollision.self],
                  ready.isReady, ready.preparationID == surface.preparationID,
                  let contact = surface.geometry.resolving(result.transform, supportToBuildRoot: support.transformMatrix(relativeTo: buildRoot)) else {
                placementSettings.publish(nil)
                placementSettings.isPlacementAvailable = false
                placementSettings.placementStatusMessage = "Move inside the dock deck"
                arView.nativePlacementManager.updateIndicator(worldTransform: nil)
                arView.gridVisuals.hidePreview()
                return
            }
            // Free keeps the hit's X/Z; Grid has already snapped X/Z and yaw. Height comes from
            // the same deck at that final point. Off the deck is invalid, never the floor.
            result = GridSnapResult(transform: contact, effectiveFootprint: result.effectiveFootprint,
                                    gridCoordinateX: result.gridCoordinateX, gridCoordinateZ: result.gridCoordinateZ)
            deckSnapshot = DeckPlacementSnapshot(instanceID: supportID, preparationID: surface.preparationID,
                                                 supportTransform: support.transform.matrix)
        }
        guard let finalTransform = placementSettings.transformByApplyingPendingHeight(to: result.transform) else {
            placementSettings.publish(nil); arView.gridVisuals.hidePreview(); return
        }
        guard let bottomAligned = geometry.rootTransform(for: result.transform),
              let modelRootTransform = placementSettings.transformByApplyingPendingHeight(to: bottomAligned) else {
            placementSettings.publish(nil); arView.gridVisuals.hidePreview(); return
        }
        let finalResult = GridSnapResult(transform: finalTransform, effectiveFootprint: result.effectiveFootprint,
                                         gridCoordinateX: result.gridCoordinateX, gridCoordinateZ: result.gridCoordinateZ)
        var solution = PendingPlacementSolution(id: UUID(), selectedAssetID: model.id,
                                                rawWorldTransform: rawWorld, rootLocalTransform: finalTransform,
                                                targetSource: target.source, supportingObjectID: target.supportingObjectID,
                                                capturedSurfaceHeight: result.transform.translation.y,
                                                gridCoordinateX: placementSettings.placementMode == .grid ? result.gridCoordinateX : nil,
                                                gridCoordinateZ: placementSettings.placementMode == .grid ? result.gridCoordinateZ : nil,
                                                isValid: true, capturedAt: Date())
        solution.waterSupportSnapshot = waterSnapshot
        solution.deckSupportSnapshot = deckSnapshot
        solution.preparedModelID = geometry.id
        solution.preparedRootTransform = modelRootTransform
#if DEBUG
        var diagnostics = arView.nativePlacementManager.heightDiagnostics
        diagnostics?.hitLocalPosition = target.isWaterSurface || target.isDeckSurface ? result.transform.translation : rawLocal.translation
        if let collision = diagnostics?.collisionWorldPosition {
            let localCollision = simd_inverse(rootWorld) * SIMD4<Float>(collision, 1)
            diagnostics?.collisionLocalPosition = SIMD3(localCollision.x, localCollision.y, localCollision.z)
        }
        diagnostics?.pendingHeightOffset = placementSettings.pendingHeightOffsetMeters
        solution.heightDiagnostics = diagnostics
#endif
        placementSettings.publish(solution)
        if target.isWaterSurface || target.isDeckSurface { arView.nativePlacementManager.updateIndicator(worldTransform: rootWorld * finalTransform.matrix) }
        arView.gridVisuals.showPreview(result: finalResult, settings: placementSettings.gridSettings,
                                       visualBounds: model.normalizedHorizontalVisualBounds(), footprint: model.gridFootprint, showsFootprint: placementSettings.placementMode == .grid,
                                       root: worldManager.buildRoot, rootWorldTransform: rootWorld, in: arView)
        placementSettings.placementStatusMessage = placementSettings.placementMode == .grid && model.snapBehavior == .free ? "Free placement asset" : "Ready to place"
    }

    private func place(_ request: ConfirmedPlacement, in arView: CustomARView) {
        let model = request.model
        let solution = request.solution
        guard solution.canConfirm(assetID: model.id),
              placementSettings.pendingPlacementSolution?.id == solution.id,
              placementSettings.selectedModel?.id == model.id,
              worldManager.isPlacementSupportValid(source: solution.targetSource, instanceID: solution.supportingObjectID,
                                                    waterSnapshot: solution.waterSupportSnapshot,
                                                    deckSnapshot: solution.deckSupportSnapshot),
              let preparationID = solution.preparedModelID,
              let capturedRootTransform = solution.preparedRootTransform,
              let clone=model.makePlacementEntity(resolvedTransform: capturedRootTransform, preparationID: preparationID) else { print("Placement Error: stale or mismatched placement for \(model.id)"); return }
        let requestedWorld = solution.rawWorldTransform
        let root: Entity
        if let existing=worldManager.buildRoot { root=existing }
        else {
            let anchor=AnchorEntity(world:requestedWorld); anchor.name="active-world-anchor"
            root=Entity(); root.name="build-root"; anchor.addChild(root); arView.scene.addAnchor(anchor)
            worldManager.activate(anchor:anchor,buildRoot:root); sceneManager.activeAnchor=anchor
            if placementSettings.placementMode == .grid {
                arView.gridVisuals.showGrid(settings: placementSettings.gridSettings, root: root, candidateWorldTransform: requestedWorld, in: arView)
            }
        }
        clone.name="placed-\(UUID().uuidString)"
        root.addChild(clone)
        configure(clone,model:model,in:arView); worldManager.register(clone,model:model)
        worldManager.startAnimations(on: clone)
#if DEBUG
        RuntimeMaterialDiagnostics.log(clone, assetID: model.id, stage: "placed-clone")
        solution.heightDiagnostics?.log(solution: solution,
                                        preparedMinimumY: model.preparedPlacementGeometry()?.normalizedBounds.min.y,
                                        placed: clone, buildRoot: root)
#endif
        placementSettings.recentlyPlaced.append(model); if placementSettings.selectedModel?.id==model.id { placementSettings.selectedModel=nil }
        placementSettings.resetPendingRotation(); placementSettings.resetPendingHeight(); arView.gridVisuals.hidePreview(); worldManager.finishPlacement()
    }

    private func place(_ world: SavedWorld, at worldTransform: simd_float4x4, in arView: CustomARView) {
        guard let restoreID = worldManager.beginPendingWorldRestore(worldID: world.id) else { return }
        let root=Entity(); root.name="build-root"; let group=DispatchGroup()
        var restored:[(ModelEntity,Model,SavedPlacedAsset)]=[]
        for saved in world.placedAssets {
            guard let model=modelsViewModel.model(matching:saved.catalogAssetID) ?? modelsViewModel.model(matching:saved.assetFileName) else { print("World Warning: missing bundled asset \(saved.assetFileName); skipped"); continue }
            let attach:(ModelEntity)->Void = { source in
                let clone=source.clone(recursive:true)
                clone.name="placed-\(saved.id.uuidString)"
                // Attach and configure first. The serialized root-local transform is applied last
                // and exactly once; catalog orientation, normalization, snapping, and support
                // height are already represented by that transform.
                root.addChild(clone)
                self.configure(clone,model:model,in:arView)
                guard SavedPlacedAssetRestorer.apply(saved, to: clone, under: root) else {
                    clone.removeFromParent()
                    print("World Error: invalid restore transform for \(saved.assetFileName)")
                    return
                }
                restored.append((clone,model,saved))
            }
            if let source=model.modelEntity { attach(source) } else { group.enter(); model.asyncLoadModelEntity { ok,error in if ok,let source=model.modelEntity { attach(source) } else { print("World Error: \(saved.assetFileName): \(error?.localizedDescription ?? "load failed")") }; group.leave() } }
        }
        group.notify(queue:.main) {
            guard self.worldManager.isPendingWorldRestoreCurrent(restoreID, worldID: world.id),
                  self.sceneManager.arView === arView else { return }
            let anchor=AnchorEntity(world:worldTransform); anchor.name="active-world-anchor"; anchor.addChild(root); arView.scene.addAnchor(anchor)
            self.worldManager.activate(anchor:anchor,buildRoot:root); self.sceneManager.activeAnchor=anchor
            self.worldManager.setGridConfiguration(world.gridConfiguration)
            if let configuration=world.gridConfiguration {
                self.placementSettings.gridSettings=configuration.validatedSettings
                self.placementSettings.setPlacementMode(configuration.wasEnabled ? .grid : .free)
            } else { self.placementSettings.setPlacementMode(.free) }
            if self.placementSettings.placementMode == .grid {
                arView.gridVisuals.showGrid(settings: self.placementSettings.gridSettings, root: root, candidateWorldTransform: worldTransform, in: arView)
            } else { arView.gridVisuals.hideGrid() }
            for (entity,model,saved) in restored {
                self.worldManager.register(entity,model:model,instanceID:saved.id,displayName:saved.displayName,category:saved.category)
                // Restored clones start playing only now, once their anchor is in the scene.
                self.worldManager.startAnimations(on: entity)
#if DEBUG
                RuntimeMaterialDiagnostics.log(entity, assetID: model.id, stage: "restored-instance")
                print("RESTORE \(saved.catalogAssetID) \(saved.id)\nsaved y: \(saved.localTransform.position.y)\napplied y: \(entity.transform.translation.y)\nfinal root-local y: \(entity.position(relativeTo: root).y)")
#endif
            }
            self.worldManager.finishPendingWorldPlacement(); print("World: restored \(restored.count) asset(s) under one build root")
        }
    }

    private func configure(_ entity: ModelEntity, model: Model, in arView: CustomARView) {
        PlacementCollisionGeometry.prepare(entity, category: model.category, role: model.placementRole,
                                           supportsPlacedAssets: model.supportsPlacedAssets)
    }
}

@MainActor
final class SceneManager: ObservableObject {
    let lighting = SceneLightingController()
    let weather = WeatherController()
#if DEBUG
    let materialReports = RuntimeMaterialReports()
#endif
    @Published var isPersistenceAvailable=false
    weak var arView:CustomARView?
    var activeAnchor:AnchorEntity? { didSet {
        isPersistenceAvailable = activeAnchor != nil
        lighting.attach(to: activeAnchor)
        weather.attach(to: activeAnchor)
    } }
    var shouldPlacePendingWorld=false
    func clearCurrentScene() { activeAnchor?.removeFromParent(); activeAnchor=nil }
}
