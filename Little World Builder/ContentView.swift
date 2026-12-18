//
//  ContentView.swift
//  Little World Builder
//
//  Created by Bryce on 3/11/21.
//

import SwiftUI


struct ContentView: View {
    @EnvironmentObject var placementSettings: PlacementSettings
    @EnvironmentObject var modelsViewModel: ModelsViewModel
    @EnvironmentObject var sceneManager: SceneManager
    @EnvironmentObject var worldManager: WorldManager
    @Environment(\.dismiss) private var dismiss

    @StateObject private var saveConfirmation = WorldSaveConfirmation()
    @State private var selectedControlMode: Int = 0
    @State private var isControlsVisible: Bool = true
    @State private var showBrowse: Bool = false
    var body: some View {
        ZStack(alignment: .bottom) {
            ARViewContainer()

            VStack(alignment: .trailing, spacing: 12) {
                ARTopBar(onMenu: { dismiss() })
                SceneLightingControl(lighting: sceneManager.lighting)
                    .padding(.horizontal, 16)
                if let feedback = saveConfirmation.feedback {
                    WorldSaveBanner(feedback: feedback)
                        .padding(.horizontal, 16)
                }
                Spacer(minLength: 0)
            }

            if self.placementSettings.selectedModel != nil || self.worldManager.pendingWorldForPlacement != nil {
                PlacementView()
            } else if self.worldManager.interactionState.selection != nil {
                EditView()
            } else {
                ControlView(selectControlMode: $selectedControlMode, isControlsVisible: $isControlsVisible, showBrowse: $showBrowse)
            }
        }
        .environmentObject(saveConfirmation)
        .background(AppTheme.background)
        .edgesIgnoringSafeArea(.all)
        .navigationBarHidden(true)
        .onAppear {
            self.modelsViewModel.fetchData()
        }
        .onDisappear {
#if DEBUG
            self.sceneManager.materialReports.clear()
#endif
            self.sceneManager.lighting.endSession()
            self.worldManager.clearSelection()
            self.worldManager.resetBuilderSessionAnimationState()
        }
    }
}

struct ARTopBar: View {
    let onMenu: () -> Void

    var body: some View {
        HStack {
            Button(action: onMenu) {
                HStack(spacing: 8) {
                    Image(systemName: "chevron.left")
                    Text("Menu").appText(.h3)
                }
                .padding(.horizontal, 14)
                .frame(height: 44)
                .background(AppTheme.surface.opacity(0.92))
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(AppTheme.accent, lineWidth: 1))
            }
            .buttonStyle(.plain)
            Spacer()
            Text("Create World").appText(.h1)
                .padding(.horizontal, 14)
                .frame(height: 44)
                .background(AppTheme.surface.opacity(0.92))
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .padding(.top, 48)
        .padding(.horizontal, 16)
    }
}

struct ContentView_Previews: PreviewProvider {
    static var previews: some View {
        ContentView()
            .environmentObject(PlacementSettings())
            .environmentObject(SessionSettings())
            .environmentObject(SceneManager())
            .environmentObject(ModelsViewModel())
            .environmentObject(WorldManager())
    }
}

private struct WorldSaveBanner: View {
    let feedback: WorldSaveFeedback

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(feedback.title).font(.headline)
            Text(feedback.message).font(.subheadline)
        }
        .foregroundStyle(AppTheme.text)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(AppTheme.surface.opacity(0.98))
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(AppTheme.highlight, lineWidth: 1))
        .accessibilityElement(children: .combine)
        .allowsHitTesting(false)
    }
}

/// Always available, independently of object selection or animation pause.
private struct SceneLightingControl: View {
    @ObservedObject var lighting: SceneLightingController
#if DEBUG
    @EnvironmentObject var worldManager: WorldManager
#endif

    private var selection: String {
        switch lighting.configuration {
        case .default: return "Default"
        case .automatic: return "Auto — Follow iPhone Time"
        case .manual(let time): return "Manual — \(time.rawValue)"
#if DEBUG
        case .warmTest: return "Warm Test (Debug)"
#endif
        }
    }

    private var architecturalLabel: String {
#if DEBUG
        return (lighting.architecturalPreviewEnabled ? " · Architecture Preview" : "")
            + (lighting.naturalPreviewEnabled ? " · Natural Preview" : "")
            + (lighting.localizedPreviewEnabled ? " · Local Lights" : "")
#else
        return ""
#endif
    }

    var body: some View {
        Menu {
            Button("Default", action: lighting.reset)
            Button("Auto — Follow iPhone Time") { lighting.apply(.automatic) }
            Menu("Manual") {
                ForEach(SceneTimeOfDay.allCases, id: \.self) { time in
                    Button(time.rawValue) { lighting.apply(.manual(time)) }
                }
            }
#if DEBUG
            Toggle("Preview Localized Lighting (Debug)", isOn: Binding(
                get: { lighting.localizedPreviewEnabled }, set: { lighting.setLocalizedPreview($0) }))
            Picker("Active local-light budget", selection: Binding(
                get: { lighting.localizedLightBudget }, set: { lighting.setLocalizedLightBudget($0) })) {
                ForEach(0...3, id: \.self) { Text("\($0) local lights").tag($0) }
            }
            Button("Copy Localized Lighting Diagnostics (Debug)") {
                if let report = try? worldManager.environmentalMaterials.localizedLights.report() {
                    UIPasteboard.general.string = report
                }
            }
            Button("Warm Test (Debug)") { lighting.apply(.warmTest) }
            Toggle("Preview Architectural Illumination (Debug)", isOn: Binding(
                get: { lighting.architecturalPreviewEnabled },
                set: { lighting.setArchitecturalPreview($0) }))
            Toggle("Preview Natural & Magical Illumination (Debug)", isOn: Binding(
                get: { lighting.naturalPreviewEnabled },
                set: { lighting.setNaturalPreview($0) }))
            Button("Copy Natural & Magical Runtime Report (Debug)") {
                if let report = try? worldManager.environmentalMaterials.naturalReport() {
                    UIPasteboard.general.string = report
                }
            }
            Button("Copy Architectural Runtime Report (Debug)") {
                if let report = try? worldManager.environmentalMaterials.architecturalReport() {
                    UIPasteboard.general.string = report
                }
            }
#endif
        } label: {
            Text("Lighting: \(selection)" + architecturalLabel)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AppTheme.text)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 14)
                .frame(minHeight: 44)
                .background(AppTheme.surface.opacity(0.96))
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(AppTheme.accent, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Virtual world lighting")
        .accessibilityValue(selection + architecturalLabel)
        .accessibilityHint("Choose Default, follow iPhone time, or a fixed manual time of day.")
    }
}
