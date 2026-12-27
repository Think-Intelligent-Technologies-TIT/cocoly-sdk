# cocoly_chat

Native Cocoly customer chat and audio calling for Flutter. The public integration takes a single `installationId`; the SDK detects Android or iOS. It does not use WebView or require Firebase setup in the host app.

```dart
import 'package:cocoly_chat/cocoly_chat.dart';

// Floating bubble and bottom sheet:
const CocolyChatWidget(installationId: 'your-public-installation-id');

// Dedicated route:
const CocolyChatPage(installationId: 'your-public-installation-id');
```

Both entry points include native LiveKit audio calling when the installation enables it. The host does not install a second package. The call presenter can be overridden for custom navigation or set to `null` to hide calling controls.

The native UI currently includes a launcher with dismissible floating questions, route-matched invitation card, home, conversation list, message history, replies, composer, searchable emoji picker, image/file selection, send/retry states, privacy notice, a first-message contact form, booking cards, photo thumbnails, voice note recording and playback, attachment download, and full-screen page. The default data source connects to Cocoly's mobile API and stores visitor sessions with `flutter_secure_storage`. The composer accepts one attachment up to 10 MB and streams its upload from disk. `file_picker` provides the native image and file selectors; camera capture is not included. The contact form uses `country_code_picker` and `phone_numbers_parser` so a visitor can enter a national phone number while the API receives a validated international number. Pass `pagePath` to `CocolyChatWidget` when your app uses unnamed routes and you want page-specific invitations; otherwise it uses the current named route or `/`.

Android hosts need `android.permission.INTERNET` for chat requests. Voice notes or the optional calling package also need microphone access: add `android.permission.RECORD_AUDIO` to the Android manifest and `NSMicrophoneUsageDescription` to the iOS `Info.plist`. The example app contains these declarations. No Firebase project, config file, or customer API key is required.

If the host app has account switching, remove its chat widget/page on logout, then revoke this device's visitor sessions before showing chat for the next account. Removing an open launcher also closes its chat sheet. Keep the same data source for the mounted chat and the logout action:

```dart
final source = CocolyRemoteChatDataSource();
// Pass `dataSource: source` to CocolyChatWidget or CocolyChatPage.
// On logout, remove that widget/page from the tree first.
await source.revokeSessions('your-public-installation-id');
source.close();
```

The mobile API is implemented in this repository and passes a focused emulator test. It has not been deployed, so the live installation ID will not answer mobile routes in production yet. The example defaults to local preview data and can be switched to the live installation after deployment with `--dart-define=COCOLY_CHAT_LIVE=true`. See [the mobile API](doc/MOBILE_API.md) and [parity status](doc/PARITY.md).

After deploying the mobile API, verify the public installation contract for both platforms without creating a visitor session:

```sh
dart run tool/check_installation.dart
```

The command defaults to Cocoly's live installation ID and `https://usecocoly.app`. Pass another installation ID and base URL as the first and second arguments when checking a local deployment.

## Local checks

```sh
flutter pub get
flutter analyze
flutter test
cd example
flutter run
flutter test integration_test/voice_note_test.dart -d 'iPhone 16 Pro'
flutter test integration_test/voice_recording_test.dart -d 'iPhone 16 Pro'
```

The package bundles Figtree, Cocoly artwork, chat sounds, and the call hold cue. The launcher uses `flutter_svg`; interface icons use `phosphoricons_flutter`. `emoji_picker_flutter` supplies searchable categories and skin tone selection without bundling an emoji font; the picker uses the English emoji set to limit app size. `audioplayers` plays chat sounds, call hold audio, and authenticated voice notes from a temporary cache file, which is removed when the player closes. `livekit_client` provides native audio calls. The mobile API converts WebM/Opus and Ogg voice-note downloads to AAC/M4A for iOS, so host apps do not need an extra codec package; deployment must provide `ffmpeg` for that conversion. The `file_picker` 11.x dependency preserves the example app's iOS 13 deployment target; 12.x and later require iOS 14.

If voice notes are enabled for the installation, iOS requires `NSMicrophoneUsageDescription` in the host app's `Info.plist`; Android requires `android.permission.RECORD_AUDIO`. The example app includes both. Recording uses `record` to create AAC/M4A and stops at four minutes, matching the browser duration limit.
