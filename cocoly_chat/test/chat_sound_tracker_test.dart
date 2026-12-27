import 'package:cocoly_chat/cocoly_chat.dart';
import 'package:cocoly_chat/src/state/chat_sound_tracker.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime.utc(2026, 12, 27, 12);
  CocolyMessage message(
    String id,
    CocolyMessageDirection direction, {
    CocolyMessageStatus status = CocolyMessageStatus.sent,
  }) => CocolyMessage(
    id: id,
    text: id,
    direction: direction,
    createdAt: now,
    status: status,
  );
  CocolyConversation chat(String id, List<CocolyMessage> messages) =>
      CocolyConversation(id: id, updatedAt: now, messages: messages);

  test(
    'plays only newly received team messages and limits incoming bursts',
    () {
      final tracker = CocolyChatSoundTracker();
      final historical = message('old', CocolyMessageDirection.team);
      tracker.seed(chat('first', [historical]));
      expect(
        tracker.observe(chat('first', [historical]), audible: true),
        isEmpty,
      );
      final first = message('new-1', CocolyMessageDirection.team);
      final second = message('new-2', CocolyMessageDirection.team);
      final third = message('new-3', CocolyMessageDirection.team);
      expect(
        tracker.observe(
          chat('first', [historical, first]),
          audible: true,
          now: now,
        ),
        {CocolyChatSound.incomingMessage},
      );
      expect(
        tracker.observe(
          chat('first', [historical, first, second]),
          audible: true,
          now: now.add(const Duration(seconds: 1)),
        ),
        isEmpty,
      );
      expect(
        tracker.observe(
          chat('first', [historical, first, second, third]),
          audible: true,
          now: now.add(const Duration(seconds: 2)),
        ),
        {CocolyChatSound.incomingMessage},
      );
    },
  );

  test('plays one send cue after a successful send or retry', () {
    final tracker = CocolyChatSoundTracker();
    final pending = message(
      'visitor-1',
      CocolyMessageDirection.visitor,
      status: CocolyMessageStatus.sending,
    );
    tracker.seed(chat('first', [pending]));
    expect(
      tracker.observe(
        chat('first', [pending.copyWith(status: CocolyMessageStatus.sent)]),
        audible: true,
      ),
      {CocolyChatSound.outgoingMessage},
    );
    expect(
      tracker.observe(
        chat('first', [
          pending.copyWith(status: CocolyMessageStatus.delivered),
        ]),
        audible: true,
      ),
      isEmpty,
    );
    final failed = message(
      'visitor-2',
      CocolyMessageDirection.visitor,
      status: CocolyMessageStatus.failed,
    );
    tracker.observe(chat('first', [pending, failed]), audible: true);
    expect(
      tracker.observe(
        chat('first', [
          pending,
          failed.copyWith(status: CocolyMessageStatus.sent),
        ]),
        audible: true,
      ),
      {CocolyChatSound.outgoingMessage},
    );
  });

  test('opening, switching and resuming do not play old messages', () {
    final tracker = CocolyChatSoundTracker();
    final first = message('first-team', CocolyMessageDirection.team);
    final second = message('second-team', CocolyMessageDirection.team);
    expect(tracker.observe(chat('first', [first]), audible: true), isEmpty);
    expect(tracker.observe(chat('second', [second]), audible: true), isEmpty);
    final later = message('while-hidden', CocolyMessageDirection.team);
    expect(
      tracker.observe(chat('second', [second, later]), audible: false),
      isEmpty,
    );
    expect(
      tracker.observe(chat('second', [second, later]), audible: true),
      isEmpty,
    );
  });
}
