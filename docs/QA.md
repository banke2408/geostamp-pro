# Validation plan

Run `flutter analyze` and `flutter test`. Automated tests cover freshness, time-zone persistence, CSV escaping, image compositing at native crop dimensions, QR, EXIF, template differences, encryption, authentication of ciphertext, signing, private/public separation, deletion, layout and language switching. Test coordinates are fixtures in test files only.

## Local results · 18 December 2026

Flutter 3.50.3, Java 21 and the Android 15 ARM64 emulator were used. The 15 automated tests passed. Flutter analysis and the Android vital release lint report found no issues. Android build warnings include the cryptography_flutter plugin's legacy Kotlin Gradle plugin use. Recheck that dependency when upgrading Flutter.

| Check | Observation |
| --- | --- |
| Release APK | Built, verified using apksigner, installed and launched on API 35 |
| App Bundle | Built for arm64, ARMv7 and x86_64. Android bundletool 1.18.3 validate passed. The signing certificate fingerprint matched the APK. jarsigner verified the archive and warned about a self-signed, untimestamped certificate and differences in how streaming JAR readers see manifest ordering. Test through Play Console before publication. |
| Permissions | Denied camera and location, recovered via Review permissions, granted foreground location from system settings |
| Standard capture | Captured with no GPS after confirmation, then with the emulator's own location. Inspected an exported 1392 × 1856 JPEG outside the app and verified the visible time, coordinates, accuracy, altitude and direction. These are simulated sensors, not a real-world accuracy test. |
| Gallery | Favorite persisted, exported JPEG SHA-256 matched the record, viewer verification passed |
| Video | Short silent clip reached Movies and the in-app player with a visible start stamp |
| Vault | Device PIN fallback, protected screenshot, private capture, no new photo in public Pictures, app locked after backgrounding |
| Reports | PDF reached the Android share sheet. CSV opened the chooser without a compatible receiver installed. No external sharing was performed. |
| iOS | Swift syntax parsed. Xcode project, entitlements and Info.plist passed plutil checks. No full Xcode, IPA, Apple signing or iPhone test. |

The following gates are still required for store readiness. Online lookups, audio, real biometrics and device-specific sensor behavior have not been verified on physical hardware.

## Real-device release gates

- Start clean on Android and iOS. Skip all permissions, retry the camera, deny permanently and return from settings. Exercise approximate, precise and disabled location services. Confirm no microphone prompt on the photo path or silent video.
- Check portrait and landscape, square, wide framing, multiple native resolutions, focus, front/rear, supported flash modes, timer cancellation and zoom. Compare visible stamps on a full-size saved file with the preview. Verify time zone after a device zone change.
- Test with no network and online options disabled, then approve each provider separately. Verify the device location against a known reference, wait for an old fix, and test mock warnings only on test hardware. Verify location, map pin, temperature and address availability, and missing-data behavior.
- Inspect stamped EXIF both ways and compare originals. Try QR, long Hindi addresses, both themes, logos, project filters, sharing, navigation, multiple deletion, CSV and PDF on another device.
- Verify biometric success, cancellation and device credential fallback. Take a vault photo and verify it is absent from Photos and the public library. Relaunch and authenticate. Check app-switcher cover, Android screenshot blocking and explicit vault export. Test key invalidation on a disposable installation.
- Record and play short videos with audio on and off, rotate, interrupt and check saved files. Verify permissions, thumbnail, watermark and start time. Test low memory, low storage, provider timeouts, repeated capture and battery drain before release.

## Web camera checks

Run `node --test test/web-camera.test.mjs`. For browser checks, serve the site from localhost or HTTPS.

1. Check the initial GPS and address toggles. Verify that no lookup starts before camera activation.
2. Select an image in Logo & stamp settings. Check that it persists on reopening in the same browser and disappears after removal.
3. Capture portrait and landscape photos. Confirm the stamp touches the selected edge. Scan the exported JPEG and compare the map coordinates to the printed numbers.
4. Disable GPS and check that the location and QR code disappear. Deny location access and check the time-only fallback.
5. Block network access and check that manual address entry and JPEG saving still work. Restore connectivity, edit the address and confirm there is no old text underneath.
6. On an iPhone, test Safari and a Home Screen installation, including real sensors, the image picker and Share → Save Image.

The browser fixture checks used simulated camera and GPS input. Portrait and landscape JPEG location codes decoded correctly. The time-only JPEG had no location code. Physical iPhone testing remains outstanding.
