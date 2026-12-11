# Nexus

Nexus is a real-time community platform for gamers and developers. Members can create public or invite-only communities, join text channels, find other accounts by unique username, send persistent direct messages, share images, and place one-to-one video calls.

There are **no seeded users, demo conversations, or generated chat messages**. When Firebase is not configured, Nexus shows setup guidance instead of sample content.

## App screens

- **Communities** — create servers, browse and join public communities, or join invite-only communities with a code. Owners can promote admins or remove members; owners and admins can create/remove channels, moderate messages, and delete communities.
- **Messages** — search for an exact username, open a saved one-to-one conversation, exchange real-time messages, edit/delete your messages, view typing/read status, and share compressed photos.
- **Calls** — start or answer a simulated one-to-one call from a direct conversation. Ringing, answer/decline, mute status, and hang-up sync through Firestore; the app does not transmit audio or video.
- **Profile** — account details, in-app notification information, and on-device text recognition with ML Kit.

The app uses Flutter and Riverpod. Firebase Authentication owns accounts, while Firestore stores profiles, communities, memberships, channels, messages, compressed inline photos, and simulated-call signaling. Photos are limited to 500 KB and stored in message documents so chat media works without a Firebase Storage bucket. New direct and community messages show in-app alerts while Nexus is open. Background push delivery is not configured because it requires a trusted server sender; incoming call dialogs also require both users to have the app open. A typed Dio integration for GitHub project data remains available in the codebase but is not displayed in the Communities screen. Firestore local persistence is enabled.

## Requirements

- Flutter stable and Dart (use the versions supported by `pubspec.yaml`)
- A Firebase project with Authentication and Cloud Firestore enabled
- Firebase CLI and FlutterFire CLI
- Node.js 20+ only if deploying Cloud Functions for push notifications

## Local setup

1. Install Flutter dependencies:

   ```sh
   flutter pub get
   ```

2. Configure Firebase for the platforms you want to run:

   ```sh
   dart pub global activate flutterfire_cli
   flutterfire configure
   ```

   Follow the CLI prompts for the Firebase project and platforms. In Firebase Console, enable **Email/Password** sign-in and create Firestore. Google sign-in and Storage are optional. The app can open without Firebase platform configuration, but account, community, messaging, photo sharing and simulated calls require it.

3. Deploy the Firestore security rules:

   ```sh
   firebase login
   firebase use YOUR_FIREBASE_PROJECT_ID
   firebase deploy --only firestore:rules
   ```

   Do not use permissive test rules. The included rules restrict username claims, profile writes, community visibility, community roles, membership management, invite-based joining, channel access, message editing/deletion, direct-message membership, receipts, call participation, inline photo size, and per-participant mute updates.

4. Run on a connected device or emulator:

   ```sh
   flutter run
   ```

   Build a release Android APK:

   ```sh
   flutter build apk --release
   ```

   The universal APK is written to `build/app/outputs/flutter-apk/app-release.apk`. Use `flutter build apk --release --split-per-abi` for smaller device-specific APKs.

## Browser preview

Run the web target locally:

```sh
flutter run -d web-server --web-hostname 127.0.0.1 --web-port 7357
```

Open `http://127.0.0.1:7357` in a browser. Web is useful for layout previews; image picking and ML Kit OCR require platform-specific support.

## Data model

- `users/{uid}` — public username, display name and photo URL.
- `usernames/{username}` — immutable unique username-to-UID claim.
- `users/{uid}/communities/{communityId}` — the signed-in user’s membership index.
- `communities/{communityId}` — community metadata and public/invite-only visibility.
- `communities/{communityId}/members/{uid}` — role and join information.
- `communities/{communityId}/channels/{channelId}/messages/{messageId}` — channel messages.
- `directMessages/{sortedUidPair}/messages/{messageId}` — private one-to-one messages and receipts.
- `directMessages/{sortedUidPair}` and channel documents — latest-message metadata used for foreground in-app alerts.
- `calls/{callId}` — private call signaling state.

Direct-message and channel photos are embedded as optimized image data in Firestore messages and limited to 500 KB each. Firestore offline persistence lets cached data remain visible and queues supported writes for synchronization when the device reconnects.

## Project layout

```text
lib/
├── models/
├── providers/
├── screens/
├── services/
├── utils/
├── widgets/
└── main.dart
```

## Repository hygiene

`.gitignore` excludes build output and caches, signing keystores, generated Firebase configuration (`google-services.json`, `GoogleService-Info.plist`, `lib/firebase_options.dart`, and `.firebaserc`), service-account JSON, runtime configuration, and `.env` files. Run `flutterfire configure` locally to generate platform credentials. Do not commit those generated files.

The technical project report is `docs/Nexus_Technical_Project_Report.pdf`.

## Checks

```sh
flutter analyze
flutter test
```

`flutter analyze` reports no issues. `flutter test` covers username rules, inline image limits, GitHub response parsing, and the unconfigured startup screen.

Before public release, configure Firebase App Check, quotas/billing, OAuth credentials, platform signing, a trusted push-notification sender if background alerts are required, abuse reporting/moderation, and privacy disclosures. Test the deployed rules with the Firebase Emulator Suite and two separate accounts before launch.
