import Foundation
import RealityKit
import Combine
import UIKit

struct LocalModelComponent: Component { let instanceID: UUID; let catalogAssetID: String; let assetFileName: String }

final class ScenePersistenceHelper {
    static func makeWorld(from worldManager: WorldManager, now: Date = Date()) -> SavedWorld? {
        guard worldManager.buildRoot != nil else { print("World Persistence Warning: no active build root."); return nil }
        let assets = worldManager.placedAssets.values.compactMap { record -> SavedPlacedAsset? in
            guard record.entity != nil, let authored = worldManager.persistentTransform(for: record) else { print("World Persistence Warning: missing entity for \(record.id)"); return nil }
            let transform = CodableTransform(authored)
            guard transform.isFinite else { print("World Persistence Warning: non-finite transform for \(record.id)"); return nil }
#if DEBUG
            let position = transform.position
            let scale = transform.scale
            print("SAVE \(record.catalogAssetID) \(record.id)\nlocal position: x=\(position.x), y=\(position.y), z=\(position.z)\nscale: x=\(scale.x), y=\(scale.y), z=\(scale.z)")
#endif
            return SavedPlacedAsset(id:record.id,catalogAssetID:record.catalogAssetID,assetFileName:record.assetFileName,displayName:record.displayName,category:record.category,localTransform:transform)
        }.sorted { $0.id.uuidString < $1.id.uuidString }
        return SavedWorld(id:UUID(),name:"Saved World",createdAt:now,updatedAt:now,placedAssets:assets,thumbnailFileName:nil,gridConfiguration:worldManager.gridConfiguration)
    }
    @discardableResult
    static func saveWorld(using worldManager: WorldManager,
                          write: ((SavedWorld) -> Result<Void, Error>)? = nil) -> Result<Void, Error> {
        guard let world = makeWorld(from: worldManager) else { return .failure(WorldSaveError.noActiveWorld) }
        return write?(world) ?? worldManager.save(world)
    }
}

enum WorldSaveError: Error { case noActiveWorld }

enum WorldSaveFeedback: Equatable {
    case success(UUID)
    case failure(UUID)
    /// There is no island in the scene, so there is nothing to save.
    case nothingToSave(UUID)

    var attemptID: UUID {
        switch self {
        case .success(let id), .failure(let id), .nothingToSave(let id): return id
        }
    }
    var title: String {
        switch self {
        case .success: return "World saved!"
        case .failure: return "Couldn’t save your world."
        case .nothingToSave: return "Nothing to save yet."
        }
    }
    var message: String {
        switch self {
        case .success: return "Your little world is ready to explore again."
        case .failure: return "Nothing in the scene was changed. Please try saving again."
        case .nothingToSave: return "Place something on your island before saving."
        }
    }
}

/// UI state lives above the scene controls, independently of any save presentation.
@MainActor
final class WorldSaveConfirmation: ObservableObject {
    @Published private(set) var feedback: WorldSaveFeedback?
    @Published private(set) var isSaving = false
    private var dismissal: Task<Void, Never>?
    private let announce: @MainActor (String) -> Void

    init(announce: (@MainActor (String) -> Void)? = nil) {
        self.announce = announce ?? { message in
            UIAccessibility.post(notification: .announcement, argument: message)
        }
    }

    deinit { dismissal?.cancel() }

    func save(using manager: WorldManager, write: ((SavedWorld) -> Result<Void, Error>)? = nil) {
        guard !isSaving else { return }
        isSaving = true
        defer { isSaving = false }
        dismissal?.cancel()
        dismissal = nil
        feedback = nil
        let attemptID = UUID()
        // The existing write is synchronous. Only its completed result can publish feedback.
        let result = ScenePersistenceHelper.saveWorld(using: manager, write: write)
        let visibleSeconds: UInt64
        switch result {
        case .success:
            feedback = .success(attemptID)
            visibleSeconds = 3
        case .failure(let error) where (error as? WorldSaveError) == .noActiveWorld:
            feedback = .nothingToSave(attemptID)
            visibleSeconds = 5
        case .failure:
            feedback = .failure(attemptID)
            visibleSeconds = 5
        }
        dismissal = Task { [weak self] in
            do { try await Task.sleep(nanoseconds: visibleSeconds * 1_000_000_000) }
            catch { return }
            self?.dismiss(attemptID: attemptID)
        }
        if let feedback { announce(feedback.title + " " + feedback.message) }
    }

    func dismissSuccess(attemptID: UUID) {
        guard feedback == .success(attemptID) else { return }
        feedback = nil
    }

    /// Clears the banner for this attempt, success or failure, unless a newer attempt replaced it.
    func dismiss(attemptID: UUID) {
        guard feedback?.attemptID == attemptID else { return }
        feedback = nil
    }
}
