import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../installation_client.dart';
import '../theme/chat_theme.dart';
import 'name_avatar.dart';

/// The support team introduction at the top of a conversation timeline.
class CocolyChatConversationIntro extends StatelessWidget {
  const CocolyChatConversationIntro({
    super.key,
    required this.teamMembers,
    this.aiAgent,
    this.onCall,
  });

  final List<CocolyTeamMember> teamMembers;
  final CocolyAgent? aiAgent;
  final VoidCallback? onCall;

  @override
  Widget build(BuildContext context) {
    final members = teamMembers.take(3).toList();
    final people = <({String name, String? avatarUrl})>[
      if (aiAgent case final agent?)
        (name: agent.name, avatarUrl: cocolyAgentAvatarUrl(agent.avatar)),
      for (final member in members)
        (name: member.name, avatarUrl: member.avatarUrl),
    ];
    return Semantics(
      label: 'Conversation introduction',
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Semantics(
              label: people.isEmpty
                  ? 'Support team: Customer support'
                  : 'Support team: ${people.map((person) => person.name).join(', ')}',
              child: ExcludeSemantics(
                child: people.isEmpty
                    ? const SizedBox(
                        width: 48,
                        height: 48,
                        child: Center(
                          child: Icon(
                            PhosphorIconsRegular.usersThree,
                            size: 24,
                          ),
                        ),
                      )
                    : SizedBox(
                        width: 48.0 + (people.length - 1) * 32,
                        height: 48,
                        child: Stack(
                          children: [
                            for (var index = 0; index < people.length; index++)
                              Positioned(
                                left: index * 32.0,
                                child: Container(
                                  width: 48,
                                  height: 48,
                                  padding: const EdgeInsets.all(2),
                                  decoration: const BoxDecoration(
                                    color: CocolyChatTheme.surface,
                                    shape: BoxShape.circle,
                                  ),
                                  child: CocolyNameAvatar(
                                    name: people[index].name,
                                    avatarUrl: people[index].avatarUrl,
                                    size: 44,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
              ),
            ),
            if (onCall != null) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: onCall,
                icon: const Icon(PhosphorIconsRegular.phone, size: 15),
                label: Text('Audio call', style: CocolyChatTheme.text(13)),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 32),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  side: const BorderSide(color: CocolyChatTheme.border),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
