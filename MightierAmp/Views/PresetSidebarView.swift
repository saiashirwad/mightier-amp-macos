import SwiftUI
import MightierStorage

struct PresetSidebarView: View {
    @ObservedObject var viewModel: PresetSidebarViewModel
    let onSaveCurrentPreset: (_ name: String?, _ category: String?) -> Void
    let onLoadPreset: (StoredPreset) -> Void
    @State private var saveName = ""
    @State private var saveCategory = "User"

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Local Presets")
                    .font(.headline)

                Spacer()

                Button {
                    onSaveCurrentPreset(saveName, saveCategory)
                } label: {
                    Label("Save Current", systemImage: "tray.and.arrow.down")
                }
                .labelStyle(.iconOnly)
                .help("Save current preset locally")
                .accessibilityLabel("Save current preset locally")
            }

            VStack(alignment: .leading, spacing: 6) {
                TextField("Preset name", text: $saveName)
                    .textFieldStyle(.roundedBorder)
                    .accessibilityLabel("Local preset name")

                TextField("Category", text: $saveCategory)
                    .textFieldStyle(.roundedBorder)
                    .accessibilityLabel("Local preset category")
            }

            HStack(spacing: 8) {
                Button {
                    viewModel.beginImport()
                } label: {
                    Label("Import", systemImage: "square.and.arrow.down")
                }
                .help("Import presets from JSON")
                .accessibilityIdentifier("ImportPresetsButton")

                Button {
                    viewModel.exportSelectedPreset()
                } label: {
                    Label("Export", systemImage: "square.and.arrow.up")
                }
                .disabled(!viewModel.canExportSelectedPreset)
                .help("Export the selected preset")
                .accessibilityIdentifier("ExportSelectedPresetButton")

                Button {
                    viewModel.exportAllPresets()
                } label: {
                    Label("Export All", systemImage: "tray.full")
                }
                .disabled(!viewModel.canExportAllPresets)
                .help("Export all local presets")
                .accessibilityIdentifier("ExportAllPresetsButton")
            }
            .labelStyle(.titleAndIcon)

            PresetSearchBar(text: $viewModel.searchText)

            if !viewModel.loadErrors.isEmpty {
                Text("\(viewModel.loadErrors.count) preset file could not be loaded.")
                    .font(.caption)
                    .foregroundStyle(.orange)
                    .accessibilityIdentifier("PresetLoadWarning")
            }

            if let statusMessage = viewModel.statusMessage {
                Text(statusMessage)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("PresetStatusMessage")
            }

            if let storageErrorMessage = viewModel.storageErrorMessage {
                Text(storageErrorMessage)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .accessibilityIdentifier("PresetStorageErrorMessage")
            }

            if viewModel.filteredPresets.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "music.note.list")
                        .font(.title2)
                        .foregroundStyle(.secondary)

                    Text(viewModel.searchText.isEmpty ? "No Local Presets" : "No Matching Presets")
                        .font(.headline)

                    Text(viewModel.searchText.isEmpty ? "Save the current amp preset to keep it on this Mac." : "Try a different preset name.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List(selection: Binding(
                    get: { viewModel.selectedPresetID },
                    set: { newValue in
                        if let newValue {
                            viewModel.selectPreset(id: newValue)
                            if let preset = viewModel.preset(id: newValue) {
                                onLoadPreset(preset)
                            }
                        }
                    }
                )) {
                    ForEach(viewModel.filteredPresets) { preset in
                        PresetListItemView(preset: preset, isSelected: preset.id == viewModel.selectedPresetID)
                            .tag(preset.id)
                            .contextMenu {
                                Button("Delete", role: .destructive) {
                                    viewModel.deletePresetReportingError(id: preset.id)
                                }
                            }
                    }
                    .onDelete { offsets in
                        let visiblePresets = viewModel.filteredPresets
                        for offset in offsets {
                            viewModel.deletePresetReportingError(id: visiblePresets[offset].id)
                        }
                    }
                }
                .listStyle(.sidebar)
                .accessibilityIdentifier("PresetSidebarList")
            }
        }
        .padding(12)
        .sheet(item: Binding(
            get: { viewModel.importPreview },
            set: { newValue in
                if newValue == nil {
                    viewModel.cancelImportPreview()
                }
            }
        )) { preview in
            ImportPreviewSheet(
                preview: preview,
                onImport: { viewModel.confirmImportPreview() },
                onCancel: { viewModel.cancelImportPreview() }
            )
        }
        .alert("Import Failed", isPresented: Binding(
            get: { viewModel.importErrorMessage != nil },
            set: { isPresented in
                if !isPresented {
                    viewModel.clearImportError()
                }
            }
        )) {
            Button("OK", role: .cancel) { viewModel.clearImportError() }
        } message: {
            Text(viewModel.importErrorMessage ?? "")
        }
        .alert("Export Failed", isPresented: Binding(
            get: { viewModel.exportErrorMessage != nil },
            set: { isPresented in
                if !isPresented {
                    viewModel.clearExportError()
                }
            }
        )) {
            Button("OK", role: .cancel) { viewModel.clearExportError() }
        } message: {
            Text(viewModel.exportErrorMessage ?? "")
        }
        .alert("Storage Failed", isPresented: Binding(
            get: { viewModel.storageErrorMessage != nil },
            set: { isPresented in
                if !isPresented {
                    viewModel.clearStorageError()
                }
            }
        )) {
            Button("OK", role: .cancel) { viewModel.clearStorageError() }
        } message: {
            Text(viewModel.storageErrorMessage ?? "")
        }
    }
}

private struct ImportPreviewSheet: View {
    let preview: PresetImportPreview
    let onImport: () -> Void
    let onCancel: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Preview Import")
                .font(.title2.bold())

            Text("Import \(preview.presetCount) preset\(preview.presetCount == 1 ? "" : "s") from \(formatLabel).")
                .foregroundStyle(.secondary)

            List(Array(preview.displayNames.enumerated()), id: \.offset) { _, name in
                Text(name)
            }
            .frame(minHeight: 160)
            .accessibilityIdentifier("ImportPreviewPresetList")

            HStack {
                Spacer()
                Button("Cancel", role: .cancel, action: onCancel)
                Button("Import", action: onImport)
                    .keyboardShortcut(.defaultAction)
                    .accessibilityIdentifier("ConfirmImportPresetsButton")
            }
        }
        .padding(20)
        .frame(minWidth: 360, minHeight: 280)
        .accessibilityIdentifier("ImportPreviewSheet")
    }

    private var formatLabel: String {
        switch preview.format {
        case .single:
            "a single-preset JSON file"
        case .multiple:
            "a multi-preset JSON file"
        case .localLibraryEnvelope:
            "a local library backup"
        }
    }
}
