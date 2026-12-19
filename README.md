# GeoStamp Pro

<img src="docs/icon.png" width="84" alt="GeoStamp Pro">

Take photos with a visible map, street address, GPS coordinates and local time. Add a company logo and a QR code that opens the location in Google Maps.

**[Open the camera](https://geostamp-apk.vercel.app/camera/)** · **[Download the Android APK](https://github.com/banke2408/geostamp-pro/raw/refs/heads/main/GeoStamp-Pro-arm64.apk)** · [Website](https://geostamp-apk.vercel.app/) · [MIT license](LICENSE)

| Platform | Get started |
| --- | --- |
| Android | Open the signed 1.0.0 APK (26 MB) on an ARM64 device running Android 7.0 or later and tap **Install**. If you temporarily allow installation from your browser, you can turn that permission off afterward. |
| iPhone | Open the web camera in Safari. Tap **Share → Add to Home Screen** for quick access. Tap **Logo & stamp settings** to choose a logo or move the stamp to the top or bottom edge. |
| Native iOS | The Flutter project includes an iOS target. It still needs Xcode signing and testing on an iPhone. |

The Android APK has SHA-256 digest `32a73feda2b105bde56bfcf21f3549a82aa12e4006ad62464bf7c33aa9aac019`.

Anyone who receives a stamped image can read its location, including through the QR code. The web camera starts with GPS, map and address enabled. You can disable them before capture. The Flutter app starts with online lookups off.

[Privacy notice](docs/PRIVACY.md) · [Verification results](docs/QA.md) · [Release guide](docs/RELEASE.md) · [Third-party notices](THIRD_PARTY.md)

## Web camera

The [website](website/) contains a standalone browser camera and one server function for reverse geocoding. Photo composition runs in the browser. To run the full site from a clone, install Node.js and the Vercel CLI, then run the following commands.

```sh
cd website
vercel dev
```

Open `/camera/` on the local server. For a phone, use an HTTPS deployment. For a static preview, run `python3 -m http.server 8000` inside `website/` and visit `http://localhost:8000/camera/`. The static server does not run the address function. You can add an address manually after capture.

For Vercel, select **website** as the project root and the **Other** preset. No Flutter build is needed for the web camera. When changing cached assets, update the version and file list in [sw.js](website/sw.js). For a fork, replace the production links and QR assets with your own before deploying. See [provider usage](THIRD_PARTY.md#running-a-public-instance).

## Flutter app

The mobile app includes a local gallery, private vault, photo and video capture, reports and offline stamping. Install Flutter and the platform tools before building.

### Android emulator screenshots

These are captured screens from the release APK. The test camera supplies the pixel pattern.

<img src="docs/onboarding.png" width="185" alt="Onboarding"> <img src="docs/permissions.png" width="185" alt="Permission explanation"> <img src="docs/camera-emulator.png" width="185" alt="Camera without GPS"> <img src="docs/studio-emulator.png" width="185" alt="Stamp studio">

### Run locally

Use Flutter 3.50.3 stable (Dart 3.14.3), Java 21, Android SDK 36, build-tools 36.0.0 and NDK 28.2.13676358. Android minimum API 24. For iOS use a Mac with full Xcode, a physical iPhone on iOS 15+ and a provisioning team. Some plugins may require CocoaPods alongside Swift Package Manager.

From the repository root, run the following commands with Flutter on your PATH.

```sh
flutter doctor -v
flutter pub get
flutter analyze
flutter test
flutter devices
flutter run
```

The project includes launcher assets. Regenerate them from the Flutter vector mark with `flutter test tool/icons.dart`. For Android and iOS release builds, signing, external services and distribution see [Release guide](docs/RELEASE.md). See [QA checklist](docs/QA.md) for manual verification.

## Using the Flutter camera

- Choose English or हिन्दी. Review the camera, location and gallery options. Skipping permissions keeps the library and settings available. Use **Review permissions** to retry, or **Open Settings** for a permanent denial.
- The camera bar provides flash, timer, framing, grid, secure mode and settings. Tap the preview to focus, pinch to zoom, or tap the zoom number. The layers icon opens the stamp studio. The last thumbnail opens the gallery.
- The GPS chip reports horizontal uncertainty in metres. Green means precise permission, no reported mock flag and uncertainty at most 25 m. Amber indicates a weaker, approximate, mock or missing reading. This is a quality indicator based on the device estimate, not a satellite signal measurement. Tap to inspect status.
- A fix more than 30 seconds old, more than two seconds in the future or outside valid ranges is rejected. Wait or explicitly capture without coordinates. The clock and GPS are device supplied. Neither the signature nor the sensor can establish that a location is true.
- Choose one of eight styles. Adjust type, accent, opacity, map size, date, placement, fields, QR, custom text and logo. Preview the result in the viewfinder. The static studio uses the current time and intentionally shows no sample location.
- Standard photos use the highest still resolution exposed by the camera plugin. The app center-crops the selected aspect ratio without upscaling, composites the stamp into pixels and encodes JPEG at the selected quality. Missing sensor fields are omitted. Optional originals are stored separately inside the app. Use **Details** to export them.
- Video is limited to 30 seconds per clip. Start a clip with the red shutter, tap again to stop and keep the app open through rendering. The visible overlay uses the time and location at the start of recording. It does not follow a route. Microphone permission is requested only when entering video with audio enabled. Leaving during recording cancels the clip.
- Set a project in Settings before capture. The gallery groups records into logical date, place or project folders. Long press to select several, then use the menu to share, export a PDF contact report or export a CSV history. With no selection the menu uses the current filtered results. Tap a photo for zoom, favorite, details, verification or deletion. Tap the image to hide controls.
- JPEG EXIF location is off by default. Switch it on under Privacy & security. Visible stamps and QR codes remain readable when EXIF is absent. Unmodified originals may contain camera metadata. Deleting an app copy leaves all separately saved and shared copies intact.

## Secure mode

Tap the camera lock and authenticate using device biometrics or device credentials. The blue lock and Vault badge indicate the separate private library. Tap the lock again to leave. Backgrounding clears the vault session and locks the app. The optional app lock covers normal records on return too.

Private capture reads a single in-memory camera stream frame instead of creating a raw file. Its resolution, orientation and torch support depend on the camera backend. Private capture has no video, online lookups or automatic public save. File data, originals, thumbnails and record contents use independent AES-256-GCM messages with random nonces and authenticated file labels. The app stores the vault key through flutter_secure_storage and gates access with local_auth. The database still reveals identifiers, counts and private flags. Settings, including the current project and logo, are shared preferences outside the vault.

SHA-256 covers the stamped media. Optional Ed25519 signs its digest and capture fields with a device key. Verification compares the local public key as well. This is local integrity checking, not third-party attestation. Losing keys, clearing app data or uninstalling may make records unrecoverable. Confirmed export creates an unencrypted copy and the system share sheet may create temporary files. Android uses FLAG_SECURE while protected. iOS obscures the app switcher, but cannot reliably prevent screenshots. Do not rely on the app on a compromised device. File removal and SQLite secure deletion cannot guarantee physical erasure on flash storage.

## Flutter services

Online services are off initially. They run only with consent in standard mode. Coordinates go to the platform geocoder, rounded coordinates to Open-Meteo and the viewed map area to the tile provider. Maps, navigation and export each require an explicit action. A nearby result can be reused within 20 m. Geocoding depends on regional coverage. Missing address fields are never synthesized. Each interactive map requests consent. Without network access, local camera, sensor readings, stamps, gallery and vault continue to work. Cached map tiles may be available.

Use `flutter run --dart-define-from-file=.env.example` to override the public tile template. Never place secrets in Dart defines or in the repository. Source attribution and usage constraints are listed in [Release guide](docs/RELEASE.md).

## Code layout

| Path | Responsibility |
| --- | --- |
| lib/core | Models, freshness, preferences, Riverpod session and authentication |
| lib/services/location.dart | Geocoder, weather and map tile composition |
| lib/services/stamp.dart | Shared preview painter and full-size still export |
| lib/services/private_capture.dart | In-memory BGRA and YUV capture |
| lib/services/library.dart | SQLite catalog, media, encryption, integrity and signatures |
| lib/services/reports.dart | Sharing, PDF and CSV |
| lib/services/video.dart | Native video composition |
| lib/ui | Onboarding, camera, vault, gallery, settings and policy |
| android and ios | Platform permissions, signing and lifecycle integration |

## Contributing

Use a branch for changes. Run `flutter analyze` and `flutter test` for Flutter changes. For web changes, run `node --test test/web-camera.test.mjs` with Node 22.18 or later and check the browser cases in [QA](docs/QA.md). Use simulated locations for examples. Do not include private photos, credentials or signing keys in issues or pull requests.

## License

Original code is available under the [MIT license](LICENSE). See [third-party notices](THIRD_PARTY.md) for fonts, libraries, service terms and the sample photograph.
