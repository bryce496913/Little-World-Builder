//
//  CustomARView.swift
//  AR Test
//
//  Created by Bryce on 6/07/21.
//

import RealityKit
import ARKit
import Combine

final class CustomARView: ARView {
    let nativePlacementManager = NativePlacementManager()
    let gridVisuals = GridVisualController()
    private let coachingOverlay = ARCoachingOverlayView()
    var sessionSettings: SessionSettings
    private let worldManager: WorldManager
    private let selectionOutline = SelectionOutlineController()
    private var selectionCancellable: AnyCancellable?
    private var heightAdjustmentCancellable: AnyCancellable?
    private var rotationStartTransform: Transform?
    private var scaleStartTransform: Transform?
    
    var defaultConfiguration: ARWorldTrackingConfiguration {
        let config = ARWorldTrackingConfiguration()
        config.planeDetection = [.horizontal, .vertical]
        
        if ARWorldTrackingConfiguration.supportsSceneReconstruction(.mesh) {
            config.sceneReconstruction = .mesh
        }
        
        return config
    }
    
    private var peopleOcclusionCancellable: AnyCancellable?
    private var objectOcclusionCancellable: AnyCancellable?
    private var lidarDebugCancellable: AnyCancellable?
    private var multiuserCancellable: AnyCancellable?
    
    
    required init(frame frameRect: CGRect, sessionSettings: SessionSettings, worldManager: WorldManager) {
        self.sessionSettings = sessionSettings
        self.worldManager = worldManager
        
        super.init(frame: frameRect)
        
        self.configure()
        
        self.initializeSettings()
        
        self.setupSubscribers()
        
        self.enableObjectEditing()
    }
    
    required init(frame frameRect: CGRect) {
        fatalError("init(frame:) has not been implemented")
    }

    deinit {
        selectionOutline.show(selection: nil, worldManager: nil)
        worldManager.clearSelection()
    }
    
    @objc required dynamic init?(coder decoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    private func configure() {
        session.run(defaultConfiguration)
        nativePlacementManager.install(in: self)
        configureCoachingOverlay()
    }
    

    private func configureCoachingOverlay() {
        coachingOverlay.session = session
        coachingOverlay.goal = .anyPlane
        coachingOverlay.activatesAutomatically = true
        coachingOverlay.translatesAutoresizingMaskIntoConstraints = false
        coachingOverlay.backgroundColor = .clear
        addSubview(coachingOverlay)
        NSLayoutConstraint.activate([
            coachingOverlay.topAnchor.constraint(equalTo: topAnchor),
            coachingOverlay.leadingAnchor.constraint(equalTo: leadingAnchor),
            coachingOverlay.trailingAnchor.constraint(equalTo: trailingAnchor),
            coachingOverlay.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
    }

    private func initializeSettings() {
        self.updatePeopleOcclusion(isEnabled: sessionSettings.isPeopleOcclusionEnabled)
        self.updateObjectOcclusion(isEnabled: sessionSettings.isObjectOcclusionEnabled)
        self.updateLidarDebug(isEnabled: sessionSettings.isLidarDebugEnabled)
        self.updateMultiuser(isEnabled: sessionSettings.isMultiuserEnabled)
    }
    
    private func setupSubscribers() {
        selectionCancellable = worldManager.$interactionState.sink { [weak self] state in
            DispatchQueue.main.async {
                self?.rotationStartTransform = nil
                self?.scaleStartTransform = nil
                self?.selectionOutline.show(selection: state.selection, worldManager: self?.worldManager)
            }
        }
        heightAdjustmentCancellable = worldManager.$heightAdjustmentState.dropFirst().sink { [weak self] _ in
            DispatchQueue.main.async { self?.selectionOutline.refresh() }
        }
        self.peopleOcclusionCancellable = sessionSettings.$isPeopleOcclusionEnabled.sink { [weak self] isEnabled in
            self?.updatePeopleOcclusion(isEnabled: isEnabled)
        }
        
        self.objectOcclusionCancellable = sessionSettings.$isObjectOcclusionEnabled.sink { [weak self] isEnabled in
            self?.updateObjectOcclusion(isEnabled: isEnabled)
        }
        
        self.lidarDebugCancellable = sessionSettings.$isLidarDebugEnabled.sink { [weak self] isEnabled in
            self?.updateLidarDebug(isEnabled: isEnabled)
        }
        
        self.multiuserCancellable = sessionSettings.$isMultiuserEnabled.sink { [weak self] isEnabled in
            self?.updateMultiuser(isEnabled: isEnabled)
        }
    }
            
    private func updatePeopleOcclusion(isEnabled: Bool) {
        print("\(#file): isPeopleOcclusionEnabled is now \(isEnabled)")
        
        guard ARWorldTrackingConfiguration.supportsFrameSemantics(.personSegmentationWithDepth) else {
            return
        }
        
        guard let configuration = self.session.configuration as? ARWorldTrackingConfiguration else {
            return
        }
        
        if isEnabled {
            configuration.frameSemantics.insert(.personSegmentationWithDepth)
        } else {
            configuration.frameSemantics.remove(.personSegmentationWithDepth)
        }
        
        self.session.run(configuration)
    }
    
    private func updateObjectOcclusion(isEnabled: Bool) {
        print("\(#file): isObjectOcclusionEnabled is now \(isEnabled)")
        
        if isEnabled {
            self.environment.sceneUnderstanding.options.insert(.occlusion)
        } else {
            self.environment.sceneUnderstanding.options.remove(.occlusion)
        }
    }
    
    private func updateLidarDebug(isEnabled: Bool) {
        print("\(#file): isLidarDebugEnabled is now \(isEnabled)")
        
        if isEnabled {
            self.debugOptions.insert(.showSceneUnderstanding)
        } else {
            self.debugOptions.remove(.showSceneUnderstanding)
        }
    }
    
    private func updateMultiuser(isEnabled: Bool) {
        print("\(#file): isMultiuserEnabled is now \(isEnabled)")

        guard let configuration = self.session.configuration as? ARWorldTrackingConfiguration else {
            return
        }

        configuration.isCollaborationEnabled = isEnabled
        self.session.run(configuration)
    }
}

// MARK: - Placed-object selection and editing

extension CustomARView {
    func enableObjectEditing() {
        addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(handleSelectionTap(recognizer:))))
        addGestureRecognizer(UIRotationGestureRecognizer(target: self, action: #selector(handleRotation(recognizer:))))
        addGestureRecognizer(UIPinchGestureRecognizer(target: self, action: #selector(handleScale(recognizer:))))
    }

    @objc private func handleSelectionTap(recognizer: UITapGestureRecognizer) {
        guard recognizer.state == .ended else { return }
        guard case .browse = worldManager.interactionState else {
            if case .editing = worldManager.interactionState {} else { return }
            return resolveSelection(at: recognizer.location(in: self))
        }
        resolveSelection(at: recognizer.location(in: self))
    }

    private func resolveSelection(at location: CGPoint) {
        guard let hit = hitTest(location, query: .nearest).first,
              let resolved = PlacedObjectResolver.registeredRoot(from: hit.entity, buildRoot: worldManager.buildRoot),
              worldManager.entity(for: resolved.component.instanceID) === resolved.entity else {
            worldManager.clearSelection(); return
        }
        worldManager.select(instanceID: resolved.component.instanceID)
    }

    @objc private func handleRotation(recognizer: UIRotationGestureRecognizer) {
        guard let entity = selectedRoot() else { rotationStartTransform = nil; return }
        if recognizer.state == .began { rotationStartTransform = entity.transform }
        guard let start = rotationStartTransform else { return }
        entity.transform = SelectionTransformEditor.rotated(start, radians: Float(recognizer.rotation))
        selectionOutline.refresh()
        if recognizer.state == .ended || recognizer.state == .cancelled { rotationStartTransform = nil }
    }

    @objc private func handleScale(recognizer: UIPinchGestureRecognizer) {
        guard let entity = selectedRoot() else { scaleStartTransform = nil; return }
        if recognizer.state == .began { scaleStartTransform = entity.transform }
        guard let start = scaleStartTransform else { return }
        entity.transform = SelectionTransformEditor.scaled(start, factor: Float(recognizer.scale))
        selectionOutline.refresh()
        if recognizer.state == .ended || recognizer.state == .cancelled { scaleStartTransform = nil }
    }

    private func selectedRoot() -> ModelEntity? {
        guard let id = worldManager.interactionState.selection?.instanceID,
              let entity = worldManager.entity(for: id),
              worldManager.belongsToActiveBuildRoot(entity) else { return nil }
        return entity
    }

}

enum SelectionTransformEditor {
    static func rotated(_ transform: Transform, radians: Float) -> Transform {
        var result = transform
        result.rotation = simd_quatf(angle: radians, axis: [0, 1, 0]) * transform.rotation
        return result
    }

    static func scaled(_ transform: Transform, factor: Float) -> Transform {
        var result = transform
        let safeFactor = min(max(factor, 0.1), 10)
        result.scale = transform.scale * safeFactor
        return result
    }
}

final class SelectionOutlineController {
    private let outline = Entity()
    private weak var selectedRoot: Entity?

    init() {
        outline.name = "selection-outline"
        outline.components.set(NonSelectableComponent())
    }

    func show(selection: PlacedObjectSelection?, worldManager: WorldManager?) {
        outline.removeFromParent(); selectedRoot = nil
        guard let selection, let root = worldManager?.entity(for: selection.instanceID) else { return }
        selectedRoot = root
        rebuild(for: root)
        root.addChild(outline)
    }

    func refresh() {
        guard let selectedRoot else { outline.removeFromParent(); return }
        rebuild(for: selectedRoot)
    }

    private func rebuild(for root: Entity) {
        for child in outline.children { child.removeFromParent() }
        let bounds = root.visualBounds(relativeTo: root)
        let size = bounds.extents
        guard size.x.isFinite, size.y.isFinite, size.z.isFinite, min(size.x, min(size.y, size.z)) > 0 else { return }
        let thickness = max(max(size.x, max(size.y, size.z)) * 0.008, 0.001)
        let material = UnlitMaterial(color: UIColor.systemYellow.withAlphaComponent(0.9))
        func edge(_ dimensions: SIMD3<Float>, _ position: SIMD3<Float>) {
            let entity = ModelEntity(mesh: .generateBox(size: dimensions), materials: [material])
            entity.position = position; entity.components.set(NonSelectableComponent()); outline.addChild(entity)
        }
        for y in [-size.y / 2, size.y / 2] { for z in [-size.z / 2, size.z / 2] { edge([size.x, thickness, thickness], [0, y, z]) } }
        for x in [-size.x / 2, size.x / 2] { for z in [-size.z / 2, size.z / 2] { edge([thickness, size.y, thickness], [x, 0, z]) } }
        for x in [-size.x / 2, size.x / 2] { for y in [-size.y / 2, size.y / 2] { edge([thickness, thickness, size.z], [x, y, 0]) } }
        outline.position = bounds.center
        outline.transform.rotation = simd_quatf(angle: 0, axis: [0, 1, 0])
        outline.scale = .one
    }
}

/// Profiles are shared by the local-clock sampler and Manual controls.
enum SceneTimeOfDay: String, CaseIterable {
    case morning = "Morning", day = "Day", evening = "Evening", night = "Night"

    var profile: SceneLightingProfile {
        switch self {
        case .morning: return .init(color: [1, 0.76, 0.50], intensity: 1300, environmentOffset: 0)
        case .day: return .init(color: [1, 0.98, 0.92], intensity: 1000, environmentOffset: 0)
        case .evening: return .init(color: [1, 0.56, 0.30], intensity: 1100, environmentOffset: -0.3)
        case .night: return .init(color: [0.48, 0.62, 1], intensity: 160, environmentOffset: -1.5)
        }
    }
}

struct SceneLightingProfile: Equatable {
    let color: SIMD3<Float>
    let intensity: Float
    /// Relative to the ARView's original virtual environment intensity, never camera exposure.
    let environmentOffset: Float

    static func automatic(at date: Date, calendar: Calendar) -> Self {
        let parts = calendar.dateComponents([.hour, .minute, .second], from: date)
        let hour = Double(parts.hour ?? 0) + Double(parts.minute ?? 0) / 60 + Double(parts.second ?? 0) / 3600
        // Equal Night endpoints ensure a continuous midnight wrap, including after time-zone changes.
        let keys: [(Double, SceneTimeOfDay)] = [(0, .night), (5, .night), (7, .morning),
            (12, .day), (15, .day), (18, .evening), (22, .night), (24, .night)]
        for index in 1..<keys.count where hour <= keys[index].0 {
            let left = keys[index - 1], right = keys[index]
            if hour == right.0 { return right.1.profile }
            let t = Float((hour - left.0) / (right.0 - left.0))
            let a = left.1.profile, b = right.1.profile
            return .init(color: a.color + (b.color - a.color) * t,
                         intensity: a.intensity + (b.intensity - a.intensity) * t,
                         environmentOffset: a.environmentOffset + (b.environmentOffset - a.environmentOffset) * t)
        }
        return SceneTimeOfDay.night.profile
    }
}

/// The existing session owner controls one light and virtual environment intensity in place.
@MainActor
final class SceneLightingController: ObservableObject {
    enum Configuration: Equatable {
        case `default`, automatic, manual(SceneTimeOfDay)
#if DEBUG
        case warmTest
#endif
    }

    @Published private(set) var configuration: Configuration = .default
    @Published private(set) var resolvedProfile: SceneLightingProfile?
    private weak var worldAnchor: AnchorEntity?
    private weak var arView: ARView?
    private var originalEnvironmentIntensity: Float?
    private var isSessionActive = false
    private var sceneLight: DirectionalLight?
    private let now: () -> Date
    private let calendar: () -> Calendar
    private let notifications: NotificationCenter
    private var clockTimer: AnyCancellable?
    private var clockObservers: [AnyCancellable] = []
    var isObservingClock: Bool { clockTimer != nil }

    init(now: @escaping () -> Date = Date.init,
         calendar: @escaping () -> Calendar = { Calendar.autoupdatingCurrent },
         notifications: NotificationCenter = .default) {
        self.now = now; self.calendar = calendar; self.notifications = notifications
    }

    func beginSession() { endSession(); isSessionActive = true }

    func bind(to view: ARView) {
        guard isSessionActive, arView !== view else { return }
        restoreEnvironment()
        arView = view
        originalEnvironmentIntensity = view.environment.lighting.intensityExponent
        updateLight()
    }

    /// Clear detaches the light but keeps the mode and clock within this builder session.
    func attach(to anchor: AnchorEntity?) {
        guard isSessionActive else { return }
        worldAnchor = anchor
        updateLight()
    }

    func apply(_ configuration: Configuration) {
        guard isSessionActive else { return }
        self.configuration = configuration
        stopClock()
        if configuration == .automatic { startClock() }
        refreshFromClock()
    }

    /// Also used by foreground / significant-clock-change notifications. Never accumulates time.
    func refreshFromClock() {
        guard isSessionActive else { return }
        switch configuration {
        case .default: resolvedProfile = nil
        case .automatic: resolvedProfile = .automatic(at: now(), calendar: calendar())
        case .manual(let time): resolvedProfile = time.profile
#if DEBUG
        case .warmTest: resolvedProfile = .init(color: [1, 0.72, 0.45], intensity: 1500, environmentOffset: 0)
#endif
        }
        updateLight()
    }

    func reset() { apply(.default) }

    func endSession() {
        isSessionActive = false
        stopClock()
        sceneLight?.removeFromParent(); sceneLight = nil
        restoreEnvironment()
        arView = nil; originalEnvironmentIntensity = nil; worldAnchor = nil
        configuration = .default; resolvedProfile = nil
    }

    private func startClock() {
        clockTimer = Timer.publish(every: 60, on: .main, in: .common).autoconnect().sink { [weak self] _ in
            Task { @MainActor [weak self] in self?.refreshFromClock() }
        }
        for name in [UIApplication.didBecomeActiveNotification, UIApplication.significantTimeChangeNotification,
                     NSNotification.Name.NSSystemClockDidChange, NSNotification.Name.NSSystemTimeZoneDidChange] {
            clockObservers.append(notifications.publisher(for: name).sink { [weak self] _ in
                Task { @MainActor [weak self] in self?.refreshFromClock() }
            })
        }
    }

    private func stopClock() {
        clockTimer?.cancel(); clockTimer = nil
        clockObservers.forEach { $0.cancel() }; clockObservers.removeAll()
    }

    private func restoreEnvironment() {
        if let arView, let originalEnvironmentIntensity {
            arView.environment.lighting.intensityExponent = originalEnvironmentIntensity
        }
    }

    private func updateLight() {
        guard let profile = resolvedProfile else {
            sceneLight?.removeFromParent(); restoreEnvironment(); return
        }
        if let arView, let originalEnvironmentIntensity {
            arView.environment.lighting.intensityExponent = originalEnvironmentIntensity + profile.environmentOffset
        }
        guard let worldAnchor else { sceneLight?.removeFromParent(); return }
        let light: DirectionalLight
        if let existing = sceneLight { light = existing }
        else {
            light = DirectionalLight(); light.name = "scene-virtual-light"
            light.components.set(NonSelectableComponent())
            // Same shadow-free native light path confirmed by Bryce on iPhone.
            light.orientation = simd_quatf(angle: -.pi / 3, axis: [1, 0, 0])
                * simd_quatf(angle: .pi / 5, axis: [0, 1, 0])
            sceneLight = light
        }
        light.light.color = UIColor(red: CGFloat(profile.color.x), green: CGFloat(profile.color.y),
                                    blue: CGFloat(profile.color.z), alpha: 1)
        light.light.intensity = profile.intensity
        if light.parent !== worldAnchor { worldAnchor.addChild(light) }
    }
}

#if DEBUG
/// Runtime observations, not mappings from USD prim names. Debug only; never serialized in worlds.
struct RuntimeMaterialSlot: Identifiable {
    let entityPath: [String]
    let childIndices: [Int]
    let index: Int
    let materialType: String
    let supportsEmissionPreview: Bool
    var id: String { childIndices.map(String.init).joined(separator: ".") + ":\(index)" }
    var label: String { (entityPath.isEmpty ? "<root>" : entityPath.joined(separator: "/")) + " [material \(index)]" }
}

struct RuntimeMaterialSelector: Equatable {
    let entityPath: [String]
    let index: Int
    let expectedMaterialType: String
    init(_ slot: RuntimeMaterialSlot) {
        entityPath = slot.entityPath; index = slot.index; expectedMaterialType = slot.materialType
    }
}

enum RuntimeMaterialProbeError: Error, Equatable {
    case missingEntity, ambiguousEntity, missingMaterial, changedMaterialType, unsupportedMaterial, inactiveInstance
}

/// Resolves only observed runtime names/indices, failing closed if names are ambiguous.
enum RuntimeMaterialDiagnostics {
    static let pilotIDs: Set<String> = ["lighthouse", "campfire", "small_cottage"]

    static func slots(in root: Entity) -> [RuntimeMaterialSlot] {
        var result: [RuntimeMaterialSlot] = []
        func visit(_ entity: Entity, path: [String], indices: [Int]) {
            if let model = entity.components[ModelComponent.self] {
                for (index, material) in model.materials.enumerated() {
                    result.append(.init(entityPath: path, childIndices: indices, index: index,
                                        materialType: String(reflecting: type(of: material)),
                                        supportsEmissionPreview: material is PhysicallyBasedMaterial))
                }
            }
            for (index, child) in entity.children.enumerated() {
                visit(child, path: path + [child.name], indices: indices + [index])
            }
        }
        visit(root, path: [], indices: [])
        return result
    }

    static func resolve(_ selector: RuntimeMaterialSelector, in root: Entity) throws -> Entity {
        var matches = [root]
        for name in selector.entityPath {
            matches = matches.flatMap { $0.children.filter { $0.name == name } }
            guard !matches.isEmpty else { throw RuntimeMaterialProbeError.missingEntity }
        }
        guard matches.count == 1, let entity = matches.first else { throw RuntimeMaterialProbeError.ambiguousEntity }
        guard let model = entity.components[ModelComponent.self], model.materials.indices.contains(selector.index) else {
            throw RuntimeMaterialProbeError.missingMaterial
        }
        guard String(reflecting: type(of: model.materials[selector.index])) == selector.expectedMaterialType else {
            throw RuntimeMaterialProbeError.changedMaterialType
        }
        return entity
    }

    /// One-shot at actual loader/placement/restore boundaries, never from SceneEvents.Update.
    static func log(_ root: Entity, assetID: String, stage: String) {
        guard pilotIDs.contains(assetID) else { return }
        print("MATERIAL-PROBE \(assetID) stage=\(stage) root=\(root.name) clips=\(root.availableAnimations.count)")
        func visit(_ entity: Entity, path: [String], indices: [Int]) {
            let label = path.isEmpty ? "<root>" : path.joined(separator: "/")
            if let model = entity.components[ModelComponent.self] {
                let parts = model.mesh.contents.models.map { $0.parts.count }
                let materials = model.materials.enumerated().map { "\($0.offset):\(String(reflecting: type(of: $0.element)))" }
                print("  node=\(label) childIndices=\(indices) clips=\(entity.availableAnimations.count) mesh=\(String(describing: model.mesh).prefix(160)) partsPerModel=\(parts) materials=\(materials)")
            } else {
                print("  node=\(label) childIndices=\(indices) ModelComponent=none clips=\(entity.availableAnimations.count)")
            }
            for (index, child) in entity.children.enumerated() {
                visit(child, path: path + [child.name], indices: indices + [index])
            }
        }
        visit(root, path: [], indices: [])
    }
}

/// A single explicit slot experiment, never an automatic environmental-emission policy.
/// Weak entities and value-copy PBR edits keep the template/other copies untouched.
@MainActor
final class RuntimeMaterialProbe: ObservableObject {
    @Published private(set) var activeInstanceID: UUID?
    @Published private(set) var message = "No slot selected. Runtime selectors are unverified."
    private weak var root: Entity?
    private weak var renderer: Entity?
    private var selector: RuntimeMaterialSelector?
    private var original: PhysicallyBasedMaterial?
    private var originalMaterialCount = 0

    func preview(_ selector: RuntimeMaterialSelector, instanceID: UUID, manager: WorldManager) throws {
        reset()
        guard let record = manager.record(for: instanceID), RuntimeMaterialDiagnostics.pilotIDs.contains(record.catalogAssetID),
              let root = record.entity, root.parent === manager.buildRoot else { throw RuntimeMaterialProbeError.inactiveInstance }
        let renderer = try RuntimeMaterialDiagnostics.resolve(selector, in: root)
        guard var model = renderer.components[ModelComponent.self],
              let original = model.materials[selector.index] as? PhysicallyBasedMaterial else {
            throw RuntimeMaterialProbeError.unsupportedMaterial
        }
        self.root = root; self.renderer = renderer; self.selector = selector
        self.original = original; originalMaterialCount = model.materials.count
        var preview = original
        preview.emissiveColor = .init(color: .magenta)
        preview.emissiveIntensity = 2
        // Only this instance's selected emissive properties change. Preserve all other fields/slots.
        model.materials[selector.index] = preview
        renderer.components.set(model)
        activeInstanceID = instanceID
        message = "Previewing one runtime slot. Verify the visible part and the second copy; this is not an S1 promotion."
    }

    func reset() {
        if let renderer, let selector, let original,
           var model = renderer.components[ModelComponent.self], model.materials.count == originalMaterialCount,
           model.materials.indices.contains(selector.index) {
            model.materials[selector.index] = original
            renderer.components.set(model)
        }
        original = nil; selector = nil; renderer = nil; root = nil; originalMaterialCount = 0
        activeInstanceID = nil
        message = "Authored material restored; no active preview."
    }

    func prune(using manager: WorldManager) {
        guard let id = activeInstanceID else { return }
        guard let root, manager.entity(for: id) === root, root.parent === manager.buildRoot else {
            reset(); return
        }
    }
}
#endif
