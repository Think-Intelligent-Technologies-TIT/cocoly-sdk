import 'package:cocoly_chat/cocoly_chat.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('bundles the Cocoly mark and chat sounds', () async {
    for (final path in [
      CocolyAssets.logo,
      CocolyAssets.incomingMessage,
      CocolyAssets.outgoingMessage,
      CocolyCallAssets.hold,
    ]) {
      final bytes = await rootBundle.load(
        'packages/${CocolyAssets.package}/$path',
      );
      expect(bytes.lengthInBytes, greaterThan(0), reason: path);
    }
  });
}
