import SwiftUI

/// The "Home" tab: a quick-glance summary styled after the home-screen
/// design, but showing only what the app actually has data for.
///
/// One thing from the design is deliberately NOT here, rather than faked:
/// the streak / daily-goal ring (no streak tracking exists anywhere in the
/// app) — a natural follow-up once that data exists. Vocabulary chips do
/// link to a real flashcard now (VocabularyFlashcardView).
struct HomeSummaryView: View {
    @Binding var selectedTab: Int

    @State private var vocabulary: [VocabularyEntry] = VocabularyStore.load()
    @State private var samples: [AnySample] = HomeSummaryView.loadSamples()
    @State private var isAddActionSheetPresented = false
    @State private var isAddWordSheetPresented = false
    @State private var isAddTextSheetPresented = false
    @State private var isAddImageSheetPresented = false

    // Captured once at init from the persisted flag below, before this
    // launch has a chance to flip it — so the full banner stays up for
    // this entire session even though hasCompletedFirstLaunch flips to
    // true almost immediately in .task. Only the *next* launch reads
    // the updated value and gets the compact banner.
    @State private var showFullHeader: Bool
    @AppStorage(AppSettings.hasCompletedFirstHomeLaunchKey) private var hasCompletedFirstLaunch = false
    // Read so a renamed Sample shows its new title here right away.
    @AppStorage(SampleTitleStore.key) private var customTitlesJSON: String = ""

    init(selectedTab: Binding<Int>) {
        self._selectedTab = selectedTab
        let alreadyLaunchedBefore = UserDefaults.standard.bool(forKey: AppSettings.hasCompletedFirstHomeLaunchKey)
        self._showFullHeader = State(initialValue: !alreadyLaunchedBefore)
    }

    private static func loadSamples() -> [AnySample] {
        (ImportedRecordingStore.load().map(AnySample.audio)
            + ImportedTextSampleStore.load().map(AnySample.text)
            + ImportedImageSampleStore.load().map(AnySample.image))
            .sorted { $0.importedAt > $1.importedAt }
    }

    /// One sample word per supported language, shown only until the user
    /// has real vocabulary — a preview of what the feature does, not fake
    /// data pretending to be real.
    private struct PlaceholderWord {
        let language: SupportedLanguage
        let word: String
        let gloss: String
    }

    private static let placeholderWords: [PlaceholderWord] = [
        PlaceholderWord(language: .chineseTraditional, word: "謝謝", gloss: "thank you"),
        PlaceholderWord(language: .chineseSimplified, word: "你好", gloss: "hello"),
        PlaceholderWord(language: .japanese, word: "こんにちは", gloss: "hello"),
        PlaceholderWord(language: .german, word: "Danke", gloss: "thank you"),
        PlaceholderWord(language: .french, word: "Bonjour", gloss: "hello"),
    ]

    var body: some View {
        // Titles come from SampleTitleStore; reading this here redraws the
        // rows when a Sample is renamed.
        let _ = customTitlesJSON
        NavigationStack {
            ScrollView {
                VStack(spacing: 28) {
                    if showFullHeader {
                        fullTitleBanner
                    } else {
                        compactTitleBanner
                    }

                    VStack(alignment: .leading, spacing: 28) {
                        continueListeningSection
                        wordsToReviewSection
                    }
                    .padding(.horizontal, 20)
                }
                .padding(.bottom, 20)
            }
            .background(AppTheme.homeBackground)
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: AnySample.self) { sample in
                TranscriptionRunnerView(input: sample.runnerInput, sampleID: sample.id)
            }
            .navigationDestination(for: VocabularyEntry.self) { entry in
                VocabularyFlashcardView(entry: entry)
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    NavigationLink {
                        IrohaExplorerView()
                    } label: {
                        // "character.book.closed" put a letter on the book
                        // cover that read as ambiguous (not obviously
                        // tappable/an invitation to explore) — a plain
                        // turning-page glyph reads as "open this" on its
                        // own, so the spelled-out label only needs to
                        // carry that meaning for a first-time user.
                        if showFullHeader {
                            HStack(spacing: 6) {
                                Image(systemName: "book.pages")
                                Text("Example interaction")
                                    .font(.subheadline.weight(.semibold))
                            }
                        } else {
                            Image(systemName: "book.pages")
                                .accessibilityLabel("Example interaction")
                        }
                    }
                }
            }
            .task {
                vocabulary = VocabularyStore.load()
                samples = Self.loadSamples()
                if !hasCompletedFirstLaunch {
                    hasCompletedFirstLaunch = true
                }
            }
            .confirmationDialog("Add to Déjà Entendu", isPresented: $isAddActionSheetPresented, titleVisibility: .visible) {
                Button("Import a Recording") { selectedTab = 1 }
                Button("Add Text") { isAddTextSheetPresented = true }
                Button("Scan Photo") { isAddImageSheetPresented = true }
                Button("Add a Word") { isAddWordSheetPresented = true }
                Button("Cancel", role: .cancel) {}
            }
            .sheet(isPresented: $isAddWordSheetPresented, onDismiss: {
                vocabulary = VocabularyStore.load()
            }) {
                AddVocabularyWordView()
            }
            .sheet(isPresented: $isAddTextSheetPresented, onDismiss: {
                samples = Self.loadSamples()
            }) {
                TextImportView()
            }
            .sheet(isPresented: $isAddImageSheetPresented, onDismiss: {
                samples = Self.loadSamples()
            }) {
                ImageImportView()
            }
        }
    }

    private func delete(_ sample: AnySample) {
        withAnimation {
            samples.removeAll { $0.id == sample.id }
        }
        switch sample {
        case .audio(let recording):
            var recordings = ImportedRecordingStore.load()
            recordings.removeAll { $0.id == recording.id }
            ImportedRecordingStore.save(recordings)
            try? FileManager.default.removeItem(at: recording.localURL)
        case .text(let textSample):
            var entries = ImportedTextSampleStore.load()
            entries.removeAll { $0.id == textSample.id }
            ImportedTextSampleStore.save(entries)
        case .image(let imageSample):
            var entries = ImportedImageSampleStore.load()
            entries.removeAll { $0.id == imageSample.id }
            ImportedImageSampleStore.save(entries)
            try? FileManager.default.removeItem(at: imageSample.localURL)
        }
    }

    /// Shown only until hasCompletedFirstLaunch is set — the full-size
    /// hero with the tagline, for a first impression that introduces
    /// the brand.
    @ViewBuilder
    private var fullTitleBanner: some View {
        VStack(spacing: 10) {
            Text("Déjà Entendu")
                .font(.system(size: 34, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
            Text("You heard it before.\nLet's try to remember it.")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.85))
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
        .padding(.horizontal, 20)
        .background(headerGradient)
    }

    /// Shown on every launch after the first — the user already knows
    /// the brand by then, so this drops the tagline and shrinks to a
    /// narrow band, trading hero space for more vocabulary on screen.
    @ViewBuilder
    private var compactTitleBanner: some View {
        Text("Déjà Entendu")
            .font(.system(size: 20, weight: .bold, design: .rounded))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .padding(.horizontal, 20)
            .background(headerGradient)
    }

    private var headerGradient: LinearGradient {
        LinearGradient(
            colors: [AppTheme.headerGradientStart, AppTheme.headerGradientEnd],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    @ViewBuilder
    private var continueListeningSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Continue studying")
                .font(.headline)
                .fontDesign(.rounded)
                .foregroundStyle(AppTheme.homeInk)

            if samples.isEmpty {
                Text("Recordings, text, and photos you import will show up here once they're saved between launches.")
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.homeInkSoft)
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(AppTheme.homeSurface, in: RoundedRectangle(cornerRadius: 18))
                    .overlay(RoundedRectangle(cornerRadius: 18).stroke(AppTheme.homeLine))
            } else {
                VStack(spacing: 10) {
                    ForEach(samples.prefix(3)) { sample in
                        SwipeToDeleteRow(cornerRadius: 18) {
                            delete(sample)
                        } content: {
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
                                        Text(sample.title)
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(AppTheme.homeInk)
                                            .lineLimit(1)
                                        Text(sample.subtitle)
                                            .font(.caption)
                                            .foregroundStyle(AppTheme.homeInkSoft)
                                    }
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .font(.caption)
                                        .foregroundStyle(AppTheme.homeInkSoft)
                                }
                                .padding(16)
                                .frame(maxWidth: .infinity)
                                .background(AppTheme.homeSurface, in: RoundedRectangle(cornerRadius: 18))
                                .overlay(RoundedRectangle(cornerRadius: 18).stroke(AppTheme.homeLine))
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .macContextMenu {
                                Button(role: .destructive) {
                                    delete(sample)
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    /// Wider on the Mac, where text is larger by default (see MacTextSize)
    /// and there's room to spare.
    private static var wordCardMinWidth: CGFloat {
        #if targetEnvironment(macCatalyst)
        150
        #else
        110
        #endif
    }

    @ViewBuilder
    private var wordsToReviewSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Words to review")
                .font(.headline)
                .fontDesign(.rounded)
                .foregroundStyle(AppTheme.homeInk)

            if vocabulary.isEmpty {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: Self.wordCardMinWidth), spacing: 10)], spacing: 10) {
                    ForEach(Self.placeholderWords, id: \.word) { item in
                        placeholderCard(item)
                    }
                    addWordCard
                }
                Text("These are just examples — share a word from Translate, or add your own, to replace them.")
                    .font(.caption)
                    .foregroundStyle(AppTheme.homeInkSoft)
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: Self.wordCardMinWidth), spacing: 10)], spacing: 10) {
                    ForEach(vocabulary.prefix(9)) { entry in
                        NavigationLink(value: entry) {
                            VStack(spacing: 4) {
                                Text(entry.text)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(AppTheme.homeInk)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)
                                Text(subtitle(for: entry))
                                    .font(.caption2)
                                    .foregroundStyle(AppTheme.homeInkSoft)
                                    .lineLimit(2)
                                    .minimumScaleFactor(0.7)
                                    .multilineTextAlignment(.center)
                            }
                            .padding(.vertical, 14)
                            .padding(.horizontal, 8)
                            .frame(maxWidth: .infinity)
                            .background(AppTheme.homeSurface, in: RoundedRectangle(cornerRadius: 16))
                            .overlay(RoundedRectangle(cornerRadius: 16).stroke(AppTheme.homeLine))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                    addWordCard
                }
            }
        }
    }

    /// Mirrors placeholderCard's "gloss · language" line using whatever real
    /// data the entry actually has — translation isn't generated until the
    /// flashcard has been opened once, and language is nil for older entries
    /// saved before entries started capturing one, so this degrades to
    /// whichever piece is available rather than assuming both.
    private func subtitle(for entry: VocabularyEntry) -> String {
        let parts = [entry.translation, entry.language?.displayName].compactMap { $0 }
        return parts.isEmpty ? "Tap to view" : parts.joined(separator: " · ")
    }

    @ViewBuilder
    private func placeholderCard(_ item: PlaceholderWord) -> some View {
        VStack(spacing: 4) {
            Text(item.word)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AppTheme.homeInk)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text("\(item.gloss) · \(item.language.displayName)")
                .font(.caption2)
                .foregroundStyle(AppTheme.homeInkSoft)
                .lineLimit(2)
                .minimumScaleFactor(0.7)
                .multilineTextAlignment(.center)
        }
        .padding(.vertical, 14)
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity)
        .background(AppTheme.homeSurface, in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(AppTheme.homeLine))
    }

    @ViewBuilder
    private var addWordCard: some View {
        Button {
            isAddActionSheetPresented = true
        } label: {
            VStack(spacing: 4) {
                Image(systemName: "plus.circle.fill")
                    .font(.title2)
                    .foregroundStyle(AppTheme.coral)
                Text("Add your own")
                    .font(.caption2)
                    .foregroundStyle(AppTheme.inkSoft)
            }
            .padding(.vertical, 14)
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity)
            .background(AppTheme.coralSoft, in: RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(AppTheme.coral.opacity(0.4)))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    HomeSummaryView(selectedTab: .constant(0))
}

/// Reveals a trailing "Delete" action by dragging the row left, mirroring
/// the built-in List swipe-to-delete gesture for rows that live in a plain
/// VStack (List's swipeActions only works inside an actual List, and these
/// rows are inside a ScrollView alongside other home-screen sections).
struct SwipeToDeleteRow<Content: View>: View {
    let cornerRadius: CGFloat
    let onDelete: () -> Void
    @ViewBuilder let content: Content

    @State private var offset: CGFloat = 0
    @State private var isRevealed = false

    private let deleteWidth: CGFloat = 76

    init(cornerRadius: CGFloat = 18, onDelete: @escaping () -> Void, @ViewBuilder content: () -> Content) {
        self.cornerRadius = cornerRadius
        self.onDelete = onDelete
        self.content = content()
    }

    var body: some View {
        ZStack(alignment: .trailing) {
            Button(role: .destructive, action: onDelete) {
                Label("Delete", systemImage: "trash")
                    .labelStyle(.iconOnly)
                    .font(.title3)
                    .foregroundStyle(.white)
                    .frame(width: deleteWidth)
                    .frame(maxHeight: .infinity)
            }
            .background(Color.red, in: RoundedRectangle(cornerRadius: cornerRadius))

            content
                .offset(x: offset)
                .contentShape(Rectangle())
                .allowsHitTesting(!isRevealed)
                // .highPriorityGesture (rather than .gesture) so this wins
                // over NavigationLink's own tap recognizer — otherwise a
                // left-swipe on the row gets read as a tap and navigates
                // instead of revealing Delete. Only claiming the gesture
                // once movement is clearly more horizontal than vertical
                // keeps the ScrollView's vertical scroll working when a
                // drag starts on top of one of these rows.
                .highPriorityGesture(
                    DragGesture(minimumDistance: 15)
                        .onChanged { value in
                            guard abs(value.translation.width) > abs(value.translation.height) else { return }
                            guard value.translation.width < 0 || isRevealed else { return }
                            offset = min(0, max(value.translation.width - (isRevealed ? deleteWidth : 0), -deleteWidth))
                        }
                        .onEnded { value in
                            withAnimation(.snappy) {
                                if offset < -deleteWidth / 2 {
                                    offset = -deleteWidth
                                    isRevealed = true
                                } else {
                                    offset = 0
                                    isRevealed = false
                                }
                            }
                        }
                )

            if isRevealed {
                Color.black.opacity(0.001)
                    .padding(.trailing, deleteWidth)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        withAnimation(.snappy) {
                            offset = 0
                            isRevealed = false
                        }
                    }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
    }
}
