# GeoStamp Pro privacy notice

Version 1.0 · December 2026

## Web camera

The browser draws the stamp locally. GeoStamp Pro does not upload photos or logos. A selected company logo is resized and saved in this browser until removed in Logo & stamp settings or cleared with site data. Custom labels last for the session. Save the photo before leaving or taking another one.

GPS, the location QR code and map lookups start enabled. With location permission and online lookups enabled, the browser sends coordinates to the Vercel address function, which queries Photon. The browser also requests tiles from OpenStreetMap. These services may receive network information such as IP addresses. The web app caches its public files for offline use. The address function does not save a location history. Switch off Map & full address to avoid online lookups, or switch off GPS for a time-only photo. Scanning a location QR code can open the printed coordinates in Google Maps.

## Flutter mobile app

GeoStamp Pro works without an account. Your phone stores your captures, thumbnails, project names, visible stamps, timestamps and capture details. The app has no advertising or analytics SDK. It does not automatically send photos to a developer server.

## Device access

- The camera supplies the visible preview and captures. Microphone access applies only to the video mode with sound enabled.
- Foreground location supplies coordinates, accuracy, altitude and the sensor reading time. You can skip location, allow approximate access or change permissions in system settings. The app does not request always-on location.
- A device photo picker provides an optional logo. The device library may receive a copy of standard captures when automatic saving is enabled. System photo synchronization and backup settings can affect these copies.
- The operating system handles biometric and device authentication. The app receives an authentication outcome and does not store your fingerprint, face or device passcode.

## Optional processing outside the device

Online lookups start disabled. In Settings you can separately approve or stop the following services.

| Service | Information used | Purpose |
| --- | --- | --- |
| Device geocoder | Current coordinates | Retrieve available address fields |
| [OpenStreetMap](https://osmfoundation.org/wiki/Privacy_Policy) | IP address and requested tile area | Display and stamp map tiles |
| [Open-Meteo](https://open-meteo.com/en/terms) | IP address and coordinates rounded to three decimal places | Show current temperature |

Opening the photo map asks before requesting map tiles. Opening directions asks before sending coordinates to Google Maps. These providers have their own retention practices. Map tiles may be cached on the device. Automatic online lookups and public saving are disabled during secure capture.

## Retention and sharing

Review items in the gallery and use Delete to remove them from the app. Clear the stamp tile cache under Storage. Your selected logo and project name are app preferences. The private vault encrypts its media and records. It does not hide file counts or protect exported copies. Uninstalling the app or losing its keys may permanently remove access to private photos.

Shared files, PDF reports, CSV exports, visible stamps and QR codes can disclose your location and time. Turning off GPS metadata does not hide information drawn on an image. Original photos can contain camera metadata. Other apps may retain exported files, including temporary shared files. Delete public and shared copies separately. File deletion cannot guarantee forensic erasure.

For public issues, use the [project repository](https://github.com/banke2408/geostamp-pro/issues). Keep personal information, photographs and coordinates out of public reports.
