import 'dart:convert';
import 'dart:io';

const _liveInstallationId = 'widget-4e27ffc92d214a06b31addc7e587780e';

/// Read-only check of the public mobile installation contract.
///
/// Run from this package with `dart run tool/check_installation.dart`.
Future<void> main(List<String> arguments) async {
  if (arguments.length > 2) {
    stderr.writeln(
      'Usage: dart run tool/check_installation.dart [installationId] [baseUrl]',
    );
    exitCode = 2;
    return;
  }
  final installationId = arguments.isEmpty ? _liveInstallationId : arguments[0];
  final baseUrl = Uri.tryParse(
    arguments.length < 2 ? 'https://usecocoly.app' : arguments[1],
  );
  if (installationId.isEmpty ||
      baseUrl == null ||
      !baseUrl.hasAuthority ||
      !{'https', 'http'}.contains(baseUrl.scheme)) {
    stderr.writeln(
      'Provide a non-empty installation ID and an HTTP(S) base URL.',
    );
    exitCode = 2;
    return;
  }

  final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
  try {
    for (final platform in const ['ios', 'android']) {
      final url = baseUrl.replace(
        path:
            '${baseUrl.path.replaceFirst(RegExp(r'/$'), '')}/api/v1/mobile/installations/${Uri.encodeComponent(installationId)}',
        queryParameters: {'platform': platform},
      );
      final request = await client
          .getUrl(url)
          .timeout(const Duration(seconds: 10));
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final response = await request.close().timeout(
        const Duration(seconds: 10),
      );
      final body = await response
          .transform(utf8.decoder)
          .join()
          .timeout(const Duration(seconds: 10));
      Map<String, dynamic>? payload;
      try {
        payload = jsonDecode(body) as Map<String, dynamic>;
      } catch (_) {
        // A non-JSON upstream response is a failed contract check.
      }
      if (response.statusCode != HttpStatus.ok) {
        final error = payload?['error'];
        final message = error is Map<String, dynamic>
            ? error['message'] as String? ?? 'No error message'
            : 'No error message';
        stderr.writeln('$platform: HTTP ${response.statusCode} ($message)');
        exitCode = 1;
        return;
      }
      final installation = payload?['installation'];
      final intro = installation is Map<String, dynamic>
          ? installation['intro']
          : null;
      if (installation is! Map<String, dynamic> ||
          installation['installationId'] != installationId ||
          installation['displayName'] is! String ||
          installation['organizationName'] is! String ||
          installation['privacyNoticeUrl'] is! String ||
          installation['voiceNotesEnabled'] is! bool ||
          installation['callingAvailable'] is! bool ||
          installation['callingEnabled'] is! bool ||
          intro is! Map<String, dynamic> ||
          intro['greeting'] is! String ||
          intro['heading'] is! String ||
          intro['description'] is! String) {
        stderr.writeln('$platform: invalid installation response');
        exitCode = 1;
        return;
      }
      stdout.writeln(
        '$platform: ready (${installation['organizationName']} / ${installation['displayName']})',
      );
    }
  } catch (error) {
    stderr.writeln('Could not reach the mobile installation API: $error');
    exitCode = 1;
  } finally {
    client.close(force: true);
  }
}
