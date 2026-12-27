# Flutter host example

This app integrates the local `cocoly_chat` package through `pubspec.yaml`. Its host screen shows the native bubble; the button opens the full chat page. By default, it uses local preview data.

```sh
cd cocoly-sdk/cocoly_chat/example
flutter pub get
flutter run
flutter test
```

On an iOS or Android emulator, the host integration test checks the sheet-to-page conversation flow:

```sh
flutter test integration_test/chat_host_test.dart -d <device-id>
```

After the server mobile API is deployed, run against Cocoly's public live chat installation:

```sh
flutter run --dart-define=COCOLY_CHAT_LIVE=true
```

For a local API with a seeded installation:

```sh
flutter run --dart-define=COCOLY_CHAT_LIVE=true \
  --dart-define=COCOLY_CHAT_BASE_URL=http://localhost:PORT \
  --dart-define=COCOLY_CHAT_INSTALLATION_ID=your-seeded-installation-id
```

On Android emulator, use its host loopback address instead of `localhost`.

The package itself bundles Figtree, the Cocoly mark, launcher icon, and sounds. The host app does not need to copy those assets.

To preview the launcher's floating questions without a server, add `--dart-define=COCOLY_CHAT_FLOATING_PREVIEW=true`.

Native audio calling is included in `cocoly_chat` and uses the same bubble and dedicated page. It becomes available when the live installation enables calling. The host app includes the microphone and audio routing permission declarations required by iOS and Android.
