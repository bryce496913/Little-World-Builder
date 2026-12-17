import SwiftUI
import RealityKit

struct EditView: View {
    @EnvironmentObject var worldManager: WorldManager

#if DEBUG
    @State private var showsMaterialProbe = false
#endif

    private var record: PlacedAssetRecord? {
        guard let id = worldManager.interactionState.selection?.instanceID else { return nil }
        return worldManager.record(for: id)
    }

    var body: some View {
        VStack(spacing: 12) {
            Text("Edit \(record?.displayName ?? "Object")").appText(.h2)
                .accessibilityLabel("Selected object")
                .accessibilityValue(record?.displayName ?? "No selection")
            Text("Twist or pinch the selected object, or use the controls below.")
                .appText(.paragraph, color: AppTheme.mutedText)
            HStack(spacing: 12) {
                editButton("Rotate Left", icon: "rotate.left") { rotate(clockwise: false) }
                editButton("Rotate Right", icon: "rotate.right") { rotate(clockwise: true) }
                editButton("Smaller", icon: "minus.magnifyingglass") { scale(by: 0.9) }
                editButton("Larger", icon: "plus.magnifyingglass") { scale(by: 1.1) }
            }
            HStack(spacing: 12) {
                editButton("Lower selected object", icon: "arrow.down") { worldManager.adjustSelectedHeight(.lower) }
                    .disabled(!worldManager.heightAdjustmentState.canAdjust)
                Text(heightText)
                    .appText(.paragraph)
                    .monospacedDigit()
                    .accessibilityLabel(heightAccessibilityLabel)
                editButton("Raise selected object", icon: "arrow.up") { worldManager.adjustSelectedHeight(.raise) }
                    .disabled(!worldManager.heightAdjustmentState.canAdjust)
                editButton("Undo height adjustment", icon: "arrow.uturn.backward") { worldManager.undoSelectedHeightAdjustment() }
                    .disabled(!worldManager.heightAdjustmentState.canUndo)
            }
            if let id = record?.id, worldManager.hasAnimations(instanceID: id) {
                let paused = worldManager.isAnimationPaused(instanceID: id)
                AppButton(paused ? "Resume Animation" : "Pause Animation",
                          systemImage: paused ? "play.fill" : "pause.fill", style: .secondary) {
                    worldManager.setAnimationPaused(!paused, instanceID: id)
                }
                .accessibilityLabel(paused ? "Resume animation" : "Pause animation")
                .accessibilityValue(paused ? "Paused" : "Playing")
                .accessibilityHint(worldManager.sceneAnimationsPaused
                                   ? "Sets this object's own pause. All animations are paused for the scene, so it stays still until you resume all."
                                   : "Affects only \(record?.displayName ?? "the selected object")")
                if worldManager.sceneAnimationsPaused {
                    Text("All animations are paused for the scene. This button sets this object's own pause for when you resume all.")
                        .appText(.paragraph, color: AppTheme.mutedText)
                        .multilineTextAlignment(.center)
                }
            }
#if DEBUG
            if let record, RuntimeMaterialDiagnostics.inspectableIDs.contains(record.catalogAssetID) {
                AppButton("Inspect Materials (Debug)", systemImage: "magnifyingglass") { showsMaterialProbe = true }
            }
#endif
            AppButton("Reset Height", systemImage: "arrow.counterclockwise", style: .secondary) {
                worldManager.resetSelectedHeight()
            }
            .accessibilityLabel("Reset selected object height")
            .disabled(!worldManager.heightAdjustmentState.canReset)
            HStack(spacing: 18) {
                AppButton("Done", systemImage: "checkmark", style: .secondary) {
                    worldManager.clearSelection()
                }
                .accessibilityLabel("Done editing and deselect object")
                AppButton("Delete", systemImage: "trash", style: .destructive) {
                    worldManager.removeSelected()
                }
                .accessibilityLabel("Delete selected object")
            }
        }
        .padding(16)
        .background(AppTheme.surface.opacity(0.94))
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(AppTheme.highlight, lineWidth: 1))
        .padding(.horizontal, 16)
        .padding(.bottom, 24)
#if DEBUG
        .sheet(isPresented: $showsMaterialProbe) {
            if let id = record?.id {
                RuntimeMaterialInspector(instanceID: id).environmentObject(worldManager)
            }
        }
#endif
    }

    private var heightText: String {
        guard let y = worldManager.heightAdjustmentState.currentY else { return "Height unavailable" }
        return String(format: "Height %.0f cm", y * 100)
    }

    private var heightAccessibilityLabel: String {
        guard let y = worldManager.heightAdjustmentState.currentY else { return "Height unavailable" }
        return String(format: "Height, %.0f centimetres", y * 100)
    }

    private func editButton(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon).font(.system(size: 18, weight: .bold)).frame(width: 44, height: 44)
                .background(AppTheme.accent.opacity(0.22)).clipShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityValue(record?.displayName ?? "Selected object")
    }

    private func rotate(clockwise: Bool) {
        guard let entity = record?.entity else { worldManager.clearSelection(); return }
        entity.transform = SelectionTransformEditor.rotated(entity.transform, radians: clockwise ? -.pi / 8 : .pi / 8)
        if let id = record?.id { worldManager.select(instanceID: id) }
    }

    private func scale(by factor: Float) {
        guard let entity = record?.entity else { worldManager.clearSelection(); return }
        entity.transform = SelectionTransformEditor.scaled(entity.transform, factor: factor)
        if let id = record?.id { worldManager.select(instanceID: id) }
    }
}

#if DEBUG
/// Explicitly chosen live slots only: no hard-coded USD name/index-to-part mapping.
private struct RuntimeMaterialInspector: View {
    @EnvironmentObject var worldManager: WorldManager
    @EnvironmentObject var sceneManager: SceneManager
    @Environment(\.dismiss) private var dismiss
    let instanceID: UUID
    @StateObject private var probe = RuntimeMaterialProbe()
    @State private var slots: [RuntimeMaterialSlot] = []
    @State private var errorMessage: String?
    @State private var selectedSlot: RuntimeMaterialSlot?
    @State private var visibleRegion = ""
    @State private var isolated = "Not checked"
    @State private var unrelated = "Not checked"
    @State private var animation = "Not checked"
    @State private var phase = "Placed"
    @State private var visualDecision = "pending"
    @State private var restoredCorrect = "Not checked"

    private func answer(_ title: String, value: Binding<String>) -> some View {
        Picker(title, selection: value) {
            ForEach(["Not checked", "Yes", "No", "Not applicable"], id: \.self) { Text($0) }
        }
    }

    private func recordAndCopy() {
        guard let slot = selectedSlot, let record = worldManager.record(for: instanceID),
              let entity = record.entity, entity.parent === worldManager.buildRoot else {
            errorMessage = "Instance is no longer active."; return
        }
        // Re-resolve before recording; do not label stale observations as current selectors.
        do {
            _ = try RuntimeMaterialDiagnostics.resolve(RuntimeMaterialSelector(slot), in: entity)
            sceneManager.materialReports.record(.init(
                assetID: record.catalogAssetID, instanceID: instanceID,
                entityPath: slot.entityPath, childIndices: slot.childIndices,
                materialIndex: slot.index, materialType: slot.materialType,
                previewSupported: slot.supportsEmissionPreview, visibleRegion: visibleRegion,
                isolated: isolated, unrelatedGeometry: unrelated, animationFunctional: animation, phase: phase,
                architecturalObservation: worldManager.environmentalMaterials.architecturalObservations[instanceID].flatMap { $0.batch == "architecture" ? $0 : nil },
                naturalObservation: worldManager.environmentalMaterials.architecturalObservations[instanceID].flatMap { $0.batch == "natural" ? $0 : nil },
                visualDecision: visualDecision, correctAfterRestoration: restoredCorrect))
            if ["rejected", "skip", "requires separation"].contains(visualDecision) { worldManager.environmentalMaterials.rejectArchitectural(instanceID) }
            UIPasteboard.general.string = try sceneManager.materialReports.json()
            errorMessage = "Recorded and copied session report (latest 256 observations). Copy before leaving the builder."
        } catch { errorMessage = "Selector changed or could not be reported. Reopen the inspector." }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text("Observed runtime slots. Only the five documented pilot slots have verified part mappings. Choose one to preview magenta emission, then check which visible part changes. Production owns normal appearance; previews temporarily override a slot. Default cancels previews.")
                    Text(probe.message)
                    if let errorMessage { Text(errorMessage) }
                    Button("Restore current lighting appearance") { probe.reset(); errorMessage = nil }
                }
                Section("Selector report — observations, not approval") {
                    Text("Asset: \(worldManager.record(for: instanceID)?.catalogAssetID ?? "Unavailable"); \(slots.count) discovered slots")
                    if let slot = selectedSlot { Text(slot.label).textSelection(.enabled) }
                    TextField("Visible region affected", text: $visibleRegion)
                    answer("Independently isolated", value: $isolated)
                    answer("Unrelated geometry affected", value: $unrelated)
                    answer("Animation still functional", value: $animation)
                    answer("Correct after restoration", value: $restoredCorrect)
                    Picker("Visual decision (does not approve Release)", selection: $visualDecision) {
                        ForEach(["pending", "accepted", "rejected", "skip", "requires separation"], id: \.self) { Text($0) }
                    }
                    Picker("Instance phase", selection: $phase) {
                        Text("Placed").tag("Placed")
                        Text("Restored").tag("Restored")
                    }
                    Button("Record and Copy Material Report") { recordAndCopy() }
                        .disabled(selectedSlot == nil || visibleRegion.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    Text("Reports contain tester observations and observed selectors only. No new production mapping is enabled. Session reports clear when leaving the builder.").font(.caption)
                }
                Section("Imported material slots") {
                    ForEach(slots) { slot in
                        Button {
                            probe.reset()
                            selectedSlot = slot
                            visibleRegion = ""; isolated = "Not checked"; unrelated = "Not checked"; animation = "Not checked"; visualDecision = "pending"; restoredCorrect = "Not checked"
                            guard slot.supportsEmissionPreview else {
                                errorMessage = "Unsupported material: inspection/report only."; return
                            }
                            do {
                                try probe.preview(RuntimeMaterialSelector(slot), instanceID: instanceID, manager: worldManager)
                                errorMessage = nil
                            } catch {
                                errorMessage = "Slot unavailable, ambiguous, changed, or unsupported. Original appearance retained."
                            }
                        } label: {
                            VStack(alignment: .leading) {
                                Text(slot.label)
                                Text("Child indices: \(slot.childIndices); \(slot.materialType)").font(.caption)
                                if !slot.supportsEmissionPreview { Text("Unsupported material: inspection only").font(.caption) }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Materials (Debug)")
            .toolbar { Button("Done") { probe.reset(); dismiss() } }
        }
        .onAppear {
            guard let record = worldManager.record(for: instanceID), let entity = record.entity else { return }
            slots = RuntimeMaterialDiagnostics.slots(in: entity)
            RuntimeMaterialDiagnostics.log(entity, assetID: record.catalogAssetID, stage: "debug-inspector")
        }
        .onReceive(worldManager.objectWillChange) { _ in
            // Published changes arrive before the mutation. Check registration on the next main-actor turn.
            Task { @MainActor in probe.prune(using: worldManager) }
        }
        .onReceive(sceneManager.lighting.$configuration) { _ in
            Task { @MainActor in probe.prune(using: worldManager) }
        }
        .onDisappear { probe.reset(); slots.removeAll() }
    }
}
#endif
