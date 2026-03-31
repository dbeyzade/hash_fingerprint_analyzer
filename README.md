# Hash Fingerprint Analyzer

Hash Fingerprint Analyzer is a Flutter app that converts hex payloads into spectrogram-style signals, extracts fingerprint hashes, and finds common patterns across multiple datasets.

## Features

- Single and batch analysis for hex payloads
- Spectrogram and peak constellation visualization
- Fingerprint generation with SHA-256 based short hashes
- Common fingerprint discovery across analyzed inputs
- Similarity matrix based on Jaccard index
- Report export to local app documents directory

## Run Locally

```bash
flutter pub get
flutter run
```

## Verify Quality

```bash
flutter analyze
flutter test
```

## iOS Release Build (App Store Prep)

1. Open Xcode once to ensure signing is configured:
```bash
open ios/Runner.xcworkspace
```
2. In Xcode, set Team and Signing for target Runner.
3. Validate a non-signed CI build:
```bash
flutter build ios --release --no-codesign
```
4. Build signed archive in Xcode:
	Product -> Archive
5. Upload to TestFlight from Organizer.

## App Store Assets

Use these files before submission:

- docs/app_store_metadata.md
- docs/release_checklist.md

## Package Identifiers

- iOS Bundle ID: com.dogukanbeyzade.hashfingerprintanalyzer
- Android Application ID: com.dogukanbeyzade.hashfingerprintanalyzer
