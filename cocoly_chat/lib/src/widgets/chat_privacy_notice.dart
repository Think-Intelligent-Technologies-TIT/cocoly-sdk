import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../theme/chat_theme.dart';

class CocolyChatPrivacyNotice extends StatelessWidget {
  const CocolyChatPrivacyNotice({
    super.key,
    required this.organizationName,
    required this.url,
  });

  final String organizationName;
  final String url;

  String get _noticeOwner {
    final uri = Uri.tryParse(url);
    if (uri?.path == '/privacy' &&
        const {
          'usecocoly.app',
          'app.usecocoly.app',
          'localhost',
          '127.0.0.1',
        }.contains(uri?.host)) {
      return 'Cocoly';
    }
    return organizationName;
  }

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    decoration: BoxDecoration(
      color: CocolyChatTheme.surface,
      borderRadius: BorderRadius.circular(8),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(PhosphorIconsRegular.info, size: 16),
        const SizedBox(width: 8),
        Expanded(
          child: Wrap(
            spacing: 3,
            children: [
              Text(
                'By sending a message, you agree to $_noticeOwner’s',
                style: CocolyChatTheme.text(13),
              ),
              InkWell(
                onTap: () async {
                  final uri = Uri.tryParse(url);
                  if (uri == null ||
                      uri.scheme != 'https' ||
                      !await launchUrl(
                        uri,
                        mode: LaunchMode.externalApplication,
                      )) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Could not open the privacy notice.'),
                        ),
                      );
                    }
                  }
                },
                child: Text(
                  'privacy notice',
                  style: CocolyChatTheme.text(
                    13,
                    weight: FontWeight.w700,
                  ).copyWith(decoration: TextDecoration.underline),
                ),
              ),
              Text('.', style: CocolyChatTheme.text(13)),
            ],
          ),
        ),
      ],
    ),
  );
}
