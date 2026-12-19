# Distribution checklist

## Android

1. Confirm the application ID in android/app/build.gradle.kts, namespace and matching Kotlin package before first publication. The default is app.geostamp.geostamp_pro. Update the map user agent if you change the ID. Bump version and build number in pubspec.yaml for updates.
2. For an existing listing, reuse the private upload key. Keep a protected backup outside the checkout. Copy only the configuration to android/key.properties and set the absolute path to your key. Never commit signing keys or passwords.
3. For an independent new app, generate your own key only if one does not exist. Run the following in a private directory. The tool prompts for your password.

```sh
keytool -genkeypair -keystore upload.p12 -storetype PKCS12 -alias geostamp-upload -keyalg RSA -keysize 3072 -validity 10000
```

Copy android/key.properties.example to android/key.properties and replace the placeholders locally. The PKCS12 store and key passwords should match. Without a signing file the Gradle project uses the developer debug certificate for local testing. Never distribute a debug-signed build.

```sh
flutter pub get
flutter analyze
flutter test
flutter build apk --release --target-platform android-arm64
flutter build appbundle --release
"$ANDROID_HOME/build-tools/36.0.0/apksigner" verify --verbose --print-certs build/app/outputs/flutter-apk/app-release.apk
jarsigner -verify build/app/outputs/bundle/release/app-release.aab
```

The APK targets current ARM64 phones. Omit the target flag for a larger universal APK. Upload the AAB to an internal Play Console track. Confirm the upload certificate and configure [Play App Signing](https://developer.android.com/studio/publish/app-signing). Review target API requirements, sensitive permissions and Data safety for actual provider behavior. Test updates against a previous build before promoting to production.

## iOS

1. Install full Xcode and its iOS SDK, choose Xcode as the active developer directory, run flutter doctor and install any reported dependencies. Use the same Flutter SDK for both platforms.
2. Run `flutter pub get` and `BYPASS_PERMISSION_LOCATION_ALWAYS=1 flutter build ios --config-only`. Open ios/Runner.xcworkspace. Use Runner's Signing & Capabilities to choose a team, register a unique bundle identifier and confirm the Keychain entitlement. Use iOS 15 or later. Keep the location plugin in foreground-only mode. Review Info.plist descriptions for the intended audience.
3. Resolve Swift packages. If using CocoaPods fallback, enable PERMISSION_CAMERA=1 and PERMISSION_MICROPHONE=1 for permission_handler and BYPASS_PERMISSION_LOCATION_ALWAYS=1 for geolocator_apple in the Podfile post_install configurations. Run pod install.
4. Test on a physical device including camera orientation, biometrics, photo add permission, cold starts, vault persistence and lockout. Run `BYPASS_PERMISSION_LOCATION_ALWAYS=1 flutter build ipa --release` using the distribution team. Inspect build/ios/ipa and validate the archive with Xcode before TestFlight. Complete export compliance and [App Privacy Details](https://developer.apple.com/app-store/app-privacy-details/) based on shipped behavior.

## Maps and weather

The default provider is OpenStreetMap raster tiles. No Google SDK or key is required. Navigation uses a Google Maps HTTPS link after confirmation. For a Google Maps SDK migration, create separate Android and iOS platform keys in Google Cloud, enable the two native Maps SDKs and restrict each key to its API and signing identity or bundle ID. Integrate the Google Maps Flutter plugin, inject Android configuration via a local manifest placeholder and iOS via a local xcconfig, then update consent and attribution. Google SDK keys are not interchangeable with a tile URL. Do not point this app at undocumented Google tile URLs.

Review the [OSM tile usage policy](https://operations.osmfoundation.org/policies/tiles/) and [attribution rules](https://www.openstreetmap.org/copyright). Use a contracted or self-hosted OSM provider before high-volume release. Changing TILE_URL also requires matching user-facing consent and attribution. Never put private credentials in app assets. The default [Open-Meteo free endpoint](https://open-meteo.com/en/terms) is for non-commercial use. For commercial release, disable it or obtain a suitable plan, keep any private key server-side and disclose any additional processing before use.

## Both stores

Prepare original screenshots on supported screen sizes, icon, feature description, support contact, publicly accessible privacy policy, localized permission text, age rating and test instructions. Verify licenses for fonts, map data and weather. Review data retention, sharing, backups, account-free behavior and any local disclosure obligations with the publisher. Do not advertise tamper-proof evidence, guaranteed survey accuracy, secure physical erasure or guaranteed screenshot prevention. Sign off the QA checklist before rollout. No store upload is automated by this repository.
