# Third-party materials

The project [MIT license](LICENSE) covers the original GeoStamp Pro code. Bundled dependencies and media retain their own terms.

| Material | Source and terms |
| --- | --- |
| Noto Sans Devanagari | [SIL Open Font License](assets/OFL.txt) |
| DM Sans and Instrument Serif | [DM Sans license](website/assets/dmsans-license.txt) and [Instrument Serif license](website/assets/instrumentserif-license.txt) |
| QR Code Generator for JavaScript 2.0.4 | [Kazuhiko Arase](https://github.com/kazuhikoarase/qrcode-generator), [MIT license](website/camera/vendor/qrcode.LICENSE.txt) |
| Lago di Braies sample photo | [Samuele Errico Piccarini on Unsplash](https://unsplash.com/photos/grey-wooden-cabin-near-body-of-water-JEBqFu2AOOA), [Unsplash License](https://unsplash.com/license) |
| Map and address data | © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright), [Open Database License](https://opendatacommons.org/licenses/odbl/1-0/) |

Flutter and its dependencies retain their upstream licenses. See [pubspec.lock](pubspec.lock) for the dependency versions. After resolving dependencies, run `flutter pub deps` to inspect the tree.

## Running a public instance

The demo uses the [Photon public server](https://github.com/komoot/photon#demo-server) for occasional reverse lookups. Use a dedicated provider or self-host Photon for regular traffic. Follow the [tile policy](https://operations.osmfoundation.org/policies/tiles/) for maps. Keep attribution visible and use an identifying user agent or browser referrer. The Android weather option uses [Open-Meteo](https://open-meteo.com/en/terms). Check provider terms before redistributing or scaling the service.
