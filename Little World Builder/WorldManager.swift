import Foundation
import RealityKit

struct PlacedAssetRecord {
    let id: UUID
    let catalogAssetID: String
    let assetFileName: String
    let displayName: String
    let category: ModelCategory
    weak var entity: ModelEntity?
}

struct PlacedObjectSelection: Equatable {
    let instanceID: UUID
    let catalogAssetID: String
}

enum BuilderInteractionState: Equatable {
    case browse
    case placingAsset(catalogAssetID: String)
    case editing(PlacedObjectSelection)
    case placingSavedWorld(worldID: UUID)

    var selection: PlacedObjectSelection? {
        guard case .editing(let selection) = self else { return nil }
        return selection
    }
}

final class WorldManager: ObservableObject {
    let environmentalMaterials: EnvironmentalMaterialController
    init(environmentalMaterials: EnvironmentalMaterialController = EnvironmentalMaterialController()) {
        self.environmentalMaterials = environmentalMaterials
    }
    @Published private(set) var pendingWorldForPlacement: SavedWorld?
    private(set) var activeAnchor: AnchorEntity?
    private(set) var buildRoot: Entity?
    private(set) var placedAssets: [UUID: PlacedAssetRecord] = [:]
    private var pendingWorldRestoreID: UUID?
    private let store = SavedWorldStore.shared
    @Published private(set) var gridConfiguration: SavedGridConfiguration?
    @Published private(set) var interactionState: BuilderInteractionState = .browse
    private(set) var heightEditSession: HeightEditSession?
    @Published private(set) var heightAdjustmentState: HeightAdjustmentState = .inactive
    /// Runtime-only playback handles for each placed instance's bundled clips. Never saved.
    @Published private(set) var animationControllers: [UUID: [AnimationPlaybackController]] = [:]
    /// Instance IDs (never catalog IDs) whose animations the user paused. Never saved.
    @Published private(set) var pausedAnimationInstanceIDs: Set<UUID> = []
    /// Scene-level pause for the current builder session. Survives Clear and Restore, resets when
    /// the builder session begins or ends, and is never saved. Separate from per-instance pause.
    @Published private(set) var sceneAnimationsPaused = false
    /// Weather may briefly display an object away from its real transform (tornado spin). The authored
    /// transform is kept here and is what saves use; weather removes it once it restores the object.
    private(set) var weatherBaselines: [UUID: Transform] = [:]
    func setWeatherBaseline(_ transform: Transform?, for id: UUID) { weatherBaselines[id] = transform }
    /// The transform to persist: the authored one, never a temporary weather display.
    func persistentTransform(for record: PlacedAssetRecord) -> Transform? {
        weatherBaselines[record.id] ?? record.entity?.transform
    }

    func activate(anchor: AnchorEntity, buildRoot: Entity) { resetActiveWorld(); self.activeAnchor = anchor; self.buildRoot = buildRoot }
    func register(_ entity: ModelEntity, model: Model, instanceID: UUID = UUID(), displayName: String? = nil, category: ModelCategory? = nil) {
        placedAssets[instanceID] = PlacedAssetRecord(id: instanceID, catalogAssetID: model.id, assetFileName: model.assetFileName, displayName: displayName ?? model.name, category: category ?? model.category, entity: entity)
        entity.components.set(LocalModelComponent(instanceID: instanceID, catalogAssetID: model.id, assetFileName: model.assetFileName))
        if let buildRoot, entity.parent === buildRoot {
            environmentalMaterials.register(entity, instanceID: instanceID, assetID: model.id, url: model.assetURL)
        }
    }
    func record(for instanceID: UUID) -> PlacedAssetRecord? {
        guard let record = placedAssets[instanceID], record.entity?.parent != nil else { return nil }
        return record
    }
    func entity(for instanceID: UUID) -> ModelEntity? { record(for: instanceID)?.entity }

    func isPlacementSupportValid(source: PlacementTargetSource, instanceID: UUID?, waterSnapshot: WaterPlacementSnapshot? = nil,
                                 deckSnapshot: DeckPlacementSnapshot? = nil) -> Bool {
        if source == .arPlane { return instanceID == nil && waterSnapshot == nil && deckSnapshot == nil }
        if waterSnapshot != nil && deckSnapshot != nil { return false }
        guard let instanceID, let entity = entity(for: instanceID), let buildRoot else { return false }
        guard entity.parent === buildRoot, entity.isEnabled,
              let ready = entity.components[PlacementSupportCollision.self],
              ready.isReady else { return false }
        if let waterSnapshot {
            return waterSnapshot.instanceID == instanceID && waterSnapshot.preparationID == ready.preparationID
                && waterSnapshot.isCurrent(entity)
        }
        if let deckSnapshot {
            return deckSnapshot.instanceID == instanceID && deckSnapshot.preparationID == ready.preparationID
                && deckSnapshot.isCurrent(entity)
        }
        return true
    }

    @discardableResult
    func select(instanceID: UUID) -> Bool {
        guard let record = record(for: instanceID), belongsToActiveBuildRoot(record.entity) else {
            clearSelection(); return false
        }
        if interactionState.selection?.instanceID != instanceID || heightEditSession == nil {
            heightEditSession = nil
            if let entity = directSelectedRoot(id: instanceID), VerticalAdjustment.isFinite(entity.transform) {
                heightEditSession = HeightEditSession(selectedObjectID: instanceID, startingLocalY: entity.position.y)
            }
        }
        heightAdjustmentState = heightState(for: instanceID)
        interactionState = .editing(.init(instanceID: instanceID, catalogAssetID: record.catalogAssetID))
        return true
    }

    func beginPlacingAsset(catalogAssetID: String) {
        endHeightSession()
        let next = BuilderInteractionState.placingAsset(catalogAssetID: catalogAssetID)
        if interactionState != next { interactionState = next }
    }
    func beginPlacingSavedWorld(id: UUID) {
        endHeightSession()
        let next = BuilderInteractionState.placingSavedWorld(worldID: id)
        if interactionState != next { interactionState = next }
    }
    func finishPlacement() { endHeightSession(); if interactionState != .browse { interactionState = .browse } }
    func clearSelection() {
        endHeightSession()
        if interactionState.selection != nil { interactionState = .browse }
    }

    @discardableResult
    func adjustSelectedHeight(_ direction: VerticalAdjustmentDirection) -> Bool {
        guard let (id, entity) = selectedHeightRoot(),
              let adjusted = VerticalAdjustment.applying(direction, to: entity.transform),
              adjusted.translation.y != entity.position.y else { return false }
        heightEditSession?.record(y: entity.position.y)
        entity.transform = adjusted
        heightAdjustmentState = heightState(for: id)
        return true
    }

    @discardableResult
    func undoSelectedHeightAdjustment() -> Bool {
        guard let (id, entity) = selectedHeightRoot(),
              let previousY = heightEditSession?.undoStack.last,
              let restored = VerticalAdjustment.restoring(y: previousY, in: entity.transform) else { return false }
        _ = heightEditSession?.undo()
        entity.transform = restored
        heightAdjustmentState = heightState(for: id)
        return true
    }

    @discardableResult
    func resetSelectedHeight() -> Bool {
        guard let (id, entity) = selectedHeightRoot(),
              let baseline = heightEditSession?.startingLocalY,
              let restored = VerticalAdjustment.restoring(y: baseline, in: entity.transform) else { return false }
        // Even a mixed sequence ending at the baseline must discard its history on Reset.
        heightEditSession?.clearHistory()
        entity.transform = restored
        heightAdjustmentState = heightState(for: id)
        return true
    }

    @discardableResult
    func removeSelected() -> Bool {
        guard let id = interactionState.selection?.instanceID else { return false }
        let entity = placedAssets.removeValue(forKey: id)?.entity
        environmentalMaterials.remove(id)
        releaseAnimations(for: id)
        entity?.removeFromParent()
        interactionState = .browse
        endHeightSession()
        return entity != nil
    }

    func remove(entity: Entity) {
        if let item = placedAssets.first(where: { $0.value.entity === entity }) {
            placedAssets.removeValue(forKey: item.key)
            environmentalMaterials.remove(item.key)
            releaseAnimations(for: item.key)
            if interactionState.selection?.instanceID == item.key { interactionState = .browse; endHeightSession() }
        }
        entity.removeFromParent()
    }
    func resetActiveWorld() {
        environmentalMaterials.removeAll()
        pendingWorldRestoreID = nil; activeAnchor?.removeFromParent(); activeAnchor=nil; buildRoot=nil; placedAssets.removeAll()
        weatherBaselines.removeAll()
        for id in Array(animationControllers.keys) { releaseAnimations(for: id) }
        pausedAnimationInstanceIDs.removeAll()
        interactionState = .browse; endHeightSession(); setGridConfiguration(nil)
    }

    // MARK: - Per-instance animation playback

    /// Loops every clip bundled with this registered placed root and keeps the handles. Call once
    /// the root is registered and in the scene. A clip starts already paused if this instance is
    /// paused, so a late or repeated start never advances a paused pose. Each placed clone plays
    /// independently; the shared model template is never played or paused.
    @discardableResult
    func startAnimations(on entity: Entity, animations: [AnimationResource]? = nil) -> Bool {
        guard let id = (entity.components[LocalModelComponent.self])?.instanceID,
              let registered = self.entity(for: id), registered === entity else { return false }
        animationControllers.removeValue(forKey: id)?.forEach { $0.stop() }
        let clips = animations ?? entity.availableAnimations
#if DEBUG
        print("Animation: \(entity.name) has \(clips.count) bundled clip(s)")
#endif
        // Read the current scene and instance state at attach time (including late, asynchronous
        // restores) so a paused handle never advances, not even for one frame.
        let paused = isAnimationEffectivelyPaused(instanceID: id)
        let controllers = clips.map { entity.playAnimation($0.repeat(), transitionDuration: 0, startsPaused: paused) }
        if !controllers.isEmpty { animationControllers[id] = controllers }
        return !controllers.isEmpty
    }

    /// True only for a live registered instance that has playback handles (static assets: false).
    func hasAnimations(instanceID: UUID) -> Bool {
        record(for: instanceID) != nil && !(animationControllers[instanceID]?.isEmpty ?? true)
    }

    /// The object's own preference, independent of the scene-level pause.
    func isAnimationPaused(instanceID: UUID) -> Bool { pausedAnimationInstanceIDs.contains(instanceID) }

    /// `effectivePaused = sceneAnimationsPaused || instanceAnimationsPaused`.
    func isAnimationEffectivelyPaused(instanceID: UUID) -> Bool {
        sceneAnimationsPaused || pausedAnimationInstanceIDs.contains(instanceID)
    }

    /// Changes the object's own preference. Playback pauses at the current pose, or resumes from it
    /// without restarting, but only while the scene-level pause is off.
    @discardableResult
    func setAnimationPaused(_ paused: Bool, instanceID: UUID) -> Bool {
        guard hasAnimations(instanceID: instanceID) else { return false }
        if paused { pausedAnimationInstanceIDs.insert(instanceID) } else { pausedAnimationInstanceIDs.remove(instanceID) }
        applyEffectivePause(to: instanceID)
        return true
    }

    /// Freezes or releases every placed instance's clips. Releasing resumes only instances that
    /// are not individually paused. AR tracking, placement, gestures and UI are unaffected; the
    /// RealityKit scene itself is never paused.
    func setSceneAnimationsPaused(_ paused: Bool) {
        sceneAnimationsPaused = paused
        for id in animationControllers.keys { applyEffectivePause(to: id) }
    }

    /// A new builder session (and the end of one) starts with scene animations playing.
    func resetBuilderSessionAnimationState() { setSceneAnimationsPaused(false) }

    private func applyEffectivePause(to id: UUID) {
        let paused = isAnimationEffectivelyPaused(instanceID: id)
        for controller in animationControllers[id] ?? [] {
            if paused { if !controller.isPaused { controller.pause() } } else if controller.isPaused { controller.resume() }
        }
    }

    private func releaseAnimations(for id: UUID) {
        animationControllers.removeValue(forKey: id)?.forEach { $0.stop() }
        pausedAnimationInstanceIDs.remove(id)
    }

    func belongsToActiveBuildRoot(_ entity: Entity?) -> Bool {
        guard let buildRoot, var current = entity else { return false }
        while let parent = current.parent {
            if parent === buildRoot { return true }
            current = parent
        }
        return false
    }
    private func directSelectedRoot(id: UUID) -> ModelEntity? {
        guard let buildRoot, let entity = entity(for: id), entity.parent === buildRoot else { return nil }
        return entity
    }
    private func endHeightSession() {
        heightEditSession = nil
        heightAdjustmentState = .inactive
    }
    private func heightState(for id: UUID) -> HeightAdjustmentState {
        guard let entity = directSelectedRoot(id: id), VerticalAdjustment.isFinite(entity.transform),
              let session = heightEditSession, session.selectedObjectID == id else {
            return HeightAdjustmentState(selectedInstanceID: id, currentY: nil, previousY: nil)
        }
        return HeightAdjustmentState(selectedInstanceID: id, currentY: entity.position.y,
                                     previousY: session.undoStack.last, startingLocalY: session.startingLocalY)
    }
    /// Scene updates retire stale selection/history even when no height button is pressed.
    func validateHeightEditSession() {
        guard let id = interactionState.selection?.instanceID else { return }
        guard let entity = directSelectedRoot(id: id) else { clearSelection(); return }
        if heightEditSession != nil && !VerticalAdjustment.isFinite(entity.transform) { endHeightSession() }
    }
    private func selectedHeightRoot() -> (UUID, ModelEntity)? {
        guard let id = interactionState.selection?.instanceID, let entity = directSelectedRoot(id: id) else {
            clearSelection()
            return nil
        }
        guard VerticalAdjustment.isFinite(entity.transform), heightEditSession?.selectedObjectID == id else {
            endHeightSession()
            return nil
        }
        return (id, entity)
    }
    func setGridConfiguration(_ configuration: SavedGridConfiguration?) {
        guard gridConfiguration != configuration else { return }
        gridConfiguration = configuration
    }
    func savedWorlds() -> [SavedWorld] { store.loadAll() }
    @discardableResult
    func save(_ world: SavedWorld) -> Result<Void, Error> { store.save(world) }
    func delete(_ world: SavedWorld) { store.delete(world) }
    func beginPendingWorldRestore(worldID: UUID) -> UUID? {
        guard pendingWorldForPlacement?.id == worldID, pendingWorldRestoreID == nil else { return nil }
        let id = UUID()
        pendingWorldRestoreID = id
        return id
    }
    func isPendingWorldRestoreCurrent(_ id: UUID, worldID: UUID) -> Bool {
        pendingWorldRestoreID == id && pendingWorldForPlacement?.id == worldID
    }
    func loadWorld(_ world: SavedWorld) { pendingWorldRestoreID = nil; pendingWorldForPlacement = world; beginPlacingSavedWorld(id: world.id) }
    func finishPendingWorldPlacement() { pendingWorldRestoreID = nil; pendingWorldForPlacement = nil; finishPlacement() }
    func cancelPendingWorldPlacement() { pendingWorldRestoreID = nil; pendingWorldForPlacement = nil; finishPlacement() }
}

final class SavedWorldStore {
    static let shared = SavedWorldStore()
    private let directory: URL?
    init(directory: URL? = nil) { self.directory = directory }
    var savedWorldsDirectory: URL { if let directory { return directory }; let base=(try? FileManager.default.url(for:.documentDirectory,in:.userDomainMask,appropriateFor:nil,create:true)) ?? .temporaryDirectory; let url=base.appendingPathComponent("SavedWorlds",isDirectory:true); try? FileManager.default.createDirectory(at:url,withIntermediateDirectories:true); return url }
    func url(for world: SavedWorld)->URL { savedWorldsDirectory.appendingPathComponent("\(world.id.uuidString).json") }
    @discardableResult
    func save(_ world: SavedWorld) -> Result<Void, Error> {
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let data = try encoder.encode(world)
            let destination = url(for: world)
            try FileManager.default.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
            try data.write(to: destination, options: .atomic)
            return .success(())
        } catch {
            return .failure(error)
        }
    }
    func loadAll()->[SavedWorld] { ((try? FileManager.default.contentsOfDirectory(at:savedWorldsDirectory,includingPropertiesForKeys:nil)) ?? []).filter{$0.pathExtension=="json"}.compactMap { url in do { return try JSONDecoder().decode(SavedWorld.self,from:Data(contentsOf:url)) } catch { print("World Compatibility Error [\(url.lastPathComponent)]: \(error.localizedDescription)"); return nil } }.sorted{$0.updatedAt>$1.updatedAt} }
    func delete(_ world: SavedWorld) { try? FileManager.default.removeItem(at:url(for:world)); if let t=world.thumbnailFileName { try? FileManager.default.removeItem(at:savedWorldsDirectory.appendingPathComponent(t)) } }
}
