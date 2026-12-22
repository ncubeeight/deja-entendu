# Déjà Entendu — pipeline setup

This folder now has both your original Xcode-created shell and the full
import + transcription pipeline, wired together via `project.yml`
(XcodeGen). Nothing has touched your `.xcodeproj` file directly — it gets
regenerated from `project.yml` instead.

## What changed in this folder

- Added: `project.yml`, everything under `App/` (except your old
  `ContentView.swift` / `Item.swift`, which are untouched but no longer
  part of the build), and everything under `ShareExtension/` (a new target).
- Untouched: your original `Déjà Entendu/`, `Déjà EntenduTests/`,
  `Déjà EntenduUITests/` folders and their stock template files — they're
  just not referenced by the new `project.yml`, so they won't compile in.
  Delete them whenever you like, or leave them; either is harmless.
- Naming: app display name "Déjà Entendu", bundle ID
  `com.ncubeeight.dejaentendu`, extension `com.ncubeeight.dejaentendu.share`,
  App Group `group.com.ncubeeight.dejaentendu` — consistent across every
  entitlements file and Swift constant that needs it.

## What you still need to do, in Terminal on your Mac

```
brew install xcodegen        # one-time, skip if already installed
cd ~/Documents/"Déjà Entendu"
xcodegen generate
open "Déjà Entendu.xcodeproj"
```

Then in Xcode:

1. Signing & Capabilities → pick your Team for **both** targets
   (`Déjà Entendu` and `AddToDejaEntendu`). Your existing project didn't
   have a team selected yet, so this is a required manual step — with
   Automatic Signing on, Xcode will register the App ID and App Group in
   your developer account the first time it needs to.
2. Before your first TestFlight upload, create the app record once at
   appstoreconnect.apple.com → My Apps → **+** → New App, using
   `com.ncubeeight.dejaentendu` as the bundle ID.
3. Set the run destination to **Any iOS Device (arm64)**, then
   **Product → Archive**.
4. In Organizer: select the archive → **Distribute App** → **App Store
   Connect** → **Upload** → Automatically manage signing → Upload.

## Releasing the Mac version

The Mac app is the same target built with Mac Catalyst (macOS 26+). It signs
with its own `*-macOS.entitlements` files, because the Mac App Store requires
App Sandbox. If you add a feature that needs new access on the Mac (camera,
saving files the user picks, ...), add the matching sandbox key there.

1. In App Store Connect, open the app → **Add Platform** → **macOS** (once).
2. Raise `CURRENT_PROJECT_VERSION` for **both** targets if this version and
   build number has already been uploaded for macOS.
3. Set the run destination to **Any Mac (Mac Catalyst, arm64, x86_64)** →
   **Product → Archive**, or:

   ```
   xcodebuild archive -project "Déjà Entendu.xcodeproj" -scheme "Déjà Entendu" \
     -destination "generic/platform=macOS,variant=Mac Catalyst" \
     -archivePath build/DejaEntendu-macOS.xcarchive -allowProvisioningUpdates
   ```

4. Check the signature of the app **and** the extension inside it. Both must
   list `com.apple.security.app-sandbox`:

   ```
   find build/DejaEntendu-macOS.xcarchive/Products \( -name "*.app" -o -name "*.appex" \) \
     -print -exec codesign -d --entitlements - {} \;
   ```

5. In Organizer: **Distribute App** → **App Store Connect** → **Upload**.

Test the archived app on a Mac before submitting, since the sandbox only
shows its effects at run time: record live (microphone prompt), import a
recording and a PDF, connect a dictionary file, scan a photo, download a
language pack, transcribe a language for the first time, and share text, a
PDF and an image in from another app. Builds from before App Sandbox was
turned on kept their data in `~/Documents`; sandboxed builds start empty.

## One more thing worth doing first

Your git repo here has an empty "Initial Commit" — none of the actual
project files are tracked yet (`git status --short` shows everything as
untracked). Worth committing before you generate/build, e.g.:

```
git add -A
git commit -m "Add Déjà Entendu pipeline (import + Taiwanese Mandarin transcription)"
```

## Reminder on frameworks used

`SpeechAnalyzer`/`SpeechTranscriber` (transcription, locale set to
`zh-Hant-TW`) and `FoundationModels` (on-device study notes) both require
iOS 26+; `FoundationModels` additionally needs an Apple Intelligence–eligible
device with the feature enabled in Settings — `StudyNoteGenerator.swift`
checks `SystemLanguageModel.default.availability` and surfaces a message
rather than crashing when it's unavailable.
