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
#if DEBUG
                DebugSceneLightingToggle(lighting: sceneManager.lighting)
                    .padding(.horizontal, 16)
#endif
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

#if DEBUG
/// Developer-only control, visible on a Debug iPhone build without a production menu.
private struct DebugSceneLightingToggle: View {
    @ObservedObject var lighting: SceneLightingController

    var body: some View {
        Button {
            lighting.apply(lighting.configuration == .warmTest ? .default : .warmTest)
        } label: {
            Text(lighting.configuration == .warmTest ? "Lighting: Warm Test" : "Lighting: Default")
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
        .accessibilityLabel("Debug virtual lighting")
        .accessibilityValue(lighting.configuration == .warmTest ? "Warm Test" : "Default")
        .accessibilityHint("Toggles the scene's test light. Place an object first.")
    }
}
#endif
