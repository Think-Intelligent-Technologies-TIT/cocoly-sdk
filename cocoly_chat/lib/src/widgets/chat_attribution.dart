import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../cocoly_chat.dart';

/// Attribution below the dedicated page's wide conversation panel.
class CocolyChatAttribution extends StatelessWidget {
  const CocolyChatAttribution({super.key});

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(4),
    onTap: () => launchUrl(
      Uri.parse('https://usecocoly.app/'),
      mode: LaunchMode.externalApplication,
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Powered by',
            style: CocolyChatTheme.text(
              12,
              color: CocolyChatTheme.secondaryText,
            ),
          ),
          const SizedBox(width: 6),
          Image.asset(
            CocolyAssets.logo,
            package: CocolyAssets.package,
            width: 16,
            height: 16,
          ),
          const SizedBox(width: 6),
          Text(
            'Cocoly',
            style: CocolyChatTheme.text(
              12,
              weight: FontWeight.w600,
              color: CocolyChatTheme.secondaryText,
            ),
          ),
        ],
      ),
    ),
  );
}
