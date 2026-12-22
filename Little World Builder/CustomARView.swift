//
//  CustomARView.swift
//  AR Test
//
//  Created by Bryce on 6/07/21.
//

import RealityKit
import ARKit
import Combine
import CryptoKit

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
        case .morning: return .init(color: [1, 0.76, 0.50], intensity: 1300, environmentOffset: 0, emission: .morning)
        case .day: return .init(color: [1, 0.98, 0.92], intensity: 1000, environmentOffset: 0, emission: .day)
        case .evening: return .init(color: [1, 0.56, 0.30], intensity: 1100, environmentOffset: -0.3, emission: .evening)
        case .night: return .init(color: [0.48, 0.62, 1], intensity: 160, environmentOffset: -1.5, emission: .night)
        }
    }
}

struct SceneLightingProfile: Equatable {
    let color: SIMD3<Float>
    let intensity: Float
    /// Relative to the ARView's original virtual environment intensity, never camera exposure.
    let environmentOffset: Float
    var emission: EnvironmentalEmissionLevels = .day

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
                         environmentOffset: a.environmentOffset + (b.environmentOffset - a.environmentOffset) * t,
                         emission: a.emission.interpolated(to: b.emission, fraction: t))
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
#if DEBUG
    @Published private(set) var localizedPreviewEnabled = false
    @Published private(set) var localizedLightBudget = 3
    func setLocalizedPreview(_ enabled: Bool) {
        guard isSessionActive else { return }
        localizedPreviewEnabled = enabled
        materialOwner?.localizedLights.setEnabled(enabled)
    }
    func setLocalizedLightBudget(_ budget: Int) {
        localizedLightBudget = min(3, max(0, budget))
        materialOwner?.localizedLights.setBudget(localizedLightBudget)
    }
    @Published private(set) var naturalPreviewEnabled = false
    func setNaturalPreview(_ enabled: Bool) {
        guard isSessionActive else { return }
        naturalPreviewEnabled = enabled
        materialOwner?.setNaturalPreview(enabled)
    }
    @Published private(set) var architecturalPreviewEnabled = false
    func setArchitecturalPreview(_ enabled: Bool) {
        guard isSessionActive else { return }
        architecturalPreviewEnabled = enabled
        materialOwner?.setArchitecturalPreview(enabled)
    }
#endif
    private weak var worldAnchor: AnchorEntity?
    private weak var arView: ARView?
    private weak var materialOwner: EnvironmentalMaterialController?
    private var originalEnvironmentIntensity: Float?
    private var isSessionActive = false
    private var sceneLight: DirectionalLight?
    private let now: () -> Date
    private let calendar: () -> Calendar
    private let notifications: NotificationCenter
    private var clockTimer: AnyCancellable?
    private var clockObservers: [AnyCancellable] = []
    var isObservingClock: Bool { clockTimer != nil }
    /// Weather adjusts the active profile; it never replaces it and has no effect under Default.
    private(set) var weatherModifier: WeatherModifier = .none
    var isNight: Bool { (resolvedProfile?.intensity ?? 1000) < 400 }

    func applyWeather(_ modifier: WeatherModifier) {
        guard modifier != weatherModifier else { return }
        weatherModifier = modifier
        updateLight()
    }

    init(now: @escaping () -> Date = Date.init,
         calendar: @escaping () -> Calendar = { Calendar.autoupdatingCurrent },
         notifications: NotificationCenter = .default) {
        self.now = now; self.calendar = calendar; self.notifications = notifications
    }

    func beginSession() { endSession(); isSessionActive = true }

    func bindMaterials(to owner: EnvironmentalMaterialController) {
        guard isSessionActive else { return }
        if materialOwner !== owner { materialOwner?.endSession() }
        owner.beginSession()
        materialOwner = owner
#if DEBUG
        owner.setArchitecturalPreview(architecturalPreviewEnabled)
        owner.setNaturalPreview(naturalPreviewEnabled)
        owner.localizedLights.setBudget(localizedLightBudget)
        owner.localizedLights.setEnabled(localizedPreviewEnabled)
#endif
        refreshFromClock()
    }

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
#if DEBUG
        materialOwner?.apply(configuration == .warmTest ? nil : resolvedProfile?.emission)
#else
        materialOwner?.apply(resolvedProfile?.emission)
#endif
        updateLight()
    }

    func reset() { apply(.default) }

    func endSession() {
        isSessionActive = false
        stopClock()
        materialOwner?.endSession(); materialOwner = nil
        sceneLight?.removeFromParent(); sceneLight = nil
        restoreEnvironment()
        arView = nil; originalEnvironmentIntensity = nil; worldAnchor = nil
        configuration = .default; resolvedProfile = nil; weatherModifier = .none
#if DEBUG
        architecturalPreviewEnabled = false
        naturalPreviewEnabled = false
        localizedPreviewEnabled = false; localizedLightBudget = 3
#endif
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
                + weatherModifier.environmentOffset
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
        light.light.intensity = profile.intensity * weatherModifier.lightScale
        if light.parent !== worldAnchor { worldAnchor.addChild(light) }
    }
}

// MARK: - Weather (Phase 1: controller, controls and lighting adjustment; no visuals yet)

enum WeatherState: String, CaseIterable, Identifiable {
    case clear = "Clear", cloudy = "Cloudy", rain = "Rain", storm = "Storm", snow = "Snow", fog = "Fog"
    var id: Self { self }
    /// Effect whose toggle gates this state's sky dimming.
    var dimmingEffect: WeatherEffect? {
        switch self {
        case .clear: return nil
        case .cloudy, .rain, .snow: return .clouds
        case .storm: return .stormClouds
        case .fog: return .fog
        }
    }
    /// Toy-style, gentle values: weather adjusts the time-of-day light, it never darkens it fully.
    var modifier: WeatherModifier {
        switch self {
        case .clear: return .none
        case .cloudy: return .init(lightScale: 0.8, environmentOffset: -0.2)
        case .rain: return .init(lightScale: 0.65, environmentOffset: -0.4)
        case .storm: return .init(lightScale: 0.45, environmentOffset: -0.7)
        case .snow: return .init(lightScale: 0.85, environmentOffset: -0.1)
        case .fog: return .init(lightScale: 0.75, environmentOffset: -0.3)
        }
    }
    /// Relative Auto weights for fictional weather.
    var autoWeight: Double {
        switch self {
        case .clear: return 35
        case .cloudy: return 25
        case .rain: return 15
        case .fog: return 10
        case .snow: return 8
        case .storm: return 7
        }
    }
}

enum WeatherEffect: String, CaseIterable, Identifiable {
    case rain = "Rain", snow = "Snow", clouds = "Clouds", stormClouds = "Storm Clouds", lightning = "Lightning", fog = "Low Fog"
    var id: Self { self }
    /// Bundled Blender export in `Weather USDZ/`, for effects that have one so far (Phase 2).
    var assetName: String? {
        switch self {
        case .rain: return "weather_rain"
        case .snow: return "weather_snow"
        case .clouds: return "weather_cloud"
        case .fog: return "weather_fog"
        case .stormClouds: return "weather_storm_cloud"
        case .lightning: return nil // Not a looping layer: WeatherVisuals shows the bolt per strike.
        }
    }
    /// Full-strength opacity. The USD material alpha did not survive on iPhone (fog read as solid slabs),
    /// so translucency comes from OpacityComponent.
    var maxOpacity: Float {
        switch self {
        case .fog: return 1 // Per-puff translucency comes from the mist material below.
        case .rain: return 0.45 // More see-through after iPhone review (was 0.8).
        default: return 1
        }
    }
    /// States in which this effect is shown (before toggles).
    func isShown(in state: WeatherState) -> Bool {
        switch self {
        case .rain: return state == .rain || state == .storm
        case .snow: return state == .snow
        case .clouds: return [.cloudy, .rain, .snow].contains(state)
        case .stormClouds, .lightning: return state == .storm
        case .fog: return state == .fog
        }
    }
}

enum RareWeatherEvent: String, CaseIterable, Identifiable {
    case rainbow = "Rainbow", northernLights = "Northern Lights", tornado = "Tornado"
    var id: Self { self }
    var duration: TimeInterval {
        switch self {
        case .rainbow: return 45
        case .northernLights: return 90
        case .tornado: return 20
        }
    }
    var assetName: String {
        switch self {
        case .rainbow: return "weather_rainbow"
        case .northernLights: return "weather_aurora"
        case .tornado: return "weather_tornado"
        }
    }
    /// Seconds to fade in at the start and out at the end.
    static let fade: TimeInterval = 3
    func isEligible(from previous: WeatherState, to next: WeatherState, isNight: Bool) -> Bool {
        switch self {
        case .rainbow: return !isNight && [.rain, .storm].contains(previous) && [.clear, .cloudy].contains(next)
        case .northernLights: return isNight && [.clear, .snow].contains(next)
        case .tornado: return next == .storm
        }
    }
}

struct WeatherModifier: Equatable {
    var lightScale: Float
    var environmentOffset: Float
    static let none = Self(lightScale: 1, environmentOffset: 0)
    func interpolated(to b: Self, fraction t: Float) -> Self {
        let t = min(1, max(0, t))
        return .init(lightScale: lightScale + (b.lightScale - lightScale) * t,
                     environmentOffset: environmentOffset + (b.environmentOffset - environmentOffset) * t)
    }
}

/// Single weather owner. No timers of its own: `tick` is driven by the builder's existing scene update.
/// Session-only: nothing is saved to worlds or preferences.
@MainActor
final class WeatherController: ObservableObject {
    enum Mode: Equatable { case automatic, manual(WeatherState) }
    static let rareEventChance = 0.10
    static let transitionDuration: TimeInterval = 4
    static let autoSpell: ClosedRange<TimeInterval> = 120...300
    /// Seconds between strikes while Storm and Lightning are fully in.
    static let lightningGap: ClosedRange<TimeInterval> = 4...12
    static let flashDuration: TimeInterval = 0.35

    @Published private(set) var mode: Mode = .manual(.clear)
    @Published private(set) var state: WeatherState = .clear
    @Published private(set) var enabledEffects = Set(WeatherEffect.allCases)
    @Published private(set) var rareEventsEnabled = true
    @Published private(set) var isPaused = false
    @Published private(set) var activeEvent: RareWeatherEvent?
    @Published private(set) var modifier: WeatherModifier = .none
    /// 0...1 visibility per effect, faded with the same transition as the lighting.
    private(set) var effectWeights: [WeatherEffect: Float] = [:]
    let visuals = WeatherVisuals()
    let objects = WeatherObjectEffects()
    /// 0...1 brightness of the current lightning flash (double flicker, then fade).
    private(set) var lightningFlash: Float = 0
    private(set) var strikeCount = 0
    private var lightningRemaining: TimeInterval = 0
    private var flashElapsed: TimeInterval?

    private(set) var isSessionActive = false
    private var transitionFrom: WeatherModifier = .none
    private var weightsFrom: [WeatherEffect: Float] = [:]
    private var transitionElapsed: TimeInterval = transitionDuration
    private var spellRemaining: TimeInterval = 0
    private var eventRemaining: TimeInterval = 0
    private(set) var eventElapsed: TimeInterval = 0
    /// 0...1 visibility of the active rare event (fades in and out over `RareWeatherEvent.fade`).
    var eventWeight: Float {
        guard let activeEvent else { return 0 }
        let fade = RareWeatherEvent.fade
        let w = min(1, eventElapsed / fade, max(0, eventRemaining) / fade)
        return Float(max(0, w)) * (activeEvent.duration > 0 ? 1 : 0)
    }
    private let random: () -> Double
    private weak var lighting: SceneLightingController?

    init(random: @escaping () -> Double = { Double.random(in: 0..<1) }) { self.random = random }

    func beginSession(lighting: SceneLightingController?, world: WorldManager? = nil) {
        endSession()
        isSessionActive = true
        self.lighting = lighting
        objects.bind(to: world)
        publishModifier()
    }

    func endSession() {
        isSessionActive = false
        lighting?.applyWeather(.none); lighting = nil
        objects.restoreAll(); objects.bind(to: nil)
        visuals.removeAll(); effectWeights = [:]; weightsFrom = [:]
        lightningFlash = 0; strikeCount = 0; lightningRemaining = 0; flashElapsed = nil
        mode = .manual(.clear); state = .clear; enabledEffects = Set(WeatherEffect.allCases)
        rareEventsEnabled = true; isPaused = false; activeEvent = nil; modifier = .none
        transitionFrom = .none; transitionElapsed = Self.transitionDuration; spellRemaining = 0; eventRemaining = 0; eventElapsed = 0
    }

    func setMode(_ newMode: Mode) {
        guard isSessionActive else { return }
        mode = newMode
        switch newMode {
        case .manual(let target): change(to: target)
        case .automatic: change(to: nextAutoState()); spellRemaining = nextSpell()
        }
    }

    func setEffect(_ effect: WeatherEffect, enabled: Bool) {
        guard isSessionActive else { return }
        if enabled { enabledEffects.insert(effect) } else { enabledEffects.remove(effect) }
        if effect == .lightning, !enabled, flashElapsed != nil { endFlash() }
        beginTransition()
    }

    func setRareEventsEnabled(_ enabled: Bool) {
        guard isSessionActive else { return }
        rareEventsEnabled = enabled
        if !enabled { endEvent() }
    }

    /// Freezes weather time: transitions, Auto spells and rare-event timers hold.
    func setPaused(_ paused: Bool) {
        guard isSessionActive else { return }
        isPaused = paused
        if paused, flashElapsed != nil { endFlash() } // Never hold the scene at flash brightness.
        if paused { objects.endSpin() } // Don't leave props turned while time is frozen.
        visuals.setPaused(paused)
    }

    /// The scene's world anchor; nil on Clear. Effects reload lazily for the new anchor.
    func attach(to anchor: AnchorEntity?) {
        guard isSessionActive else { return }
        visuals.attach(to: anchor, paused: isPaused)
        visuals.apply(effectWeights, paused: isPaused)
    }

    /// Called every frame by the existing SceneEvents.Update subscription.
    func tick(_ deltaTime: TimeInterval) {
        guard isSessionActive, !isPaused, deltaTime.isFinite, deltaTime > 0 else { return }
        let dt = min(deltaTime, 0.5) // A stalled frame must not skip whole spells.
        if transitionElapsed < Self.transitionDuration {
            transitionElapsed = min(Self.transitionDuration, transitionElapsed + dt)
            publishModifier()
        }
        tickLightning(dt)
        objects.update(dt, weights: effectWeights, state: state,
                       tornado: activeEvent == .tornado ? (eventWeight, visuals.tornadoWorldPosition, visuals.footprintScale) : nil)
        if activeEvent != nil {
            eventRemaining -= dt; eventElapsed += dt
            if eventRemaining <= 0 { endEvent() } else { publishEvent() }
        }
        if mode == .automatic {
            spellRemaining -= dt
            if spellRemaining <= 0 { change(to: nextAutoState()); spellRemaining = nextSpell() }
        }
    }

#if DEBUG
    func previewEvent(_ event: RareWeatherEvent) {
        guard isSessionActive else { return }
        startEvent(event)
    }
#endif

    /// The weather's current target, honouring effect toggles.
    var targetModifier: WeatherModifier {
        guard let effect = state.dimmingEffect, enabledEffects.contains(effect) else { return .none }
        return state.modifier
    }

    private func tickLightning(_ dt: TimeInterval) {
        if let elapsed = flashElapsed {
            let t = elapsed + dt
            if t >= Self.flashDuration { endFlash() } else {
                flashElapsed = t
                // Toy double flicker: bright, dip, bright, fade.
                lightningFlash = t < 0.06 ? 1 : t < 0.12 ? 0.25 : t < 0.18 ? 0.9 : Float(max(0, 1 - (t - 0.18) / (Self.flashDuration - 0.18)))
                publishModifier()
            }
        }
        guard state == .storm, enabledEffects.contains(.lightning), (effectWeights[.lightning] ?? 0) > 0.5 else { return }
        lightningRemaining -= dt
        if lightningRemaining <= 0 { strike(); lightningRemaining = nextLightningGap() }
    }

    private func strike() {
        strikeCount += 1; flashElapsed = 0; lightningFlash = 1
        // Within the 1 m footprint, kept off the very edge; random turn so repeats look different.
        let position = SIMD2<Float>(Float(random() * 0.7 - 0.35), Float(random() * 0.7 - 0.35))
        let yaw = Float(random() * 2 * .pi)
        // Half the strikes hit a tall landmark when one is placed (visual only).
        if random() < WeatherObjectEffects.landmarkStrikeChance, let top = objects.lightningTarget(pick: random()) {
            visuals.showBolt(atWorld: top, yaw: yaw)
        } else {
            visuals.showBolt(at: position, yaw: yaw)
        }
        publishModifier()
    }

    private func endFlash() {
        flashElapsed = nil; lightningFlash = 0
        visuals.hideBolt()
        publishModifier()
    }

    private func nextLightningGap() -> TimeInterval {
        Self.lightningGap.lowerBound + random() * (Self.lightningGap.upperBound - Self.lightningGap.lowerBound)
    }

    private func change(to next: WeatherState) {
        let previous = state
        guard next != previous else { return }
        if previous == .storm, flashElapsed != nil { endFlash() }
        state = next
        beginTransition()
        endEvent()
        rollRareEvent(from: previous, to: next)
        if next == .storm { lightningRemaining = nextLightningGap() }
    }

    private func rollRareEvent(from previous: WeatherState, to next: WeatherState) {
        guard rareEventsEnabled else { return }
        let night = lighting?.isNight ?? false
        let eligible = RareWeatherEvent.allCases.filter { $0.isEligible(from: previous, to: next, isNight: night) }
        guard !eligible.isEmpty, random() < Self.rareEventChance else { return }
        let index = min(eligible.count - 1, Int(random() * Double(eligible.count)))
        startEvent(eligible[index])
    }

    private func startEvent(_ event: RareWeatherEvent) {
        activeEvent = event; eventRemaining = event.duration; eventElapsed = 0
        publishEvent()
    }

    private func endEvent() {
        activeEvent = nil; eventRemaining = 0; eventElapsed = 0
        visuals.setEvent(nil, weight: 0, elapsed: 0)
    }

    private func publishEvent() { visuals.setEvent(activeEvent, weight: eventWeight, elapsed: eventElapsed) }

    /// Target visibility per effect, honouring the state and toggles.
    var targetWeights: [WeatherEffect: Float] {
        Dictionary(uniqueKeysWithValues: WeatherEffect.allCases.map {
            ($0, $0.isShown(in: state) && enabledEffects.contains($0) ? Float(1) : 0)
        })
    }

    private func beginTransition() {
        transitionFrom = modifier; weightsFrom = effectWeights; transitionElapsed = 0
        publishModifier()
    }

    private func publishModifier() {
        let t = Float(transitionElapsed / Self.transitionDuration)
        modifier = transitionFrom.interpolated(to: targetModifier, fraction: t)
        var lit = modifier // The flash brightens on top of the storm look; `modifier` stays the base.
        lit.lightScale += lightningFlash * 1.2; lit.environmentOffset += lightningFlash * 0.8
        lighting?.applyWeather(lit)
        let target = targetWeights
        effectWeights = Dictionary(uniqueKeysWithValues: WeatherEffect.allCases.map { effect in
            let from = weightsFrom[effect] ?? 0, to = target[effect] ?? 0
            return (effect, from + (to - from) * min(1, max(0, t)))
        })
        visuals.apply(effectWeights, paused: isPaused)
    }

    private func nextAutoState() -> WeatherState {
        let total = WeatherState.allCases.reduce(0) { $0 + $1.autoWeight }
        var pick = random() * total
        for candidate in WeatherState.allCases {
            pick -= candidate.autoWeight
            if pick < 0 { return candidate }
        }
        return .clear
    }

    private func nextSpell() -> TimeInterval {
        Self.autoSpell.lowerBound + random() * (Self.autoSpell.upperBound - Self.autoSpell.lowerBound)
    }
}

/// Owns the weather effect entities: one lazily loaded clone per effect, parented to the world anchor.
/// Never selectable, no collision, not registered with WorldManager, so never saved.
@MainActor
final class WeatherVisuals {
    static let subdirectory = "Weather USDZ"
    /// Effects are authored over a 1 m footprint; scale to the placed content within these limits.
    static let scaleRange: ClosedRange<Float> = 0.5...3
    private weak var anchor: AnchorEntity?
    private var root: Entity?
    private var entities: [WeatherEffect: Entity] = [:]
    private var controllers: [WeatherEffect: [AnimationPlaybackController]] = [:]
    private var loading: Set<WeatherEffect> = []
    private var templates: [WeatherEffect: Entity] = [:] // Session cache: reload is not needed after Clear.
    private var lastWeights: [WeatherEffect: Float] = [:]
    private var paused = false
    private let bundle: Bundle
    var loadedEffects: Set<WeatherEffect> { Set(entities.keys) }

    init(bundle: Bundle = .main) { self.bundle = bundle }

    func url(for effect: WeatherEffect) -> URL? {
        effect.assetName.flatMap { bundle.url(forResource: $0, withExtension: "usdz", subdirectory: Self.subdirectory) }
    }

    func attach(to anchor: AnchorEntity?, paused: Bool) {
        guard anchor !== self.anchor else { return }
        detach()
        self.anchor = anchor; self.paused = paused
        guard let anchor else { return }
        let root = Entity(); root.name = "weather-effects"
        root.components.set(NonSelectableComponent())
        anchor.addChild(root); self.root = root
    }

    func apply(_ weights: [WeatherEffect: Float], paused: Bool) {
        self.paused = paused; lastWeights = weights
        guard let root else { return }
        if (weights[.lightning] ?? 0) > 0.01 { prepareBolt() } // Ready before the first strike.
        for (effect, weight) in weights {
            if weight > 0.01, entities[effect] == nil { load(effect) }
            guard let entity = entities[effect] else { continue }
            let visible = weight > 0.01
            if visible && !entity.isEnabled { fit(root) }
            entity.isEnabled = visible
            entity.components.set(OpacityComponent(opacity: min(1, max(0, weight)) * effect.maxOpacity))
        }
        setPaused(paused)
    }

    // MARK: Rare events (one entity per event, loaded lazily, faded by the controller)
    private var eventEntities: [RareWeatherEvent: Entity] = [:]
    private var eventTemplates: [RareWeatherEvent: Entity] = [:]
    private var eventControllers: [RareWeatherEvent: [AnimationPlaybackController]] = [:]
    private var eventLoading: Set<RareWeatherEvent> = []
    private(set) var visibleEvent: RareWeatherEvent?
    /// Tornado wanders on this circle (1 m footprint space) at this angular speed.
    static let tornadoPath: (radius: Float, radiansPerSecond: Float) = (0.25, 0.35)

    func setEvent(_ event: RareWeatherEvent?, weight: Float, elapsed: TimeInterval) {
        visibleEvent = weight > 0.01 ? event : nil
        for (other, entity) in eventEntities where other != event { entity.isEnabled = false }
        guard let event, let root else { return }
        guard let entity = eventEntities[event] else { loadEvent(event, in: root); return }
        if visibleEvent == event && !entity.isEnabled { fit(root) }
        entity.isEnabled = visibleEvent == event
        entity.components.set(OpacityComponent(opacity: min(1, max(0, weight))))
        if event == .tornado {
            let a = Float(elapsed) * Self.tornadoPath.radiansPerSecond, r = Self.tornadoPath.radius
            entity.position = [r * cos(a), 0, r * sin(a)]
        }
    }

    private func loadEvent(_ event: RareWeatherEvent, in root: Entity) {
        if let template = eventTemplates[event] { installEvent(event, template: template, in: root); return }
        guard !eventLoading.contains(event),
              let url = bundle.url(forResource: event.assetName, withExtension: "usdz", subdirectory: Self.subdirectory) else { return }
        eventLoading.insert(event)
        Task { @MainActor [weak self] in
            let template = try? await Entity(contentsOf: url)
            guard let self, self.eventLoading.remove(event) != nil, let template, let root = self.root else { return }
            self.eventTemplates[event] = template; self.installEvent(event, template: template, in: root)
        }
    }

    private func installEvent(_ event: RareWeatherEvent, template: Entity, in root: Entity) {
        guard eventEntities[event] == nil else { return }
        let entity = template.clone(recursive: true)
        entity.name = "weather-event-\(event.rawValue)"; entity.components.set(NonSelectableComponent())
        entity.isEnabled = false
        switch event {
        case .rainbow: Self.applyGlow(to: entity, opacity: 0.4, colour: nil) // keeps each band's colour; soft after review
        // v3: each ray blends authored colours (lime/green -> teal/indigo -> magenta/violet/rose); keep them all.
        case .northernLights: Self.applyGlow(to: entity, opacity: 0.38, colour: nil)
        case .tornado: break
        }
        root.addChild(entity); eventEntities[event] = entity
        eventControllers[event] = entity.availableAnimations.map { entity.playAnimation($0.repeat()) }
        for c in eventControllers[event] ?? [] where paused { c.pause() }
    }

    /// Unlit, translucent version of each material: glows in any lighting, overlap brightens.
    static func applyGlow(to entity: Entity, opacity: Float, colour: UIColor?) {
        var stack: [Entity] = [entity]
        while let next = stack.popLast() {
            if var model = next.components[ModelComponent.self] {
                model.materials = model.materials.map { material in
                    let tint = colour ?? (material as? PhysicallyBasedMaterial)?.baseColor.tint ?? .white
                    var glow = UnlitMaterial(color: tint)
                    glow.blending = .transparent(opacity: .init(floatLiteral: opacity))
                    return glow
                }
                next.components.set(model)
            }
            stack.append(contentsOf: next.children)
        }
    }

    // MARK: Lightning bolt (one reused entity, shown only during a strike)
    static let boltAssetName = "weather_lightning_bolt"
    private var bolt: Entity?
    private var boltTemplate: Entity?
    private var boltLoading = false
    private(set) var isBoltVisible = false

    func prepareBolt() {
        guard bolt == nil, let root else { return }
        if let boltTemplate { installBolt(boltTemplate, in: root); return }
        guard !boltLoading, let url = bundle.url(forResource: Self.boltAssetName, withExtension: "usdz", subdirectory: Self.subdirectory) else { return }
        boltLoading = true
        Task { @MainActor [weak self] in
            let template = try? await Entity(contentsOf: url)
            guard let self, self.boltLoading else { return }
            self.boltLoading = false
            guard let template, let root = self.root else { return }
            self.boltTemplate = template; self.installBolt(template, in: root)
        }
    }

    private func installBolt(_ template: Entity, in root: Entity) {
        let entity = template.clone(recursive: true)
        entity.name = "weather-lightning-bolt"; entity.components.set(NonSelectableComponent())
        entity.isEnabled = false
        root.addChild(entity); bolt = entity
    }

    /// Position is in the 1 m effect footprint (root space, so it follows the fitted scale).
    func showBolt(at position: SIMD2<Float>, yaw: Float) {
        isBoltVisible = true
        prepareBolt()
        guard let bolt else { return } // Still loading: this strike is flash-only.
        bolt.transform = Transform(scale: .one, rotation: simd_quatf(angle: yaw, axis: [0, 1, 0]),
                                   translation: [position.x, 0, position.y])
        bolt.isEnabled = true
    }

    func hideBolt() { isBoltVisible = false; bolt?.isEnabled = false }

    /// Strike a world point (a landmark's top); the bolt's tip sits on it.
    func showBolt(atWorld point: SIMD3<Float>, yaw: Float) {
        guard let root else { return }
        let local = root.convert(position: point, from: nil)
        isBoltVisible = true
        prepareBolt()
        guard let bolt else { return }
        bolt.transform = Transform(scale: .one, rotation: simd_quatf(angle: yaw, axis: [0, 1, 0]), translation: local)
        bolt.isEnabled = true
    }

    /// Fitted size of the 1 m effect footprint, in metres.
    var footprintScale: Float { root?.scale(relativeTo: nil).x ?? 1 }

    /// World position of the tornado's base while it is visible.
    var tornadoWorldPosition: SIMD3<Float>? {
        guard visibleEvent == .tornado, let entity = eventEntities[.tornado], entity.isEnabled else { return nil }
        return entity.position(relativeTo: nil)
    }

    func setPaused(_ value: Bool) {
        paused = value
        for list in controllers.values { for c in list where c.isPaused != value { value ? c.pause() : c.resume() } }
        for list in eventControllers.values { for c in list where c.isPaused != value { value ? c.pause() : c.resume() } }
    }

    func removeAll() { detach(); templates.removeAll(); boltTemplate = nil; eventTemplates.removeAll(); lastWeights = [:] }

    private func detach() {
        for list in controllers.values { list.forEach { $0.stop() } }
        controllers.removeAll(); entities.removeAll(); loading.removeAll()
        bolt = nil; boltLoading = false; isBoltVisible = false
        for list in eventControllers.values { list.forEach { $0.stop() } }
        eventControllers.removeAll(); eventEntities.removeAll(); eventLoading.removeAll(); visibleEvent = nil
        root?.removeFromParent(); root = nil; anchor = nil
    }

    private func load(_ effect: WeatherEffect) {
        guard !loading.contains(effect) else { return }
        if let template = templates[effect] { install(effect, template: template); return }
        guard let url = url(for: effect) else { return }
        loading.insert(effect)
        Task { @MainActor [weak self] in
            let template = try? await Entity(contentsOf: url)
            guard let self, self.loading.remove(effect) != nil, let template else { return }
            self.templates[effect] = template
            self.install(effect, template: template)
        }
    }

    private func install(_ effect: WeatherEffect, template: Entity) {
        guard let root, entities[effect] == nil else { return }
        let entity = template.clone(recursive: true)
        entity.name = "weather-\(effect.rawValue)"
        entity.components.set(NonSelectableComponent())
        entity.isEnabled = false
        if effect == .fog { Self.applyMistMaterial(to: entity) }
        root.addChild(entity); entities[effect] = entity
        // Each clip is authored as a seamless loop.
        controllers[effect] = entity.availableAnimations.map { entity.playAnimation($0.repeat()) }
        apply(lastWeights, paused: paused)
    }

    /// Fog v3: unlit, faint white puffs. Overlap builds density near the ground; no grey shading.
    static let mistOpacity: Float = 0.16
    static func applyMistMaterial(to entity: Entity) {
        var mist = UnlitMaterial(color: .white)
        mist.blending = .transparent(opacity: .init(floatLiteral: mistOpacity))
        var stack: [Entity] = [entity]
        while let next = stack.popLast() {
            if var model = next.components[ModelComponent.self] {
                model.materials = Array(repeating: mist, count: max(1, model.materials.count))
                next.components.set(model)
            }
            stack.append(contentsOf: next.children)
        }
    }

    /// Centre the 1 m footprint on the placed content and scale to cover it.
    private func fit(_ root: Entity) {
        guard let anchor else { return }
        var box: BoundingBox?
        for child in anchor.children where child !== root {
            let b = child.visualBounds(relativeTo: anchor)
            guard b.extents.x.isFinite, b.extents.x > 0 else { continue }
            box = box.map { $0.union(b) } ?? b
        }
        guard let box else { root.transform = .identity; return }
        let span = max(box.extents.x, box.extents.z)
        let scale = min(Self.scaleRange.upperBound, max(Self.scaleRange.lowerBound, span))
        root.transform = Transform(scale: SIMD3(repeating: scale), rotation: simd_quatf(),
                                   translation: [box.center.x, box.min.y, box.center.z])
    }
}

/// Phase 5: weather acting on placed objects. Every change is display-only and reversible:
/// materials and animation speeds are restored exactly, and spun props keep their authored transform
/// registered with WorldManager so saves never see the spin.
@MainActor
final class WeatherObjectEffects {
    static let landmarkIDs: Set<String> = ["lighthouse", "windmill", "watch_tower"]
    static let landmarkStrikeChance = 0.5
    static let swayCategories: Set<ModelCategory> = [.trees, .plants]
    static let choppyCategories: Set<ModelCategory> = [.water, .vehicles]
    static let wetCategories: Set<ModelCategory> = [.land, .trees, .plants, .structures, .decor, .misc, .vehicles]
    static let snowCategories: Set<ModelCategory> = [.structures]
    static let spinCategories: Set<ModelCategory> = [.decor, .plants, .misc]
    /// Roughness multiplier at full wetness (shinier), snow build/melt seconds, tornado reach in metres.
    static let wetRoughness: Float = 0.45
    static let snowBuild: Float = 30, snowMelt: Float = 20
    static let tornadoReach: Float = 0.12
    static let spinRadiansPerSecond: Float = 7

    private weak var world: WorldManager?
    private var refresh: TimeInterval = 0
    private(set) var wetness: Float = 0
    private(set) var snowCover: Float = 0
    private(set) var stormMotion: Float = 0
    private var wetOriginals: [UUID: (entity: ModelEntity, materials: [any RealityKit.Material])] = [:]
    private var speeds: Set<UUID> = []
    private var caps: [UUID: ModelEntity] = [:]
    private var spinning: [UUID: (entity: ModelEntity, baseline: Transform, angle: Float, applied: Transform)] = [:]
    var spinningIDs: Set<UUID> { Set(spinning.keys) }
    var wetIDs: Set<UUID> { Set(wetOriginals.keys) }
    var cappedIDs: Set<UUID> { Set(caps.keys) }

    func bind(to world: WorldManager?) { self.world = world }

    func update(_ dt: TimeInterval, weights: [WeatherEffect: Float], state: WeatherState,
                tornado: (weight: Float, position: SIMD3<Float>?, reachScale: Float)?) {
        guard let world else { return }
        let rain = weights[.rain] ?? 0
        let storm = state == .storm ? max(weights[.stormClouds] ?? 0, rain) : 0
        let snowing = (weights[.snow] ?? 0) > 0.5
        snowCover = min(1, max(0, snowCover + Float(dt) * (snowing ? 1 / Self.snowBuild : -1 / Self.snowMelt)))
        tickSpin(dt, tornado: tornado, world: world)
        refresh -= dt
        let changed = abs(rain - wetness) > 0.02 || abs(storm - stormMotion) > 0.02
        guard refresh <= 0 || changed else { return }
        refresh = 0.5 // Cheap passes at 2 Hz: placed objects only, never a scene search.
        wetness = rain; stormMotion = storm
        applyWet(world); applySpeeds(world); applySnow(world)
    }

    // MARK: Wet look
    private func applyWet(_ world: WorldManager) {
        for (id, saved) in wetOriginals where world.record(for: id)?.entity !== saved.entity || world.environmentalMaterials.isManaging(id) {
            restoreWet(id)
        }
        guard wetness > 0.01 else { for id in Array(wetOriginals.keys) { restoreWet(id) }; return }
        for record in world.placedAssets.values where Self.wetCategories.contains(record.category) {
            guard let entity = record.entity, !world.environmentalMaterials.isManaging(record.id),
                  var model = entity.components[ModelComponent.self] else { continue }
            let originals = wetOriginals[record.id]?.materials ?? model.materials
            if wetOriginals[record.id] == nil { wetOriginals[record.id] = (entity, originals) }
            model.materials = originals.map { material in
                guard var pbr = material as? PhysicallyBasedMaterial else { return material }
                pbr.roughness.scale *= 1 - (1 - Self.wetRoughness) * wetness
                return pbr
            }
            entity.components.set(model)
        }
    }

    private func restoreWet(_ id: UUID) {
        guard let saved = wetOriginals.removeValue(forKey: id), var model = saved.entity.components[ModelComponent.self],
              model.materials.count == saved.materials.count else { return }
        model.materials = saved.materials; saved.entity.components.set(model)
    }

    // MARK: Storm motion (existing clips, faster; pause is untouched)
    private func applySpeeds(_ world: WorldManager) {
        for record in world.placedAssets.values {
            let boost: Float
            if Self.swayCategories.contains(record.category) { boost = 0.8 }
            else if Self.choppyCategories.contains(record.category) { boost = 0.6 }
            else { continue }
            guard let controllers = world.animationControllers[record.id] else { continue }
            let speed = 1 + boost * stormMotion
            for c in controllers where abs(c.speed - speed) > 0.001 { c.speed = speed }
            if stormMotion > 0.001 { speeds.insert(record.id) } else { speeds.remove(record.id) }
        }
    }

    // MARK: Snow caps (children of the anchor, never of placed objects)
    private func applySnow(_ world: WorldManager) {
        for (id, cap) in caps where world.record(for: id) == nil { cap.removeFromParent(); caps.removeValue(forKey: id) }
        guard snowCover > 0.01, let anchor = world.activeAnchor else {
            caps.values.forEach { $0.removeFromParent() }; caps.removeAll(); return
        }
        for record in world.placedAssets.values where Self.snowCategories.contains(record.category) {
            guard let entity = record.entity else { continue }
            let bounds = entity.visualBounds(relativeTo: anchor)
            guard bounds.extents.x.isFinite, bounds.extents.x > 0 else { continue }
            let cap = caps[record.id] ?? {
                var snow = PhysicallyBasedMaterial(); snow.baseColor = .init(tint: .white); snow.roughness = 0.9
                let cap = ModelEntity(mesh: .generateBox(size: 1, cornerRadius: 0.2), materials: [snow])
                cap.name = "weather-snow-cap"; cap.components.set(NonSelectableComponent())
                anchor.addChild(cap); caps[record.id] = cap
                return cap
            }()
            // A rounded toy cap over the top, growing with cover; follows edits at the 2 Hz refresh.
            let thickness = max(0.002, bounds.extents.y * 0.08 * snowCover)
            cap.scale = [bounds.extents.x * 0.85, thickness, bounds.extents.z * 0.85]
            cap.position = [bounds.center.x, bounds.max.y + thickness * 0.3, bounds.center.z]
        }
    }

    // MARK: Lightning targets
    func lightningTarget(pick: Double) -> SIMD3<Float>? {
        guard let world else { return nil }
        let tops = world.placedAssets.values
            .filter { Self.landmarkIDs.contains($0.catalogAssetID) }
            .sorted { $0.id.uuidString < $1.id.uuidString }
            .compactMap { record -> SIMD3<Float>? in
                guard let entity = record.entity else { return nil }
                let b = entity.visualBounds(relativeTo: nil)
                return b.extents.x.isFinite ? [b.center.x, b.max.y, b.center.z] : nil
            }
        guard !tops.isEmpty else { return nil }
        return tops[min(tops.count - 1, Int(pick * Double(tops.count)))]
    }

    // MARK: Tornado spin
    /// RealityKit may renormalise a rotation it is given, so compare with a tolerance, never exactly.
    static func sameTransform(_ a: Transform, _ b: Transform) -> Bool {
        simd_length(a.translation - b.translation) < 1e-5 && simd_length(a.scale - b.scale) < 1e-5
            && abs(simd_dot(a.rotation.vector, b.rotation.vector)) > 0.99999
    }

    private func tickSpin(_ dt: TimeInterval, tornado: (weight: Float, position: SIMD3<Float>?, reachScale: Float)?, world: WorldManager) {
        let selected = world.interactionState.selection?.instanceID
        for (id, item) in spinning {
            // A user edit or deletion wins: drop it without overwriting their change.
            if world.record(for: id)?.entity !== item.entity || !Self.sameTransform(item.entity.transform, item.applied) {
                spinning.removeValue(forKey: id); world.setWeatherBaseline(nil, for: id); continue
            }
            if id == selected { stopSpin(id) }
        }
        guard let tornado, tornado.weight > 0.01, let centre = tornado.position else { endSpin(); return }
        for record in world.placedAssets.values where Self.spinCategories.contains(record.category) && record.id != selected {
            guard let entity = record.entity else { continue }
            let p = entity.position(relativeTo: nil)
            let near = simd_length(SIMD2(p.x - centre.x, p.z - centre.z)) <= Self.tornadoReach * tornado.reachScale
            if near, spinning[record.id] == nil {
                spinning[record.id] = (entity, entity.transform, 0, entity.transform)
                world.setWeatherBaseline(entity.transform, for: record.id)
            } else if !near, spinning[record.id] != nil {
                stopSpin(record.id)
            }
        }
        for (id, var item) in spinning {
            item.angle += Self.spinRadiansPerSecond * tornado.weight * Float(dt)
            var shown = item.baseline
            shown.rotation = simd_quatf(angle: item.angle, axis: [0, 1, 0]) * item.baseline.rotation
            item.entity.transform = shown; item.applied = shown
            spinning[id] = item
        }
    }

    private func stopSpin(_ id: UUID) {
        guard let item = spinning.removeValue(forKey: id) else { return }
        if Self.sameTransform(item.entity.transform, item.applied) { item.entity.transform = item.baseline } // exact restore
        world?.setWeatherBaseline(nil, for: id)
    }

    func endSpin() { for id in Array(spinning.keys) { stopSpin(id) } }

    /// Session end / pause: every object back to authored state.
    func restoreAll() {
        endSpin()
        for id in Array(wetOriginals.keys) { restoreWet(id) }
        if let world { for id in speeds { world.animationControllers[id]?.forEach { $0.speed = 1 } } }
        speeds.removeAll(); caps.values.forEach { $0.removeFromParent() }; caps.removeAll()
        wetness = 0; snowCover = 0; stormMotion = 0; refresh = 0
    }
}

// Production configuration: five Root slots verified 2026-12-16, plus the 16 architectural and
// natural mappings Bryce accepted on iPhone (072D.2A/072D.2B), promoted in 072D.3.
enum EnvironmentalMaterialRole: CaseIterable, Hashable {
    case window, flame, innerFire, sparks, searchlight
    case magicalWater, bioluminescence, magicalMushroom, fluorescentCoral, lava
}

struct NaturalEmissionLevels: Equatable {
    let water: Float, creature: Float, mushroom: Float, coral: Float, lava: Float
    static let morning = Self(water: 0.20, creature: 0.10, mushroom: 0.10, coral: 0.10, lava: 0.70)
    static let day = Self(water: 0.10, creature: 0, mushroom: 0, coral: 0, lava: 0.60)
    static let evening = Self(water: 0.55, creature: 0.45, mushroom: 0.50, coral: 0.40, lava: 0.85)
    static let night = Self(water: 1, creature: 1, mushroom: 1, coral: 0.80, lava: 1)
    func interpolated(to b: Self, fraction t: Float) -> Self {
        func mix(_ a: Float, _ b: Float) -> Float { a + (b - a) * t }
        return .init(water: mix(water, b.water), creature: mix(creature, b.creature),
                     mushroom: mix(mushroom, b.mushroom), coral: mix(coral, b.coral), lava: mix(lava, b.lava))
    }
}

struct EnvironmentalEmissionLevels: Equatable {
    let window: Float, flame: Float, innerFire: Float, sparks: Float, searchlight: Float
    var natural: NaturalEmissionLevels = .day
    private func withNatural(_ value: NaturalEmissionLevels) -> Self {
        var result = self; result.natural = value; return result
    }
    static let morning = Self(window: 0.15, flame: 0.45, innerFire: 0.55, sparks: 0.35, searchlight: 0.15).withNatural(.morning)
    static let day = Self(window: 0, flame: 0.30, innerFire: 0.40, sparks: 0.20, searchlight: 0).withNatural(.day)
    static let evening = Self(window: 0.65, flame: 0.80, innerFire: 0.90, sparks: 0.65, searchlight: 0.65).withNatural(.evening)
    static let night = Self(window: 1, flame: 1, innerFire: 1, sparks: 1, searchlight: 1).withNatural(.night)
    func value(for role: EnvironmentalMaterialRole) -> Float {
        switch role {
        case .window: return window
        case .flame: return flame
        case .innerFire: return innerFire
        case .sparks: return sparks
        case .searchlight: return searchlight
        case .magicalWater: return natural.water
        case .bioluminescence: return natural.creature
        case .magicalMushroom: return natural.mushroom
        case .fluorescentCoral: return natural.coral
        case .lava: return natural.lava
        }
    }
    func interpolated(to b: Self, fraction t: Float) -> Self {
        func mix(_ a: Float, _ b: Float) -> Float { a + (b - a) * t }
        let result = Self(window: mix(window, b.window), flame: mix(flame, b.flame),
                     innerFire: mix(innerFire, b.innerFire), sparks: mix(sparks, b.sparks), searchlight: mix(searchlight, b.searchlight))
        return result.withNatural(natural.interpolated(to: b.natural, fraction: t))
    }
}

struct EnvironmentalMaterialConfiguration {
    enum Selector: Equatable { case root }
    enum SupportedType: Equatable { case physicallyBased }
    enum Response: Equatable { case replaceWhenPositive, authoredPlusBoost }
    enum Colour {
        case authored, fixed(SIMD3<Float>)
        case baseColour
    }
    let assetID: String
    let selector: Selector = .root
    let supportedType: SupportedType = .physicallyBased
    let index: Int
    /// Exact root material count, or nil when the promoted 072D.3 contract captures the observed
    /// count at registration (index must exist and be PhysicallyBasedMaterial; no fallback slot).
    let materialCount: Int?
    let sha256: String
    let role: EnvironmentalMaterialRole
    let colour: Colour
    let response: Response
    /// Replacement maximum, or maximum *additional* intensity for authoredPlusBoost.
    let maximum: Float
    /// Shipped file name when it differs from "<assetID>.usdz".
    var filename: String? = nil
#if DEBUG
    var approval: Approval = .verifiedProduction
#endif

    static let registry: [Self] = [
        .init(assetID: "small_cottage", index: 4, materialCount: 5,
              sha256: "272320ad0046d410bde6d1b60ef39412360a5988a6a7fa03f889097be532f63d",
              role: .window, colour: .fixed([1, 0.82, 0.55]), response: .replaceWhenPositive, maximum: 1.8),
        .init(assetID: "campfire", index: 4, materialCount: 12,
              sha256: "4fe2d54e9529d5e3aa32364e72e1c3b4be31b3b5a1ef66234f41354686926641",
              role: .flame, colour: .fixed([1, 0.30, 0.06]), response: .replaceWhenPositive, maximum: 2),
        .init(assetID: "campfire", index: 5, materialCount: 12,
              sha256: "4fe2d54e9529d5e3aa32364e72e1c3b4be31b3b5a1ef66234f41354686926641",
              role: .innerFire, colour: .fixed([1, 0.78, 0.24]), response: .replaceWhenPositive, maximum: 2.8),
        .init(assetID: "campfire", index: 6, materialCount: 12,
              sha256: "4fe2d54e9529d5e3aa32364e72e1c3b4be31b3b5a1ef66234f41354686926641",
              role: .sparks, colour: .fixed([1, 0.58, 0.14]), response: .replaceWhenPositive, maximum: 1.4),
        .init(assetID: "lighthouse", index: 6, materialCount: 7,
              sha256: "fa0f87260659d1992bce982d4c1f616524797df725f4152a81e1c60a5bc8df11",
              role: .searchlight, colour: .authored, response: .authoredPlusBoost, maximum: 1.5)
    ] + promoted

    private static func window(_ id: String, _ sha: String, index: Int, lantern: Bool = false, file: String? = nil) -> Self {
        .init(assetID: id, index: index, materialCount: nil, sha256: sha, role: .window,
              colour: .fixed(lantern ? [1, 0.72, 0.36] : [1, 0.82, 0.55]), response: .replaceWhenPositive,
              maximum: lantern ? 2 : 1.8, filename: file)
    }
    private static func natural(_ id: String, _ sha: String, index: Int, role: EnvironmentalMaterialRole,
                                maximum: Float, file: String? = nil) -> Self {
        .init(assetID: id, index: index, materialCount: nil, sha256: sha, role: role, colour: .baseColour,
              response: .replaceWhenPositive, maximum: maximum, filename: file)
    }
    /// 072D.3: accepted on iPhone (architecture 18/18, natural accepted). Values are unchanged from the previews.
    static let promoted: [Self] = [
        window("log_cabin", "9c3f7ca8f7c8e120e0e38eac60e29cfc8beb246561b12adf091d274a86fe4772", index: 5),
        window("beach_hut", "68f423bf5b08e80b1c29d5cfd3c2c5cc9e402bbc28e7d7171f9f0641c67d2555", index: 5),
        window("fishing_shack", "a9b6ef1a00d929498bc4d505d96736cb85ec4a691c4c02fd412832ca67c90f54", index: 5),
        window("windmill", "21a28dd873c62793b13ea1f05b90320a1f05f9fb193b86dff150d33f3a32b207", index: 5),
        window("dock", "9753bfcc1be58e9728d921e0c3d57155572f94b2deb0f8ff7ea7d40e49a8b409", index: 3, lantern: true),
        window("lighthouse", "fa0f87260659d1992bce982d4c1f616524797df725f4152a81e1c60a5bc8df11", index: 2),
        window("watch_tower", "06006aae72ac5433b0a16ee76c94ea269fe2b16725e50919bd0407b5d2a0ae3a", index: 4, lantern: true),
        window("fishing_boat", "fcb34094f72176b0a99c90b09be450ab4358a0e5f5c1f58e11fe8e4967ab491c", index: 5, file: "fishingboat.usdz"),
        window("pirate_ship", "6eedca6c6b3fdf2f40c305fe95d83f78ba3eddf1de744dac69dd1529ddbd0f13", index: 6),
        natural("boiling_magical_springs", "3b6d162a1c79280de520bffccb57dedde7bb5f9f6d2bacabb760685d22eb9fe7", index: 2, role: .magicalWater, maximum: 0.8),
        natural("swampy_green_bubbling_water", "5761edac91273cba25a7d2e7b5664601b233f92a4f37df94edf9de99cea8aaca", index: 1, role: .magicalWater, maximum: 0.8),
        natural("jellyfish", "78144ee59b2db2ee04316cd257b146db5d234a092fb61c8f2ca2687f5b05c8fa", index: 2, role: .bioluminescence, maximum: 0.8, file: "jelly_fish.usdz"),
        natural("large_mushroom", "5017f2c587d54b18b4566171c7b3f811c4997e413bf1b0100acd1368997e6424", index: 3, role: .magicalMushroom, maximum: 0.8),
        natural("mushrooms", "03f30998a135240b2a03669e96a4d02f40378f11acc3f57af283f463767b7a42", index: 1, role: .magicalMushroom, maximum: 0.8),
        natural("coral", "5165fd93301dbb72b2986d2c8f7fdf6134a46242aa5a588611e8e140d93592d0", index: 1, role: .fluorescentCoral, maximum: 0.6),
        natural("volcano_island", "21bb0b39c4e22f0abb5a45ee64fdae875cff8fc470c5d734079e4b270f26cc3e", index: 2, role: .lava, maximum: 1.2),
    ]

    func material(from original: PhysicallyBasedMaterial, strength: Float) -> PhysicallyBasedMaterial {
        guard strength.isFinite, strength > 0 else { return original }
        var result = original
        if case .fixed(let rgb) = colour {
            result.emissiveColor = .init(color: UIColor(red: CGFloat(rgb.x), green: CGFloat(rgb.y), blue: CGFloat(rgb.z), alpha: 1))
        }
        if case .baseColour = colour { result.emissiveColor = .init(color: original.baseColor.tint) }
        let amount = min(1, strength) * maximum
        switch response {
        case .replaceWhenPositive: result.emissiveIntensity = amount
        case .authoredPlusBoost: result.emissiveIntensity = original.emissiveIntensity + amount
        }
        return result
    }
}

#if DEBUG
extension EnvironmentalMaterialConfiguration {
    enum Approval: String, Codable { case verifiedProduction, proposed, rejected }
    struct ArchitecturalCandidate {
        let assetID: String, filename: String, sha256: String
        let index: Int
        let approval: Approval = .proposed
        let lantern: Bool
        var naturalRole: EnvironmentalMaterialRole? = nil
        var maximumOverride: Float? = nil
        var isNatural: Bool { naturalRole != nil }
        func configuration(observedCount: Int) -> EnvironmentalMaterialConfiguration {
            .init(assetID: assetID, index: index, materialCount: observedCount, sha256: sha256,
                  role: naturalRole ?? .window,
                  colour: isNatural ? .baseColour : .fixed(lantern ? [1, 0.72, 0.36] : [1, 0.82, 0.55]),
                  response: .replaceWhenPositive, maximum: maximumOverride ?? (lantern ? 2 : 1.8), approval: .proposed)
        }
    }
    // All 16 former candidates were promoted to `registry` in 072D.3. The Debug preview layer is kept
    // for future proposals; listing a promoted asset here would double-bind its production slot.
    static let architecturalCandidates: [ArchitecturalCandidate] = []
    static let naturalCandidates: [ArchitecturalCandidate] = []
    static let debugCandidates: [ArchitecturalCandidate] = architecturalCandidates + naturalCandidates

}

/// Observed layout and application result only; a successful write is not visual approval.
struct ArchitecturalMaterialObservation: Codable, Equatable {
    let assetID: String
    let instanceID: UUID
    let materialIndex: Int
    var entityPath: [String] = []
    var materialType: String?
    var materialCount: Int?
    let packageSHA256: String
    var packageMatched = false
    var automaticPreviewApplied = false
    var status = "pending"
    var reason: String?
    var batch = "architecture"
}
#endif

/// Material lifetime owner, driven only by SceneLightingController and world registration events.
/// Like WorldManager, entry points are called by the builder's main-thread lifecycle.
final class EnvironmentalMaterialController {
    private enum Appearance: Equatable {
        case authored, environment(Float)
#if DEBUG
        case preview(UUID)
#endif
    }
    private final class Slot {
        weak var renderer: Entity?
        let index: Int, count: Int
        let original: PhysicallyBasedMaterial
        var configuration: EnvironmentalMaterialConfiguration?
#if DEBUG
        var architectural = false
        var natural = false
#endif
        var last: Appearance = .authored
#if DEBUG
        var preview: UUID?
#endif
        init(renderer: Entity, index: Int, count: Int, original: PhysicallyBasedMaterial,
             configuration: EnvironmentalMaterialConfiguration?) {
            self.renderer = renderer; self.index = index; self.count = count
            self.original = original; self.configuration = configuration
        }
    }
    private final class Instance {
        weak var root: Entity?
        weak var parent: Entity?
        var slots: [Slot]
        init(root: Entity, slots: [Slot]) { self.root = root; parent = root.parent; self.slots = slots }
    }
    private var instances: [UUID: Instance] = [:]
    /// Weather leaves instances this owner manages alone, so the two never write the same materials.
    func isManaging(_ id: UUID) -> Bool { instances[id] != nil }
    private(set) var isSessionActive = false
#if DEBUG
    private final class CandidateRegistration {
        weak var root: Entity?
        weak var parent: Entity?
        let assetID: String, url: URL
        init(root: Entity, assetID: String, url: URL) {
            self.root = root; parent = root.parent; self.assetID = assetID; self.url = url
        }
    }
    // Weak registration metadata only, not a second authored material cache.
    let localizedLights = LocalizedLightBindings()
    private var candidateRegistrations: [UUID: CandidateRegistration] = [:]
    private(set) var architecturalPreviewEnabled = false
    private(set) var naturalPreviewEnabled = false
    private(set) var architecturalObservations: [UUID: ArchitecturalMaterialObservation] = [:]
    private var rejectedArchitecturalAssets: Set<String> = []
#endif
    private var packageChecks: [String: (URL, Int?, Date?, Bool)] = [:]
    private let verify: (URL, String) -> Bool
    private(set) var levels: EnvironmentalEmissionLevels?
    private(set) var rejections: [UUID: String] = [:]
    var instanceCount: Int { instances.count }
    var bindingCount: Int { instances.values.reduce(0) { $0 + $1.slots.count } }
    private(set) var assignmentCount = 0

    init(verify: @escaping (URL, String) -> Bool = { url, expected in
        guard let data = try? Data(contentsOf: url) else { return false }
        return SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined() == expected
    }) { self.verify = verify }

    func beginSession() { isSessionActive = true }
    func endSession() {
        isSessionActive = false
        removeAll(); levels = nil
#if DEBUG
        architecturalPreviewEnabled = false
        naturalPreviewEnabled = false
        rejectedArchitecturalAssets.removeAll()
        localizedLights.endSession()
#endif
    }

    private func packageMatches(_ config: EnvironmentalMaterialConfiguration, url: URL, filename: String? = nil) -> Bool {
        guard url.lastPathComponent == (filename ?? config.assetID + ".usdz") else { return false }
        let metadata = try? url.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey])
        if let cached = packageChecks[config.assetID], cached.0 == url,
           cached.1 == metadata?.fileSize, cached.2 == metadata?.contentModificationDate { return cached.3 }
        let valid = verify(url, config.sha256)
        packageChecks[config.assetID] = (url, metadata?.fileSize, metadata?.contentModificationDate, valid)
        return valid
    }

    func register(_ root: Entity, instanceID: UUID, assetID: String, url: URL) {
        guard isSessionActive, root.parent != nil, let identity = root.components[LocalModelComponent.self],
              identity.instanceID == instanceID, identity.catalogAssetID == assetID else { return }
#if DEBUG
        defer {
            localizedLights.register(root, instanceID: instanceID, assetID: assetID, url: url)
            if EnvironmentalMaterialConfiguration.debugCandidates.contains(where: { $0.assetID == assetID }) {
                candidateRegistrations[instanceID] = CandidateRegistration(root: root, assetID: assetID, url: url)
                if candidateEnabled(assetID) { bindArchitectural(instanceID) }
            }
        }
#endif
        if let existing = instances[instanceID], existing.root === root { return }
        remove(instanceID)
        let configs = EnvironmentalMaterialConfiguration.registry.filter { $0.assetID == assetID }
        guard let contract = configs.first else { return }
        guard packageMatches(contract, url: url, filename: contract.filename) else { reject(instanceID, "Package identity changed; selectors need revalidation"); return }
        guard let model = root.components[ModelComponent.self], contract.materialCount.map({ model.materials.count == $0 }) ?? true else {
            reject(instanceID, "Root material layout differs from verified contract"); return
        }
        var slots: [Slot] = []
        for config in configs {
            guard model.materials.indices.contains(config.index), let material = model.materials[config.index] as? PhysicallyBasedMaterial else {
                reject(instanceID, "Verified slot is missing or not PhysicallyBasedMaterial"); return
            }
            slots.append(Slot(renderer: root, index: config.index, count: model.materials.count,
                              original: material, configuration: config))
        }
        let record = Instance(root: root, slots: slots)
        instances[instanceID] = record
        update(record)
    }

    func apply(_ levels: EnvironmentalEmissionLevels?) {
        guard isSessionActive else { return }
        self.levels = levels
#if DEBUG
        localizedLights.apply(levels)
#endif
        for (id, record) in Array(instances) {
            guard let root = record.root, let parent = record.parent, root.parent === parent else { remove(id); continue }
#if DEBUG
            if levels == nil { record.slots.forEach { $0.preview = nil } }
#endif
            let valid = record.slots.allSatisfy { slot in
                guard let renderer = slot.renderer, let component = renderer.components[ModelComponent.self] else { return false }
                return component.materials.count == slot.count && component.materials.indices.contains(slot.index)
                    && component.materials[slot.index] is PhysicallyBasedMaterial
            }
            guard valid else {
#if DEBUG
                var observation = architecturalObservations[id]
#endif
                remove(id); reject(id, "Runtime material layout changed; override disabled")
#if DEBUG
                if observation != nil {
                    observation?.status = "rejected"; observation?.reason = "Observed runtime material layout changed"
                    observation?.automaticPreviewApplied = false
                    architecturalObservations[id] = observation
                }
#endif
                continue
            }
            update(record)
#if DEBUG
            if architecturalObservations[id] != nil {
                // Read first: the optional-chain write below needs exclusive access to the dictionary.
                let applied = candidateEnabled(architecturalObservations[id]?.assetID ?? "") && levels != nil && record.slots.contains { $0.architectural }
                architecturalObservations[id]?.automaticPreviewApplied = applied
            }
            if levels == nil {
                record.slots.removeAll { $0.configuration == nil }
                if record.slots.isEmpty { instances.removeValue(forKey: id) }
            }
#endif
        }
    }

    func remove(_ id: UUID) {
#if DEBUG
        localizedLights.remove(id)
        candidateRegistrations.removeValue(forKey: id)
        architecturalObservations.removeValue(forKey: id)
#endif
        if let record = instances.removeValue(forKey: id) { restore(record) }
        rejections.removeValue(forKey: id)
    }

    /// Clear keeps the active lighting levels; new/restored instances inherit them immediately.
    func removeAll() {
        for record in instances.values { restore(record) }
        instances.removeAll(); rejections.removeAll()
#if DEBUG
        candidateRegistrations.removeAll(); architecturalObservations.removeAll()
        localizedLights.removeAll()
#endif
    }

    private func reject(_ id: UUID, _ reason: String) {
        rejections[id] = reason
#if DEBUG
        print("ENVIRONMENT-MATERIAL \(id): \(reason)")
#endif
    }

    private func appearance(for slot: Slot) -> Appearance {
#if DEBUG
        if let preview = slot.preview { return .preview(preview) }
#endif
        guard let config = slot.configuration, let levels else { return .authored }
        let strength = levels.value(for: config.role)
        return strength > 0 ? .environment(strength) : .authored
    }

    private func update(_ record: Instance) {
        // Group only cached bindings, never traverse the scene. Batch a root's slot changes.
        var groups: [ObjectIdentifier: [Slot]] = [:]
        for slot in record.slots {
            if let entity = slot.renderer { groups[ObjectIdentifier(entity), default: []].append(slot) }
        }
        for slots in groups.values {
            guard let renderer = slots.first?.renderer, var model = renderer.components[ModelComponent.self],
                  slots.allSatisfy({ $0.count == model.materials.count && model.materials.indices.contains($0.index)
                      && model.materials[$0.index] is PhysicallyBasedMaterial }) else { continue }
            var changed = false
            for slot in slots {
                let state = appearance(for: slot)
                guard state != slot.last else { continue }
                var material = slot.original
                switch state {
                case .authored: break
                case .environment(let strength):
                    if let config = slot.configuration { material = config.material(from: slot.original, strength: strength) }
#if DEBUG
                case .preview:
                    material.emissiveColor = .init(color: .magenta); material.emissiveIntensity = 2
#endif
                }
                model.materials[slot.index] = material
                slot.last = state; changed = true
            }
            if changed { renderer.components.set(model); assignmentCount += 1 }
        }
    }

    private func restore(_ record: Instance) {
        for slot in record.slots {
#if DEBUG
            slot.preview = nil
#endif
        }
        // Derive from authored state, not the currently modified values.
        let saved = levels; levels = nil
        update(record)
        levels = saved
    }

#if DEBUG
    private func candidateEnabled(_ assetID: String) -> Bool {
        guard let candidate = EnvironmentalMaterialConfiguration.debugCandidates.first(where: { $0.assetID == assetID }) else { return false }
        return candidate.isNatural ? naturalPreviewEnabled : architecturalPreviewEnabled
    }

    func setArchitecturalPreview(_ enabled: Bool) {
        guard isSessionActive else { return }
        architecturalPreviewEnabled = enabled
        refreshCandidatePreview(enabled, natural: false)
    }

    func setNaturalPreview(_ enabled: Bool) {
        guard isSessionActive else { return }
        naturalPreviewEnabled = enabled
        refreshCandidatePreview(enabled, natural: true)
    }

    private func refreshCandidatePreview(_ enabled: Bool, natural: Bool) {
        if enabled {
            for id in Array(candidateRegistrations.keys) { bindArchitectural(id) }
        } else {
            for (id, record) in Array(instances) { removeArchitecturalSlots(record, id: id, natural: natural) }
            for id in Array(architecturalObservations.keys) where (architecturalObservations[id]?.batch == "natural") == natural {
                architecturalObservations[id]?.automaticPreviewApplied = false
            }
        }
    }

    private func removeArchitecturalSlots(_ record: Instance, id: UUID, natural: Bool? = nil) {
        let candidates = record.slots.filter { slot in slot.architectural && (natural.map { slot.natural == $0 } ?? true) }
        for slot in candidates { slot.preview = nil; slot.configuration = nil }
        update(record) // Restore only candidates; production slots keep the active profile.
        record.slots.removeAll { slot in slot.architectural && (natural.map { slot.natural == $0 } ?? true) }
        if record.slots.isEmpty { instances.removeValue(forKey: id) }
    }

    /// A visual mismatch rejects this candidate asset for the rest of the builder session.
    func rejectArchitectural(_ id: UUID) {
        guard let assetID = candidateRegistrations[id]?.assetID else { return }
        rejectedArchitecturalAssets.insert(assetID)
        for (otherID, registration) in candidateRegistrations where registration.assetID == assetID {
            if let record = instances[otherID] { removeArchitecturalSlots(record, id: otherID) }
            architecturalObservations[otherID]?.status = "rejected"
            architecturalObservations[otherID]?.reason = "Tester rejected the visual region for this session"
            architecturalObservations[otherID]?.automaticPreviewApplied = false
        }
    }

    private func bindArchitectural(_ id: UUID) {
        guard let registration = candidateRegistrations[id], let root = registration.root,
              let parent = registration.parent, root.parent === parent,
              let identity = root.components[LocalModelComponent.self], identity.instanceID == id,
              identity.catalogAssetID == registration.assetID else { remove(id); return }
        guard let candidate = EnvironmentalMaterialConfiguration.debugCandidates.first(where: { $0.assetID == registration.assetID }) else { return }
        guard candidateEnabled(candidate.assetID) else { return }
        if instances[id]?.slots.contains(where: { $0.architectural }) == true { return }
        var observation = ArchitecturalMaterialObservation(assetID: candidate.assetID, instanceID: id,
            materialIndex: candidate.index, packageSHA256: candidate.sha256)
        observation.batch = candidate.isNatural ? "natural" : "architecture"
        defer { architecturalObservations[id] = observation }
        guard !rejectedArchitecturalAssets.contains(candidate.assetID) else {
            observation.status = "rejected"; observation.reason = "Tester rejected this candidate for this session"; return
        }
        // This is only a package-checked Debug experiment; the observed count is not an approved layout.
        let config = candidate.configuration(observedCount: root.components[ModelComponent.self]?.materials.count ?? 0)
        guard packageMatches(config, url: registration.url, filename: candidate.filename) else {
            observation.status = "rejected"; observation.reason = "Package identity mismatch"; return
        }
        observation.packageMatched = true
        guard let model = root.components[ModelComponent.self] else {
            observation.status = "rejected"; observation.reason = "Proposed root renderer missing"; return
        }
        observation.materialCount = model.materials.count
        guard model.materials.indices.contains(candidate.index) else {
            observation.status = "rejected"; observation.reason = "Proposed index unavailable; no fallback"; return
        }
        observation.materialType = String(reflecting: type(of: model.materials[candidate.index]))
        guard let material = model.materials[candidate.index] as? PhysicallyBasedMaterial else {
            observation.status = "rejected"; observation.reason = "Unsupported material type"; return
        }
        let record = instances[id] ?? Instance(root: root, slots: [])
        if let existing = record.slots.first(where: { $0.renderer === root && $0.index == candidate.index }) {
            guard existing.count == model.materials.count else {
                observation.status = "rejected"; observation.reason = "Observed layout changed"; return
            }
            // An explicit inspector override may already own this slot. Reuse its genuine baseline.
            existing.configuration = config; existing.architectural = true; existing.natural = candidate.isNatural
        } else {
            let slot = Slot(renderer: root, index: candidate.index, count: model.materials.count,
                            original: material, configuration: config)
            slot.architectural = true; slot.natural = candidate.isNatural; record.slots.append(slot)
        }
        instances[id] = record; update(record)
        observation.automaticPreviewApplied = levels != nil
    }

    func architecturalReport() throws -> String {
        let encoder = JSONEncoder(); encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return String(decoding: try encoder.encode(architecturalObservations.values.filter { $0.batch == "architecture" }.sorted { $0.instanceID.uuidString < $1.instanceID.uuidString }), as: UTF8.self)
    }

    func naturalReport() throws -> String {
        let encoder = JSONEncoder(); encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return String(decoding: try encoder.encode(architecturalObservations.values.filter { $0.batch == "natural" }.sorted { $0.instanceID.uuidString < $1.instanceID.uuidString }), as: UTF8.self)
    }

    func beginPreview(root: Entity, renderer: Entity, index: Int, instanceID: UUID) throws -> UUID {
        guard isSessionActive else { throw RuntimeMaterialProbeError.inactiveInstance }
        guard let model = renderer.components[ModelComponent.self], model.materials.indices.contains(index),
              let original = model.materials[index] as? PhysicallyBasedMaterial else { throw RuntimeMaterialProbeError.unsupportedMaterial }
        if let previous = instances[instanceID], previous.root !== root { remove(instanceID) }
        let record = instances[instanceID] ?? Instance(root: root, slots: [])
        let slot: Slot
        if let existing = record.slots.first(where: { $0.renderer === renderer && $0.index == index }) {
            guard existing.count == model.materials.count else { throw RuntimeMaterialProbeError.changedMaterialType }
            slot = existing
        }
        else {
            slot = Slot(renderer: renderer, index: index, count: model.materials.count, original: original, configuration: nil)
            record.slots.append(slot)
        }
        let token = UUID(); slot.preview = token; instances[instanceID] = record
        update(record)
        return token
    }

    func hasPreview(_ token: UUID) -> Bool { instances.values.contains { $0.slots.contains { $0.preview == token } } }

    func endPreview(_ token: UUID) {
        for (id, record) in Array(instances) {
            for slot in record.slots where slot.preview == token { slot.preview = nil }
            update(record)
            record.slots.removeAll { $0.configuration == nil && $0.preview == nil }
            if record.slots.isEmpty { instances.removeValue(forKey: id) }
        }
    }
#endif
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

    static let candidateIDs: Set<String> = [
        "log_cabin", "beach_hut", "fishing_shack", "windmill", "dock", "lighthouse",
        "watch_tower", "fishing_boat", "pirate_ship", "boiling_magical_springs",
        "swampy_green_bubbling_water", "jellyfish", "large_mushroom", "mushrooms", "coral", "volcano_island"
    ]
    static let inspectableIDs = pilotIDs.union(candidateIDs)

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
        guard inspectableIDs.contains(assetID) else { return }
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

/// Value-only observations. Unknown answers remain explicit; recording never approves a selector.
struct RuntimeMaterialFinding: Codable, Equatable {
    var assetID: String
    var instanceID: UUID
    var entityPath: [String]
    var childIndices: [Int]
    var materialIndex: Int
    var materialType: String
    var previewSupported: Bool
    var visibleRegion: String
    var isolated: String
    var unrelatedGeometry: String
    var animationFunctional: String
    var phase: String
    var architecturalObservation: ArchitecturalMaterialObservation? = nil
    var naturalObservation: ArchitecturalMaterialObservation? = nil
    var visualDecision: String = "pending"
    var correctAfterRestoration: String = "Not checked"
}

@MainActor
final class RuntimeMaterialReports: ObservableObject {
    @Published private(set) var findings: [RuntimeMaterialFinding] = []
    func record(_ finding: RuntimeMaterialFinding) {
        findings.removeAll {
            $0.instanceID == finding.instanceID && $0.entityPath == finding.entityPath &&
            $0.materialIndex == finding.materialIndex && $0.phase == finding.phase
        }
        findings.append(finding)
        // Session-local metadata only. Bound retained observations; no entities or materials retained.
        if findings.count > 256 { findings.removeFirst(findings.count - 256) }
    }
    func clear() { findings.removeAll() }
    func json() throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return String(decoding: try encoder.encode(findings), as: UTF8.self)
    }
}

/// A single explicit slot experiment, never an automatic environmental-emission policy.
/// Weak entities and value-copy PBR edits keep the template/other copies untouched.
@MainActor
final class RuntimeMaterialProbe: ObservableObject {
    @Published private(set) var activeInstanceID: UUID?
    @Published private(set) var message = "Choose a runtime slot. Only the five documented pilot slots have verified part mappings."
    private weak var root: Entity?
    private weak var owner: EnvironmentalMaterialController?
    private var previewToken: UUID?

    func preview(_ selector: RuntimeMaterialSelector, instanceID: UUID, manager: WorldManager) throws {
        reset()
        guard let record = manager.record(for: instanceID), RuntimeMaterialDiagnostics.inspectableIDs.contains(record.catalogAssetID),
              let root = record.entity, root.parent === manager.buildRoot else { throw RuntimeMaterialProbeError.inactiveInstance }
        let renderer = try RuntimeMaterialDiagnostics.resolve(selector, in: root)
        let controller = manager.environmentalMaterials
        previewToken = try controller.beginPreview(root: root, renderer: renderer, index: selector.index, instanceID: instanceID)
        self.root = root; owner = controller
        activeInstanceID = instanceID
        message = "Temporary slot preview; closing restores the current environmental appearance. Check the other copy stays unchanged."
    }

    func reset() {
        if let previewToken { owner?.endPreview(previewToken) }
        previewToken = nil; owner = nil; root = nil; activeInstanceID = nil
        message = "Current environmental appearance restored (authored material in Default)."
    }

    func prune(using manager: WorldManager) {
        guard let id = activeInstanceID else { return }
        guard let previewToken, owner?.hasPreview(previewToken) == true else { reset(); return }
        guard let root, manager.entity(for: id) === root, root.parent === manager.buildRoot else {
            reset(); return
        }
    }
}
#endif
#if DEBUG
/// Registration/lifetime bindings, not a second lighting controller. No clock, timer or scene search.
final class LocalizedLightBindings {
    struct Configuration {
        let assetID: String, sha256: String
        let localPosition: SIMD3<Float>
        let maximumLumens: Float, radiusMeters: Float
        let role: EnvironmentalMaterialRole
        var blockedReason: String? = nil
    }
    static let configurations: [Configuration] = [
        .init(assetID: "campfire", sha256: "4fe2d54e9529d5e3aa32364e72e1c3b4be31b3b5a1ef66234f41354686926641",
              localPosition: [0.00002, 0.00070, 0], maximumLumens: 90, radiusMeters: 0.35, role: .flame),
        .init(assetID: "dock", sha256: "9753bfcc1be58e9728d921e0c3d57155572f94b2deb0f8ff7ea7d40e49a8b409",
              localPosition: [0.00535, 0.004325, 0.00115], maximumLumens: 35, radiusMeters: 0.30, role: .window),
        .init(assetID: "watch_tower", sha256: "06006aae72ac5433b0a16ee76c94ea269fe2b16725e50919bd0407b5d2a0ae3a",
              localPosition: [0.001524, 0.00810, -0.00132], maximumLumens: 30, radiusMeters: 0.30, role: .window),
        .init(assetID: "lighthouse", sha256: "fa0f87260659d1992bce982d4c1f616524797df725f4152a81e1c60a5bc8df11",
              localPosition: [0, 0.009635, 0], maximumLumens: 120, radiusMeters: 0.6, role: .searchlight)
    ]
    /// 072E.1: the spotlight follows the evaluated `root/searchBeam` joint of the placed ModelEntity.
    /// No second clock: pose, visibility (skeletal scale) and pause all come from the asset's own clip.
    enum Searchlight {
        static let jointSuffix = "searchBeam"
        /// Beam mesh in joint space runs from the pivot to (0.008, -0.00115, 0): +X, tilted slightly down.
        static let beamDirection = simd_normalize(SIMD3<Float>(0.008, -0.00115, 0))
        /// The clip hides the beam with scale 0 for 270 of its 300 seconds.
        static let visibleScale: Float = 0.05
        static let innerAngleDegrees: Float = 8, outerAngleDegrees: Float = 18
    }
    private final class Binding {
        weak var root: Entity?
        weak var parent: Entity?
        let config: Configuration
        let rejection: String?
        var light: Entity?
        var beamJoint: (root: Int, beam: Int)?
        var beamVisible = false
        var beamYawDegrees: Float?
        init(root: Entity, config: Configuration, rejection: String?) {
            self.root = root; parent = root.parent; self.config = config; self.rejection = rejection
        }
    }
    struct Observation: Codable {
        let instanceID: UUID, assetID: String
        let localPosition: [Float]
        let worldPosition: [Float]?
        let active: Bool
        let lumens: Float
        let radiusMeters: Float
        let reason: String?
        var beamVisible: Bool? = nil
        var beamYawDegrees: Float? = nil
    }
    private var bindings: [UUID: Binding] = [:]
    private var levels: EnvironmentalEmissionLevels?
    private var camera: simd_float4x4?
    private var lastSample: TimeInterval?
    private(set) var enabled = false
    private(set) var budget = 3
    private let verify: (URL, String) -> Bool
    // Finite cache: only the four pinned configurations can reach this function.
    private var packageChecks: [String: (URL, Int?, Date?, Bool)] = [:]
    var activeCount: Int { bindings.values.filter { $0.light != nil }.count }
    var registeredCount: Int { bindings.count }
    var activeInstanceIDs: Set<UUID> { Set(bindings.compactMap { $0.value.light == nil ? nil : $0.key }) }

    init(verify: @escaping (URL, String) -> Bool = { url, expected in
        guard let data = try? Data(contentsOf: url) else { return false }
        return SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined() == expected
    }) { self.verify = verify }

    func register(_ root: Entity, instanceID: UUID, assetID: String, url: URL) {
        guard let config = Self.configurations.first(where: { $0.assetID == assetID }), root.parent != nil,
              let identity = root.components[LocalModelComponent.self], identity.instanceID == instanceID,
              identity.catalogAssetID == assetID else { return }
        if bindings[instanceID]?.root === root { return }
        remove(instanceID)
        let metadata = try? url.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey])
        let valid: Bool
        if let previous = packageChecks[assetID], previous.0 == url,
           previous.1 == metadata?.fileSize, previous.2 == metadata?.contentModificationDate {
            valid = previous.3
        } else {
            valid = url.lastPathComponent == assetID + ".usdz" && verify(url, config.sha256)
            packageChecks[assetID] = (url, metadata?.fileSize, metadata?.contentModificationDate, valid)
        }
        // The three supported exports use metersPerUnit=1 and identity USD root transforms.
        // Fail if importer geometry no longer contains the authored source location.
        let bounds = root.visualBounds(relativeTo: root)
        let p = config.localPosition
        let contains = (0..<3).allSatisfy { bounds.min[$0].isFinite && bounds.max[$0].isFinite && p[$0] >= bounds.min[$0] - 0.00001 && p[$0] <= bounds.max[$0] + 0.00001 }
        var reason = !valid ? "Package identity mismatch" : (config.blockedReason ?? (contains ? nil : "Authored light origin outside imported bounds"))
        var joints: (root: Int, beam: Int)?
        if reason == nil, config.role == .searchlight {
            // Fail closed: without the evaluated joint there is no synchronized spotlight, and no fallback.
            let names = (root as? ModelEntity)?.jointNames ?? []
            if let beam = names.firstIndex(where: { $0 == "root/" + Searchlight.jointSuffix || $0.hasSuffix("/" + Searchlight.jointSuffix) }),
               let parent = names.firstIndex(where: { $0 == "root" }) {
                joints = (parent, beam)
            } else {
                reason = "Spotlight disabled: root ModelEntity exposes no root/searchBeam joint (\(names.count) joints)"
            }
        }
        let binding = Binding(root: root, config: config, rejection: reason)
        binding.beamJoint = joints
        bindings[instanceID] = binding
        refresh()
    }

    func setEnabled(_ value: Bool) { enabled = value; refresh() }
    func setBudget(_ value: Int) { budget = min(3, max(0, value)); refresh() }
    func apply(_ value: EnvironmentalEmissionLevels?) { levels = value; refresh() }

    /// Reuse the existing AR update callback at <=4 Hz. Only registered sources are inspected.
    func updateCamera(_ transform: simd_float4x4, timestamp: TimeInterval) {
        guard enabled, levels != nil, timestamp.isFinite,
              (0..<4).allSatisfy({ column in (0..<4).allSatisfy { transform[column][$0].isFinite } }) else { return }
        syncSearchlights() // Every frame, but only lighthouse bindings: follows the clip without lag.
        if let lastSample, timestamp >= lastSample, timestamp - lastSample < 0.25 { return }
        camera = transform; lastSample = timestamp; refresh()
    }

    private func strength(_ binding: Binding) -> Float {
        let value = levels?.value(for: binding.config.role) ?? 0
        return value.isFinite ? min(1, max(0, value)) : 0
    }
    /// Reads the clip's current pose; when paused it holds the same phase, so the light holds too.
    private func searchlightPose(_ binding: Binding) -> (position: SIMD3<Float>, orientation: simd_quatf, visible: Bool)? {
        guard let joints = binding.beamJoint, let model = binding.root as? ModelEntity else { return nil }
        let transforms = model.jointTransforms
        guard transforms.indices.contains(joints.root), transforms.indices.contains(joints.beam) else { return nil }
        // Joint transforms are relative to the parent joint; the skeleton root sits at the model origin.
        let parent = transforms[joints.root], beam = transforms[joints.beam]
        let matrix = parent.matrix * beam.matrix
        let position = SIMD3<Float>(matrix.columns.3.x, matrix.columns.3.y, matrix.columns.3.z)
        let rotation = parent.rotation * beam.rotation
        let scale = min(beam.scale.x, beam.scale.y, beam.scale.z) * min(parent.scale.x, parent.scale.y, parent.scale.z)
        let aim = rotation.act(Searchlight.beamDirection)
        guard (0..<3).allSatisfy({ position[$0].isFinite && aim[$0].isFinite }), simd_length(aim) > 0 else { return nil }
        // SpotLight shines down its local -Z axis.
        return (position, simd_quatf(from: [0, 0, -1], to: simd_normalize(aim)), scale > Searchlight.visibleScale)
    }

    private func syncSearchlights() {
        for binding in bindings.values where binding.beamJoint != nil {
            guard let pose = searchlightPose(binding) else { binding.beamVisible = false; continue }
            binding.beamVisible = pose.visible
            let aim = pose.orientation.act([0, 0, -1])
            binding.beamYawDegrees = atan2(-aim.z, aim.x) * 180 / .pi
            guard let light = binding.light as? SpotLight else { continue }
            light.position = pose.position; light.orientation = pose.orientation
            light.light.intensity = pose.visible ? binding.config.maximumLumens * strength(binding) : 0
        }
    }

    private func isEnabled(_ root: Entity) -> Bool {
        var node: Entity? = root
        while let current = node {
            if !current.isEnabled { return false }
            node = current.parent
        }
        return true
    }

    private func refresh() {
        for (id, binding) in Array(bindings) {
            guard let root = binding.root, let parent = binding.parent, root.parent === parent,
                  let identity = root.components[LocalModelComponent.self], identity.instanceID == id,
                  identity.catalogAssetID == binding.config.assetID else { remove(id); continue }
        }
        var ranked: [(UUID, Bool, Float)] = []
        if enabled, levels != nil, let camera {
            let origin = SIMD3<Float>(camera.columns.3.x, camera.columns.3.y, camera.columns.3.z)
            let forward = -SIMD3<Float>(camera.columns.2.x, camera.columns.2.y, camera.columns.2.z)
            for (id, binding) in bindings {
                guard binding.rejection == nil, let root = binding.root, isEnabled(root), strength(binding) > 0 else { continue }
                let delta = root.convert(position: binding.config.localPosition, to: nil) - origin
                let distance = simd_length(delta)
                guard distance.isFinite, distance <= 2 else { continue }
                ranked.append((id, simd_dot(delta, forward) >= 0, distance))
            }
        }
        ranked.sort {
            if $0.1 != $1.1 { return $0.1 && !$1.1 }
            if $0.2 != $1.2 { return $0.2 < $1.2 }
            return $0.0.uuidString < $1.0.uuidString
        }
        let selected = Set(ranked.prefix(budget).map { $0.0 })
        for (id, binding) in bindings {
            guard selected.contains(id), let root = binding.root else {
                binding.light?.removeFromParent(); binding.light = nil; continue
            }
            if binding.beamJoint != nil {
                let light: SpotLight
                if let existing = binding.light as? SpotLight { light = existing }
                else {
                    light = SpotLight(); light.name = "debug-local-light-searchlight"
                    light.components.set(NonSelectableComponent())
                    light.position = binding.config.localPosition
                    root.addChild(light); binding.light = light
                }
                light.setScale(SIMD3<Float>(repeating: 1), relativeTo: nil)
                light.light.color = UIColor(red: 1, green: 0.9, blue: 0.7, alpha: 1)
                light.light.innerAngleInDegrees = Searchlight.innerAngleDegrees
                light.light.outerAngleInDegrees = Searchlight.outerAngleDegrees
                light.light.attenuationRadius = binding.config.radiusMeters
                syncSearchlights()
                continue
            }
            let light: PointLight
            if let existing = binding.light as? PointLight { light = existing }
            else {
                light = PointLight(); light.name = "debug-local-light-\(binding.config.assetID)"
                light.components.set(NonSelectableComponent())
                light.position = binding.config.localPosition
                root.addChild(light); binding.light = light
            }
            // RealityKit PointLight has no dynamic shadow component. Radius is expressed in meters.
            // Imported miniature normalization can multiply parent scale by hundreds.
            // Keep the emitter at its asset-local origin but the attenuation scale in world meters.
            light.setScale(SIMD3<Float>(repeating: 1), relativeTo: nil)
            light.light.color = UIColor(red: 1, green: binding.config.assetID == "campfire" ? 0.58 : 0.72, blue: 0.32, alpha: 1)
            light.light.intensity = binding.config.maximumLumens * strength(binding)
            light.light.attenuationRadius = binding.config.radiusMeters
        }
    }

    func remove(_ id: UUID) { bindings.removeValue(forKey: id)?.light?.removeFromParent() }
    func removeAll() { for binding in bindings.values { binding.light?.removeFromParent() }; bindings.removeAll() }
    func endSession() { removeAll(); enabled = false; levels = nil; camera = nil; lastSample = nil; budget = 3 }

    func report() throws -> String {
        struct Report: Codable {
            let enabled: Bool, budget: Int, active: Int
            let rendering: String
            let sources: [Observation]
        }
        let sources = bindings.map { id, binding -> Observation in
            let local = binding.config.localPosition
            let world = binding.root?.convert(position: local, to: nil)
            let lumens = (binding.light as? PointLight)?.light.intensity ?? (binding.light as? SpotLight)?.light.intensity ?? 0
            let searchlight = binding.beamJoint != nil
            return .init(instanceID: id, assetID: binding.config.assetID, localPosition: [local.x, local.y, local.z],
                         worldPosition: world.map { [$0.x, $0.y, $0.z] }, active: binding.light != nil,
                         lumens: lumens, radiusMeters: binding.config.radiusMeters,
                         reason: binding.rejection ?? (binding.light == nil ? "Disabled, zero profile, budget/distance limit, or awaiting camera sample" : nil),
                         beamVisible: searchlight ? binding.beamVisible : nil,
                         // Copy twice a few seconds apart: a changing yaw proves the joint pose is live.
                         beamYawDegrees: searchlight ? binding.beamYawDegrees : nil)
        }.sorted { $0.instanceID.uuidString < $1.instanceID.uuidString }
        let encoder = JSONEncoder(); encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return String(decoding: try encoder.encode(Report(enabled: enabled, budget: budget, active: activeCount,
            rendering: "Debug AR point-light experiment; iPhone appearance/performance pending. Camera pixels are not illuminated. Lighthouse spotlight follows the evaluated searchBeam joint (072E.1).", sources: sources)), as: UTF8.self)
    }
}
#endif
