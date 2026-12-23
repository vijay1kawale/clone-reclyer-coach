# Recycle Coach

Flutter Android implementation of the Recycle Coach demo inspected over USB on a Moto G34 5G. The Android application ID is `com.eprbox.recyclecoach`.

## Run

Use Flutter 3.24.5 or a compatible newer version, Dart 3.5.4 or later, JDK 17, and the Android SDK with platform 35. Connect an Android device with USB debugging enabled and run:

```powershell
flutter pub get
flutter analyze
flutter test
flutter run
```

Build an ARM64 APK for USB installation with:

```powershell
flutter build apk --release --target-platform android-arm64
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

The release-mode APK uses the generated project’s debug signing configuration for sideloading.

## Walkthrough

1. Start setup and accept the privacy notice. Choose **Canada**, search for **Toronto**, then enter **35 Admiral** and select **35 Admiral Rd**.
2. On Home, search for **glass** and open **Glass Bottles and Jars**. Use the two detail tabs to view collection requirements and nearby depot addresses, then return to Home to browse the collection calendar.
3. Open **Edit Reminders** to turn pick-up and event reminders on or off. Choose one lead time for all collections or customize Organics, Recycling, Garbage, Yard Waste, Holiday, and Christmas Trees separately. Each reminder can be set 1 hour, 12 hours, 1 day, 2 days, or 1 week in advance; changes save automatically. Allow Android notifications to receive locally scheduled alerts. The calendar and alerts use a Toronto demo schedule.
4. In **Discovery → Recycling for kids!**, choose **Ages 3–5**, **6–8**, or **9–12** to open the matching multi-page Recycle Coach activity packet in the Android browser. The same packet links are available under **Settings → Kids’ Activity Packets**. An internet connection is required.
5. In **Help**, open a topic and save or share a support draft. **Settings** also contains the selected address, notification preferences, kids’ packets, and the **My Badges** empty state.

The bundled dataset covers the Toronto demo and the example addresses observed on the phone. Calendar entries, material guidance, notifications, and poll responses are local. Kids’ activity packet links open the matching multi-page PDFs on the Recycle Coach CDN and require an internet connection. Live municipality coverage, push feeds, shared poll results, and support submission require service integrations. Address selection and preferences persist on the device.

## Smart Waste Monitoring map

The **Map** tab adds the Smart Waste Monitoring / Sensoneo Citizen workflows observed on the USB-connected phone: address search, map pan/zoom, commodity filters, device-location search, marker grouping, point details, directions, bin-code scanning and RFID entry. The map also links back to the Recycle Coach collection calendar and pickup reminders.

The filter page follows the reference layout with a **Commodity** selector, **Hide full containers**, and **Reset Filter**. The local selector includes the tenant categories inspected on the phone; Sensoneo supplies the authoritative, municipality-specific list. **Hide full containers** is shown but disabled because the demo map source does not provide live fill readings.

Point reports follow the observed two-step flow: choose **Bin damaged**, **Bin inaccessible**, **Bin site polluted**, **Sack damaged**, **Bin lid damaged**, **Bin full**, or **Other problem**, then attach a photo, scan or enter an RFID code, and save a local draft. Drafts are not submitted to Sensoneo.

The map uses OpenStreetMap tiles and public recycling-point data from OpenStreetMap. Address searches use OpenStreetMap's Nominatim service. Device location is requested only when the user taps the location button. OpenStreetMap points are community-mapped locations and are **not confirmed Sensoneo-monitored bins**. The app therefore does not show invented fill levels or availability.

Sensoneo account sign-in, live sensor fill levels, RFID/QR bin lookup, and sending issue reports are not connected. Scans and reports are not sent; issue reports can be saved locally as unsent drafts. Completing those live workflows requires Sensoneo's authorized API/service access, account configuration, and municipality data. Do not put service secrets in the mobile client. Map search and point loading require an internet connection and may be unavailable or rate-limited by the public map services.

## Original app artwork and type

Artwork and the Yantramanav font are bundled with the installed app. The glass bottle and plastic tub photographs come from its on-device Toronto example screens.
