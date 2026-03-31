# iOS Release Checklist

## Before Build
- [ ] Apple Developer membership is active
- [ ] Bundle ID is unique in your Apple account
- [ ] Signing Team selected in Xcode Runner target
- [ ] Version and build number updated in pubspec.yaml
- [ ] App icon and launch screen finalized
- [ ] Privacy policy URL prepared

## Local Validation
- [ ] flutter pub get
- [ ] flutter analyze
- [ ] flutter test
- [ ] flutter build ios --release --no-codesign

## Archive and Upload
- [ ] Open ios/Runner.xcworkspace in Xcode
- [ ] Product -> Archive
- [ ] Validate App in Organizer
- [ ] Distribute App -> App Store Connect -> Upload

## App Store Connect
- [ ] Fill app metadata (name, subtitle, description, keywords)
- [ ] Add support, marketing, and privacy URLs
- [ ] Upload required screenshots for all target devices
- [ ] Set pricing and availability
- [ ] Submit to TestFlight internal testing
- [ ] Submit for App Review

## TestFlight
- [ ] Add internal testers
- [ ] Add external testing group (optional)
- [ ] Verify crash-free startup and analysis flow
- [ ] Verify report export flow on real device
