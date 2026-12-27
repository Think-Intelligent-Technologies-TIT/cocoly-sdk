import 'dart:convert';
import 'dart:typed_data';

import 'package:cocoly_chat/cocoly_chat.dart';

/// Local sample data only. The published package never supplies demo conversations.
class ExampleChatDataSource extends CocolyChatDataSource {
  ExampleChatDataSource({
    bool showBookingPreview = false,
    this.requireIdentity = false,
    this.carryPriorIdentity = true,
    this.showInvitationPreview = false,
    this.showCallingPreview = false,
    this.showFloatingPreview = false,
    this.primaryColor = '#FF5F93',
  }) {
    if (showBookingPreview) {
      _conversations.add(
        CocolyConversation(
          id: 'booking-preview',
          updatedAt: DateTime.now(),
          title: 'Customer support',
          lastMessagePreview: 'Choose a time to meet',
          messages: [
            CocolyMessage(
              id: 'booking-message',
              serverId: 'booking-message',
              text: 'Let’s find a time to talk.',
              direction: CocolyMessageDirection.team,
              createdAt: DateTime.now(),
              bookingCard: const CocolyBookingCard(
                title: 'Product introduction',
                durationMinutes: 30,
                url: 'https://usecocoly.app',
              ),
            ),
            CocolyMessage(
              id: 'attachment-preview',
              serverId: 'attachment-preview',
              text: 'Here is a short guide.',
              direction: CocolyMessageDirection.team,
              createdAt: DateTime.now(),
              attachment: const CocolyChatAttachment(
                name: 'cocoly-guide.txt',
                size: 19,
                kind: CocolyAttachmentKind.file,
              ),
            ),
          ],
        ),
      );
    }
  }

  @override
  Future<Uint8List> downloadAttachment({
    required String installationId,
    required String conversationId,
    required String messageId,
  }) async => Uint8List.fromList(utf8.encode('Cocoly preview guide'));

  @override
  Future<void> updateIdentity({
    required String installationId,
    required String conversationId,
    String? name,
    String? email,
    String? phoneNumber,
  }) async {
    if (email == null || !email.contains('@')) {
      throw const CocolyChatException('Enter a valid email address.');
    }
    final index = _conversations.indexWhere(
      (conversation) => conversation.id == conversationId,
    );
    if (index < 0) {
      throw const CocolyChatException('Conversation was not found.');
    }
    _conversations[index] = _conversations[index].copyWith(
      identityProvided: true,
      visitorName: name?.trim(),
    );
  }

  final _conversations = <CocolyConversation>[];
  final bool requireIdentity;
  final bool carryPriorIdentity;
  final bool showInvitationPreview;
  final bool showCallingPreview;
  final bool showFloatingPreview;
  final String primaryColor;
  int _nextConversation = 1;

  CocolyInstallation get _installation => CocolyInstallation(
    installationId: 'example-installation',
    displayName: 'Customer support',
    organizationName: 'Cocoly',
    privacyNoticeUrl: 'https://usecocoly.app/privacy',
    intro: CocolyIntro(
      greeting: 'Hi there 👋',
      heading: 'How can we help?',
      description:
          'Start a new conversation. We typically respond within a few minutes.',
    ),
    primaryColor: primaryColor,
    logoUrl: null,
    chatLogoUrl: null,
    voiceNotesEnabled: false,
    callingAvailable: showCallingPreview,
    callingEnabled: showCallingPreview,
    teamMembers: [CocolyTeamMember(name: 'Customer support')],
    teamMemberCount: 1,
    suggestedQuestions: ['Can I learn more?'],
    floatingQuestions: showFloatingPreview
        ? const ['Can I learn more?', 'What can Cocoly do?']
        : const [],
    identityFields: requireIdentity ? const ['name', 'email'] : const [],
    aiAgent: showInvitationPreview
        ? const CocolyAgent(name: 'Ava', avatar: 'ai-avatar-03')
        : null,
    invitationCardEnabled: showInvitationPreview,
    pageRules: showInvitationPreview
        ? const [
            CocolyInvitationRule(
              id: 'everywhere',
              match: CocolyInvitationMatch.everywhere,
              path: '/',
              messages: [
                'Tell us about your team. We can help.',
                'Have a question? Ask us here.',
              ],
              rotationSeconds: 10,
              buttons: [
                CocolyInvitationButton(
                  id: 'chat',
                  label: 'Chat with sales now',
                  action: CocolyInvitationAction.chat,
                  style: CocolyInvitationButtonStyle.filled,
                  url: '',
                ),
              ],
            ),
          ]
        : const [],
  );

  @override
  Future<CocolyChatSnapshot> load(String installationId) async =>
      CocolyChatSnapshot(
        installation: _installation,
        conversations: List.of(_conversations),
      );

  @override
  Future<CocolyConversation> createConversation(
    String installationId, {
    String? previousConversationId,
  }) async {
    final previous = carryPriorIdentity && previousConversationId != null
        ? _conversations.where((item) => item.id == previousConversationId)
        : const <CocolyConversation>[];
    final value = CocolyConversation(
      id: 'example-${_nextConversation++}',
      updatedAt: DateTime.now(),
      title: 'Customer support',
      identityProvided: previous.isNotEmpty && previous.first.identityProvided,
      visitorName: previous.isNotEmpty ? previous.first.visitorName : null,
    );
    _conversations.insert(0, value);
    return value;
  }

  @override
  Future<CocolyMessage> sendMessage({
    required String installationId,
    required String conversationId,
    required String clientMessageId,
    required String text,
    CocolyChatAttachment? attachment,
    String? replyToMessageId,
    String? initialGreetingPathname,
  }) async {
    final message = CocolyMessage(
      id: clientMessageId,
      serverId: clientMessageId,
      text: text,
      attachment: attachment,
      replyToMessageId: replyToMessageId,
      direction: CocolyMessageDirection.visitor,
      createdAt: DateTime.now(),
    );
    final index = _conversations.indexWhere(
      (value) => value.id == conversationId,
    );
    if (index < 0) {
      throw const CocolyChatException('Conversation was not found.');
    }
    final current = _conversations[index];
    _conversations[index] = current.copyWith(
      messages: [...current.messages, message],
      lastMessagePreview: text.isNotEmpty ? text : attachment?.previewLabel,
      updatedAt: message.createdAt,
    );
    return message;
  }
}
