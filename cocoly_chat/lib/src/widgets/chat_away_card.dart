import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:timezone/data/latest_10y.dart' as time_zone_data;
import 'package:timezone/timezone.dart' as time_zone;

import '../installation_client.dart';
import '../theme/chat_theme.dart';

bool _zonesReady = false;

String cocolyNextOpeningLabel(
  CocolySupportAvailability availability, {
  DateTime? now,
}) {
  final opening = availability.nextOpenAt;
  if (opening == null) {
    return 'Leave a message and our team will reply when available.';
  }
  if (!_zonesReady) {
    time_zone_data.initializeTimeZones();
    _zonesReady = true;
  }
  time_zone.Location location;
  try {
    location = time_zone.getLocation(availability.timezone);
  } catch (_) {
    location = time_zone.UTC;
  }
  final localOpening = time_zone.TZDateTime.from(opening, location);
  final localNow = time_zone.TZDateTime.from(now ?? DateTime.now(), location);
  final localTomorrow = time_zone.TZDateTime(
    location,
    localNow.year,
    localNow.month,
    localNow.day + 1,
  );
  final calendarDay = DateFormat('yyyy-MM-dd');
  final day = calendarDay.format(localOpening) == calendarDay.format(localNow)
      ? 'today'
      : calendarDay.format(localOpening) == calendarDay.format(localTomorrow)
      ? 'tomorrow'
      : 'on ${DateFormat('EEEE').format(localOpening)}';
  return 'We will be back online $day at ${DateFormat('h:mm a').format(localOpening)}.';
}

class CocolyChatAwayCard extends StatelessWidget {
  const CocolyChatAwayCard({
    super.key,
    required this.availability,
    required this.onNewConversation,
  });

  final CocolySupportAvailability availability;
  final VoidCallback onNewConversation;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: CocolyChatTheme.surface,
      border: Border.all(color: CocolyChatTheme.border),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'We are away at the moment',
          style: CocolyChatTheme.text(15, weight: FontWeight.w500),
        ),
        const SizedBox(height: 4),
        Text(
          cocolyNextOpeningLabel(availability),
          style: CocolyChatTheme.text(13, color: CocolyChatTheme.secondaryText),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: onNewConversation,
          style: OutlinedButton.styleFrom(
            foregroundColor: CocolyChatTheme.foreground,
            textStyle: CocolyChatTheme.text(13, weight: FontWeight.w500),
          ),
          icon: const Icon(PhosphorIconsRegular.plus, size: 15),
          label: const Text('Start Conversation'),
        ),
      ],
    ),
  );
}
