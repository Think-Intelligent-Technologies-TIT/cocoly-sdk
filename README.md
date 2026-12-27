# Cocoly Flutter SDK

This folder contains the native Flutter SDK. It can move to a separate repository later.

## Where the code lives

```text
cocoly-sdk/
  cocoly_chat/
    lib/cocoly_chat.dart                 Public package exports
    lib/src/installation_client.dart    Installation model and API client
    lib/src/models/                   Chat data models
    lib/src/data/                     Native HTTP transport and secure visitor sessions
    lib/src/state/                    Conversation and message state
    lib/src/theme/                    Flutter theme values
    lib/src/widgets/                  Bubble, sheet, home, conversation, composer, avatars
    lib/src/calls/                    Native LiveKit call screen and navigation
    assets/                           Fonts, logo, icons, chat sounds, and call hold cue
    doc/                              Flutter assets, mobile API, and parity status
    example/lib/main.dart             Minimal Flutter host app
    test/                             Chat, call, transport, and layout tests
```

The widget, page, and audio calls use native Flutter controls. Calling is built into `cocoly_chat`; customers install one package. `flutter_svg` renders the branded chat mark; `phosphoricons_flutter` supplies interface icons. No WebView or customer Firebase setup is involved.

The public integration accepts only an installation ID. The package detects iOS or Android itself. The example uses a replaceable in-memory data source for offline preview and can use the public Cocoly installation for live testing after the mobile API is deployed. The server routes for settings, sessions, messages, attachments, components, and live change signals are implemented locally; several browser features remain. See [parity status](cocoly_chat/doc/PARITY.md) and [the mobile API](cocoly_chat/doc/MOBILE_API.md).

## Local checks

```sh
cd cocoly-sdk/cocoly_chat
flutter pub get
flutter analyze
flutter test
cd example && flutter run
```

From the repository root, verify the Flutter HTTP transport against the seeded mobile API emulator:

```sh
cd server
COCOLY_FLUTTER_E2E=1 npm run test:mobile-chat:emulator
```
