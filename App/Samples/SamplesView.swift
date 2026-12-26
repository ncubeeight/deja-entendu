import SwiftUI
import UniformTypeIdentifiers

/// The merged "Samples" tab — audio recordings, pasted/typed text, and
/// OCR'd photos all in one filterable, color-coded list (see SampleKind).
/// Replaces the old audio-only VoiceMemoImportView; its Files-import and
/// Share Extension handling live on here unchanged.
struct SamplesView: View {
    @State private var audioRecordings: [ImportedRecording] = ImportedRecordingStore.load()
    @State private var textSamples: [ImportedTextSample] = ImportedTextSampleStore.load()
    @State private var imageSamples: [ImportedImageSample] = ImportedImageSampleStore.load()

    @State private var filter: SampleFilter = .all

    @State private var isAddDialogPresented = false
    @State private var isTextImportPresented = false
    @State private var isImageImportPresented = false

    // Generated-sample state.
    @State private var isGenerateLanguageSheetPresented = false
    @State private var pendingGenerateLanguage: SupportedLanguage = .chineseTraditional
    @State private var isGeneratingSample = false
    @State private var generateError: String?

    // Live-recording state.
    @State private var isRecordLanguageSheetPresented = false
    @State private var pendingRecordLanguage: SupportedLanguage = .chineseTraditional
    @State private var isLiveRecordingPresented = false

    // Audio-specific import state, ported from the old VoiceMemoImportView.
    @State private var isPickerPresented = false
    @State private var isLanguageSheetPresented = false
    @State private var pendingLanguage: SupportedLanguage = .chineseTraditional
    @State private var pendingShareExtensionFiles: [URL] = []
    @State private var importError: String?

    // Shared PDF text-extraction state — a PDF handed to the Share
    // Extension arrives here the same way an audio Share does: a language
    // has to be picked before it can become a real text sample.
    @State private var isTextSampleLanguageSheetPresented = false
    @State private var pendingTextSampleLanguage: SupportedLanguage = .chineseTraditional
    @State private var pendingSharedTextSampleFiles: [URL] = []
    // Photos shared into the extension ride the same language sheet — the
    // picked language is what Vision OCRs them in, so it can't be guessed
    // earlier — and land as plain text samples alongside PDF text.
    @State private var pendingSharedImageFiles: [URL] = []
    @State private var isRecognizingSharedImages = false

    @AppStorage(AppSettings.enabledLanguagesKey) private var enabledLanguagesRaw: String = ""
    // Read so a rename on a Sample's page redraws the list (and re-sorts
    // by title) right away.
    @AppStorage(SampleTitleStore.key) private var customTitlesJSON: String = ""

    private var generatableLanguages: [SupportedLanguage] {
        enabledLanguages.filter(SampleTextGenerator.supports)
    }

    private var enabledLanguages: [SupportedLanguage] {
        let enabled = AppSettings.languages(from: enabledLanguagesRaw)
        return SupportedLanguage.allCases.filter { enabled.contains($0) }
    }

    private let acceptedAudioTypes: [UTType] = [
        .mpeg4Audio,
        UTType(filenameExtension: "mp3") ?? .audio,
        .mpeg4Movie
    ]

    private enum SampleFilter: Hashable, CaseIterable {
        case all, audio, text, image

        var label: String {
            switch self {
            case .all: "All"
            case .audio: SampleKind.audio.label
            case .text: SampleKind.text.label
            case .image: SampleKind.image.label
            }
        }

        var kind: SampleKind? {
            switch self {
            case .all: nil
            case .audio: .audio
            case .text: .text
            case .image: .image
            }
        }
    }

    /// Only exposed on the All tab (see `filteredSamples`) — once a filter
    /// narrows the list to one kind, newest-first is the only order that's
    /// made sense so far, so sorting stays out of the way there.
    private enum SampleSort: String, CaseIterable, Identifiable {
        case dateNewestFirst, dateOldestFirst, language, title

        var id: String { rawValue }

        var label: String {
            switch self {
            case .dateNewestFirst: "Date (Newest First)"
            case .dateOldestFirst: "Date (Oldest First)"
            case .language: "Language"
            case .title: "Title"
            }
        }

        var icon: String {
            switch self {
            case .dateNewestFirst: "arrow.down"
            case .dateOldestFirst: "arrow.up"
            case .language: "globe"
            case .title: "textformat"
            }
        }

        func sort(_ samples: [AnySample]) -> [AnySample] {
            switch self {
            case .dateNewestFirst:
                samples.sorted { $0.importedAt > $1.importedAt }
            case .dateOldestFirst:
                samples.sorted { $0.importedAt < $1.importedAt }
            case .language:
                samples.sorted { $0.language.displayName.localizedCaseInsensitiveCompare($1.language.displayName) == .orderedAscending }
            case .title:
                samples.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
            }
        }
    }

    @State private var sortOption: SampleSort = .dateNewestFirst

    private var allSamples: [AnySample] {
        audioRecordings.map(AnySample.audio) +
            textSamples.map(AnySample.text) +
            imageSamples.map(AnySample.image)
    }

    private var filteredSamples: [AnySample] {
        let base = filter.kind.map { kind in allSamples.filter { $0.kind == kind } } ?? allSamples
        return filter == .all ? sortOption.sort(base) : base.sorted { $0.importedAt > $1.importedAt }
    }

    var body: some View {
        // Titles come from SampleTitleStore; reading this here redraws the
        // rows when a Sample is renamed.
        let _ = customTitlesJSON
        NavigationStack {
            // The segmented filter used to float above the list via
            // .safeAreaInset — it now lives in the List's own section
            // header instead (design change from Mark Jeschke's "Deja
            // Segmented" prototype), so it scrolls and pins as a native
            // list header. .scrollEdgeEffectStyle(.hard, for: .top) turns
            // off iOS 26's translucent "Liquid Glass" scroll-edge blur
            // behind it, since that blur reads oddly under a control
            // rather than plain text.
            List {
                Section {
                    if filteredSamples.isEmpty {
                        ContentUnavailableView(
                            "No samples yet",
                            systemImage: "tray",
                            description: Text("Import a recording, add text, or scan a photo below.")
                        )
                        .listRowSeparator(.hidden)
                    }
                    ForEach(filteredSamples) { sample in
                        row(for: sample)
                    }
                } header: {
                    Picker("Filter", selection: $filter) {
                        ForEach(SampleFilter.allCases, id: \.self) { filter in
                            Text(filter.label).tag(filter)
                        }
                    }
                    .pickerStyle(.segmented)
                }
            }
            .listStyle(.plain)
            .hardTopScrollEdgeOnIOS26()
            .overlay {
                if isGeneratingSample || isRecognizingSharedImages {
                    ZStack {
                        Color.black.opacity(0.15).ignoresSafeArea()
                        VStack(spacing: 12) {
                            ProgressView()
                            Text(isGeneratingSample ? "Generating sample…" : "Recognizing text…")
                                .scaledFont(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        .padding(24)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
                    }
                }
            }
            .navigationTitle("Samples")
            .navigationDestination(for: AnySample.self) { sample in
                TranscriptionRunnerView(input: sample.runnerInput, sampleID: sample.id)
            }
            .toolbar {
                if filter == .all {
                    ToolbarItem(placement: .topBarLeading) {
                        Menu {
                            Picker("Sort by", selection: $sortOption) {
                                ForEach(SampleSort.allCases) { option in
                                    Label(option.label, systemImage: option.icon).tag(option)
                                }
                            }
                        } label: {
                            Label("Sort", systemImage: "arrow.up.arrow.down")
                        }
                    }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        isAddDialogPresented = true
                    } label: {
                        Label("Add Sample", systemImage: "plus")
                    }
                    // Anchored to this button specifically (rather than
                    // further down the view chain) so on iPad/Mac Catalyst,
                    // where this renders as a popover instead of a bottom
                    // sheet, its arrow points at the + button that opened
                    // it instead of defaulting to an arbitrary edge.
                    .confirmationDialog("Add a Sample", isPresented: $isAddDialogPresented, titleVisibility: .visible) {
                        Button("Import Recording") {
                            pendingShareExtensionFiles = []
                            presentLanguageSheet()
                        }
                        Button("Add Text") { isTextImportPresented = true }
                        Button("Scan Photo") { isImageImportPresented = true }
                        Button("Generate Sample") { presentGenerateLanguageSheet() }
                        Button("Record Live") { presentRecordLanguageSheet() }
                        Button("Cancel", role: .cancel) {}
                    }
                }
            }
            .fileImporter(
                isPresented: $isPickerPresented,
                allowedContentTypes: acceptedAudioTypes,
                allowsMultipleSelection: true
            ) { result in
                handlePickerResult(result, language: pendingLanguage)
            }
            .sheet(isPresented: $isLanguageSheetPresented) {
                languageSelectionSheet
            }
            .sheet(isPresented: $isGenerateLanguageSheetPresented) {
                generateLanguageSelectionSheet
            }
            .sheet(isPresented: $isRecordLanguageSheetPresented) {
                recordLanguageSelectionSheet
            }
            .sheet(isPresented: $isLiveRecordingPresented) {
                LiveRecordingView(language: pendingRecordLanguage) { recording in
                    audioRecordings.insert(recording, at: 0)
                    ImportedRecordingStore.save(audioRecordings)
                }
            }
            .sheet(isPresented: $isTextSampleLanguageSheetPresented) {
                textSampleLanguageSelectionSheet
            }
            .sheet(isPresented: $isTextImportPresented, onDismiss: {
                textSamples = ImportedTextSampleStore.load()
            }) {
                TextImportView()
            }
            .sheet(isPresented: $isImageImportPresented, onDismiss: {
                imageSamples = ImportedImageSampleStore.load()
            }) {
                ImageImportView()
            }
            .task {
                // Reload every time this tab appears — otherwise a deletion
                // made from Home's "Continue studying" section wouldn't show
                // up here.
                audioRecordings = ImportedRecordingStore.load()
                textSamples = ImportedTextSampleStore.load()
                imageSamples = ImportedImageSampleStore.load()

                let pending = SharedContainer.pendingFiles()
                if !pending.isEmpty {
                    pendingShareExtensionFiles = pending
                    presentLanguageSheet()
                }

                let pendingTextSampleFiles = SharedContainer.pendingTextSampleFiles()
                let pendingImageFiles = SharedContainer.pendingImageFiles()
                if !pendingTextSampleFiles.isEmpty || !pendingImageFiles.isEmpty {
                    pendingSharedTextSampleFiles = pendingTextSampleFiles
                    pendingSharedImageFiles = pendingImageFiles
                    presentTextSampleLanguageSheet()
                }
            }
            .onChange(of: enabledLanguagesRaw) {
                // A language turned off from a picker's "Add or Remove
                // Languages" screen can't stay selected underneath it.
                let fallback = AppSettings.preferredDefaultLanguage(enabledLanguages: enabledLanguages)
                if !enabledLanguages.contains(pendingLanguage) { pendingLanguage = fallback }
                if !generatableLanguages.contains(pendingGenerateLanguage) {
                    pendingGenerateLanguage = AppSettings.preferredDefaultLanguage(enabledLanguages: generatableLanguages)
                }
                if !enabledLanguages.contains(pendingRecordLanguage) { pendingRecordLanguage = fallback }
                if !enabledLanguages.contains(pendingTextSampleLanguage) { pendingTextSampleLanguage = fallback }
            }
            .alert("Import failed", isPresented: .constant(importError != nil), actions: {
                Button("OK") { importError = nil }
            }, message: {
                Text(importError ?? "")
            })
            .alert("Generation failed", isPresented: .constant(generateError != nil), actions: {
                Button("OK") { generateError = nil }
            }, message: {
                Text(generateError ?? "")
            })
        }
    }

    @ViewBuilder
    private func row(for sample: AnySample) -> some View {
        NavigationLink(value: sample) {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 9)
                        .fill(sample.kind.tintSoft)
                        .frame(width: 32, height: 32)
                    Image(systemName: sample.kind.icon)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(sample.kind.tint)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(sample.title).scaledFont(.headline)
                    Text(sample.subtitle)
                        .scaledFont(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .swipeActions(edge: .trailing) {
            Button(role: .destructive) {
                delete(sample)
            } label: {
                Label("Delete", systemImage: "trash")
            }
        }
        .macContextMenu {
            Button(role: .destructive) {
                delete(sample)
            } label: {
                Label("Delete", systemImage: "trash")
            }
        }
    }

    private func delete(_ sample: AnySample) {
        withAnimation {
            switch sample {
            case .audio(let recording):
                audioRecordings.removeAll { $0.id == recording.id }
                try? FileManager.default.removeItem(at: recording.localURL)
                ImportedRecordingStore.save(audioRecordings)
            case .text(let textSample):
                textSamples.removeAll { $0.id == textSample.id }
                ImportedTextSampleStore.save(textSamples)
            case .image(let imageSample):
                imageSamples.removeAll { $0.id == imageSample.id }
                try? FileManager.default.removeItem(at: imageSample.localURL)
                ImportedImageSampleStore.save(imageSamples)
            }
            SampleTitleStore.setTitle(nil, for: sample.id)
        }
    }

    @ViewBuilder
    private var languageSelectionSheet: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Spoken language", selection: $pendingLanguage) {
                        ForEach(enabledLanguages, id: \.self) { language in
                            Text(language.displayName).tag(language)
                        }
                    }
                    .pickerStyle(.inline)
                } header: {
                    Text("What language is this recording in?")
                        .macScaledFont(.headline)
                } footer: {
                    Text("Picking the right language up front means transcription runs in that language from the start.")
                        .macScaledFont(.footnote)
                }
            }
            .safeAreaInset(edge: .bottom) {
                ManageLanguagesBar()
            }
            .navigationTitle("Choose Language")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        isLanguageSheetPresented = false
                        pendingShareExtensionFiles = []
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Continue") {
                        isLanguageSheetPresented = false
                        if pendingShareExtensionFiles.isEmpty {
                            isPickerPresented = true
                        } else {
                            let added = SharedContainer.commitPendingFiles(
                                pendingShareExtensionFiles, language: pendingLanguage
                            )
                            audioRecordings += added
                            ImportedRecordingStore.save(audioRecordings)
                            pendingShareExtensionFiles = []
                        }
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func presentLanguageSheet() {
        pendingLanguage = AppSettings.preferredDefaultLanguage(enabledLanguages: enabledLanguages)
        isLanguageSheetPresented = true
    }

    @ViewBuilder
    private var generateLanguageSelectionSheet: some View {
        NavigationStack {
            Form {
                Section {
                    if generatableLanguages.isEmpty {
                        Text("Sample generation isn't available in the languages you've turned on.")
                            .foregroundStyle(.secondary)
                    } else {
                        Picker("Language", selection: $pendingGenerateLanguage) {
                            ForEach(generatableLanguages, id: \.self) { language in
                                Text(language.displayName).tag(language)
                            }
                        }
                        .pickerStyle(.inline)
                    }
                } header: {
                    Text("What language would you like the sample in?")
                        .macScaledFont(.headline)
                } footer: {
                    Text("A short, simple practice paragraph will be generated on-device — no recording or file needed. Only languages Apple's on-device model supports are listed. For other languages, add your own text, recording, or photo.")
                        .macScaledFont(.footnote)
                }
            }
            .safeAreaInset(edge: .bottom) {
                ManageLanguagesBar()
            }
            .navigationTitle("Choose Language")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { isGenerateLanguageSheetPresented = false }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Generate") {
                        isGenerateLanguageSheetPresented = false
                        Task { await generateSample() }
                    }
                    .disabled(generatableLanguages.isEmpty)
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func presentGenerateLanguageSheet() {
        pendingGenerateLanguage = AppSettings.preferredDefaultLanguage(enabledLanguages: generatableLanguages)
        isGenerateLanguageSheetPresented = true
    }

    @ViewBuilder
    private var recordLanguageSelectionSheet: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Language", selection: $pendingRecordLanguage) {
                        ForEach(enabledLanguages, id: \.self) { language in
                            Text(language.displayName).tag(language)
                        }
                    }
                    .pickerStyle(.inline)
                } header: {
                    Text("What language will you be speaking?")
                        .macScaledFont(.headline)
                }
            }
            .safeAreaInset(edge: .bottom) {
                ManageLanguagesBar()
            }
            .navigationTitle("Choose Language")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { isRecordLanguageSheetPresented = false }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Continue") {
                        isRecordLanguageSheetPresented = false
                        isLiveRecordingPresented = true
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    @ViewBuilder
    private var textSampleLanguageSelectionSheet: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Language", selection: $pendingTextSampleLanguage) {
                        ForEach(enabledLanguages, id: \.self) { language in
                            Text(language.displayName).tag(language)
                        }
                    }
                    .pickerStyle(.inline)
                } header: {
                    Text(pendingSharedImageFiles.isEmpty
                         ? "What language is this document in?"
                         : "What language is the text in?")
                        .macScaledFont(.headline)
                } footer: {
                    Text(pendingSharedImageFiles.isEmpty
                         ? "Text extracted from a shared PDF — picking the right language means it's tagged correctly from the start."
                         : "Text in a shared photo is read in the language you pick, so choosing the right one matters most for non-Latin scripts.")
                        .macScaledFont(.footnote)
                }
            }
            .safeAreaInset(edge: .bottom) {
                ManageLanguagesBar()
            }
            .navigationTitle("Choose Language")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        isTextSampleLanguageSheetPresented = false
                        pendingSharedTextSampleFiles = []
                        pendingSharedImageFiles = []
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Continue") {
                        isTextSampleLanguageSheetPresented = false
                        let added = SharedContainer.commitPendingTextSamples(
                            pendingSharedTextSampleFiles, language: pendingTextSampleLanguage
                        )
                        textSamples = added + textSamples
                        ImportedTextSampleStore.save(textSamples)
                        pendingSharedTextSampleFiles = []
                        commitSharedImages(language: pendingTextSampleLanguage)
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    /// OCR is slow enough on a full-resolution photo to hitch the UI, so it
    /// runs off the main actor behind the "Recognizing text…" overlay.
    private func commitSharedImages(language: SupportedLanguage) {
        let files = pendingSharedImageFiles
        pendingSharedImageFiles = []
        guard !files.isEmpty else { return }

        isRecognizingSharedImages = true
        Task {
            let added = await Task.detached(priority: .userInitiated) {
                SharedContainer.commitPendingImages(files, language: language)
            }.value
            textSamples = added + textSamples
            ImportedTextSampleStore.save(textSamples)
            isRecognizingSharedImages = false
            if added.count < files.count {
                importError = files.count == 1
                    ? "No text was found in that photo."
                    : "No text was found in \(files.count - added.count) of the shared photos."
            }
        }
    }

    private func presentTextSampleLanguageSheet() {
        pendingTextSampleLanguage = AppSettings.preferredDefaultLanguage(enabledLanguages: enabledLanguages)
        isTextSampleLanguageSheetPresented = true
    }

    private func presentRecordLanguageSheet() {
        pendingRecordLanguage = AppSettings.preferredDefaultLanguage(enabledLanguages: enabledLanguages)
        isRecordLanguageSheetPresented = true
    }

    private func generateSample() async {
        isGeneratingSample = true
        do {
            let text = try await SampleTextGenerator.generateParagraph(language: pendingGenerateLanguage)
            let sample = ImportedTextSample(id: UUID(), body: text, importedAt: .now, language: pendingGenerateLanguage)
            textSamples.insert(sample, at: 0)
            ImportedTextSampleStore.save(textSamples)
        } catch {
            generateError = error.localizedDescription
        }
        isGeneratingSample = false
    }

    private func handlePickerResult(_ result: Result<[URL], Error>, language: SupportedLanguage) {
        switch result {
        case .failure(let error):
            importError = error.localizedDescription

        case .success(let urls):
            for pickedURL in urls {
                do {
                    let copy = try AudioIngestion.copyIntoAppContainer(
                        from: pickedURL,
                        source: .filesImporter,
                        language: language
                    )
                    audioRecordings.append(copy)
                    ImportedRecordingStore.save(audioRecordings)
                } catch {
                    importError = error.localizedDescription
                }
            }
        }
    }
}

private extension View {
    /// From Mark Jeschke's "Deja Segmented" prototype: hides the
    /// translucent scroll-edge blur iOS 26 draws behind the top of a
    /// List/ScrollView, so a control sitting in the first section header
    /// (like the filter Picker here) reads crisply instead of through
    /// glass. No-op pre-iOS 26.
    @ViewBuilder
    func hardTopScrollEdgeOnIOS26() -> some View {
        if #available(iOS 26.0, *) {
            self.scrollEdgeEffectStyle(.hard, for: .top)
        } else {
            self
        }
    }
}

#Preview {
    SamplesView()
}
