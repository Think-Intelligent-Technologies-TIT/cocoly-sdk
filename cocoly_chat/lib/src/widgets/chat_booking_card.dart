import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/chat_message.dart';
import '../theme/chat_theme.dart';

class CocolyChatBookingCard extends StatelessWidget {
  const CocolyChatBookingCard({super.key, required this.booking});

  final CocolyBookingCard booking;

  @override
  Widget build(BuildContext context) {
    final url = Uri.tryParse(booking.url);
    final valid =
        url != null && (url.scheme == 'https' || url.scheme == 'http');
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: CocolyChatTheme.surface,
        border: Border.all(color: CocolyChatTheme.border),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            booking.title,
            style: CocolyChatTheme.text(15, weight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Text(
            '${booking.durationMinutes} minutes · Choose a time that works for you.',
            style: CocolyChatTheme.text(
              13,
              color: CocolyChatTheme.secondaryText,
            ),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: !valid
                ? null
                : () => launchUrl(url, mode: LaunchMode.externalApplication),
            child: Text(
              'Choose a time',
              style: CocolyChatTheme.text(14, weight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
