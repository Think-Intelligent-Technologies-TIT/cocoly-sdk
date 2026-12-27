import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../data/chat_data_source.dart';
import '../installation_client.dart';
import '../models/chat_attachment.dart';
import '../models/chat_conversation.dart';
import '../models/chat_message.dart';
import '../models/chat_component.dart';
import '../models/chat_call.dart';
import '../models/chat_invitation.dart';
import '../data/native_voice_note_recorder.dart';

enum CocolyChatLoadState { idle, loading, ready, error }

/// Owns the visitor-facing state independently of the bubble or page layout.
class CocolyChatController extends ChangeNotifier {
  static const _localDraftId = 'local-draft';
  CocolyChatController({
    required this.installationId,
    required this.dataSource,
    bool watchUpdates = true,
  }) : _watchUpdates = watchUpdates;

  final String installationId;
  final CocolyChatDataSource dataSource;
  bool _watchUpdates;
  CocolyChatLoadState loadState = CocolyChatLoadState.idle;
  CocolyInstallation? installation;
  List<CocolyConversation> conversations = const [];
  List<CocolyIncomingCall> incomingCalls = const [];
  final Set<String> _presentedIncomingCallIds = {};
  final Map<String, String> _initialGreetingPaths = {};
  final Map<String, String> _composerTexts = {};
  final Map<String, CocolyChatAttachment> _composerAttachments = {};
  Future<CocolyConversation?>? _creatingDraftSession;
  String? _resolvedDraftConversationId;
  String? _previousDraftConversationId;

  bool claimIncomingCall(String callId) =>
      _presentedIncomingCallIds.add(callId);
  String? selectedConversationId;
  String? error;
  bool startingConversation = false;
  StreamSubscription<CocolyChatSnapshot>? _subscription;
  int _watchGeneration = 0;
  bool _disposed = false;
  final Set<String> _markingRead = {};
  final Map<String, Timer> _typingExpiry = {};
  Timer? _stopTypingTimer;
  Timer? _availabilityRefresh;
  String? _typingConversationId;
  DateTime? _typingSentAt;

  CocolyConversation? get selectedConversation {
    for (final conversation in conversations) {
      if (conversation.id == selectedConversationId) return conversation;
    }
    return null;
  }

  bool get selectedConversationIsDraft =>
      selectedConversationId == _localDraftId;

  String composerText(String conversationId) =>
      _composerTexts[conversationId] ?? '';

  CocolyChatAttachment? composerAttachment(String conversationId) =>
      _composerAttachments[conversationId];

  void attachmentChanged(CocolyChatAttachment? attachment) {
    final id = selectedConversationId;
    if (id == null) return;
    if (attachment == null) {
      _composerAttachments.remove(id);
    } else {
      _composerAttachments[id] = attachment;
    }
  }

  void clearComposerDraft(String conversationId) {
    _composerTexts.remove(conversationId);
    _composerAttachments.remove(conversationId);
  }

  int get unreadCount =>
      conversations.fold(0, (sum, item) => sum + item.unreadCount);

  void clearError() {
    error = null;
    notifyListeners();
  }

  Future<void> load() async {
    if (loadState == CocolyChatLoadState.loading) return;
    loadState = CocolyChatLoadState.loading;
    error = null;
    notifyListeners();
    try {
      final snapshot = await dataSource.load(installationId);
      if (_disposed) return;
      _apply(snapshot);
      loadState = CocolyChatLoadState.ready;
      await _syncWatch();
      notifyListeners();
    } catch (cause) {
      if (_disposed) return;
      loadState = CocolyChatLoadState.error;
      error = _message(cause, 'Chat is unavailable. Please try again.');
      notifyListeners();
    }
  }

  Future<void> _syncWatch() async {
    final generation = ++_watchGeneration;
    final previous = _subscription;
    _subscription = null;
    await previous?.cancel();
    if (generation != _watchGeneration) return;
    if (_disposed || !_watchUpdates || loadState != CocolyChatLoadState.ready) {
      return;
    }
    _subscription = dataSource
        .watch(installationId)
        .listen(
          _apply,
          onError: (Object _) {
            if (_disposed) return;
            error = 'Live updates are unavailable. Pull to retry.';
            notifyListeners();
          },
        );
  }

  Future<void> setWatchUpdates(bool enabled) async {
    if (_watchUpdates == enabled || _disposed) return;
    _watchUpdates = enabled;
    if (!enabled) incomingCalls = const [];
    _scheduleAvailabilityRefresh();
    await _syncWatch();
    if (enabled) await refresh();
  }

  /// Refreshes the launcher without changing the visible loading state.
  Future<void> refresh() async {
    if (_disposed || loadState != CocolyChatLoadState.ready) return;
    try {
      final snapshot = await dataSource.refresh(installationId);
      if (!_disposed) _apply(snapshot);
    } catch (_) {
      // Keep the last known unread count until the next foreground refresh.
    }
  }

  Future<bool> startConversation({String? initialGreetingPathname}) async {
    if (loadState != CocolyChatLoadState.ready ||
        startingConversation ||
        _creatingDraftSession != null) {
      return false;
    }
    final existing = conversations.where((item) => item.id == _localDraftId);
    if (existing.isNotEmpty) {
      selectConversation(_localDraftId);
      return true;
    }
    startingConversation = true;
    _resolvedDraftConversationId = null;
    CocolyConversation? previous = selectedConversationIsDraft
        ? null
        : selectedConversation;
    if (previous == null) {
      for (final conversation in conversations) {
        if (conversation.id != _localDraftId) {
          previous = conversation;
          break;
        }
      }
    }
    _previousDraftConversationId = previous?.id;
    error = null;
    notifyListeners();
    try {
      final conversation = CocolyConversation(
        id: _localDraftId,
        updatedAt: DateTime.now(),
        identityProvided: previous?.identityProvided == true,
        visitorName: previous?.visitorName,
      );
      if (_disposed) return false;
      var visibleConversation = conversation;
      final agent = installation?.aiAgent;
      final rule = initialGreetingPathname == null || installation == null
          ? null
          : matchCocolyInvitationRule(
              installation!.pageRules,
              initialGreetingPathname,
            );
      if (agent != null && rule != null && rule.messages.isNotEmpty) {
        _initialGreetingPaths[conversation.id] = initialGreetingPathname!;
        visibleConversation = conversation.copyWith(
          messages: [
            CocolyMessage(
              id: 'initial-greeting',
              serverId: 'initial-greeting',
              text: rule.messages.first,
              direction: CocolyMessageDirection.team,
              createdAt: DateTime.now(),
              senderName: agent.name,
            ),
            ...conversation.messages,
          ],
        );
      }
      conversations = [
        visibleConversation,
        ...conversations.where((item) => item.id != conversation.id),
      ];
      selectedConversationId = conversation.id;
      notifyListeners();
      return true;
    } catch (cause) {
      if (_disposed) return false;
      error = _message(cause, 'Could not start a conversation.');
      notifyListeners();
      return false;
    } finally {
      startingConversation = false;
      if (!_disposed) notifyListeners();
    }
  }

  /// Creates a server session only when a draft needs to send or start a call.
  Future<CocolyConversation?> ensureSelectedConversation() async {
    final id = selectedConversationId;
    if (id == null) return null;
    try {
      return await _ensureRemoteConversation(id);
    } catch (cause) {
      if (_disposed) return null;
      error = _message(cause, 'Could not start a conversation.');
      notifyListeners();
      return null;
    }
  }

  Future<CocolyConversation?> _ensureRemoteConversation(String id) async {
    if (id != _localDraftId) {
      for (final conversation in conversations) {
        if (conversation.id == id) return conversation;
      }
      return null;
    }
    final resolvedId = _resolvedDraftConversationId;
    if (resolvedId != null) {
      return _ensureRemoteConversation(resolvedId);
    }
    final active = _creatingDraftSession;
    if (active != null) return active;
    final creation = _createRemoteConversation();
    _creatingDraftSession = creation;
    try {
      return await creation;
    } finally {
      if (identical(_creatingDraftSession, creation)) {
        _creatingDraftSession = null;
      }
    }
  }

  Future<CocolyConversation?> _createRemoteConversation() async {
    final created = await dataSource.createConversation(
      installationId,
      previousConversationId: _previousDraftConversationId,
    );
    if (_disposed) return null;
    _resolvedDraftConversationId = created.id;
    final local = conversations.where((item) => item.id == _localDraftId);
    final draft = local.isEmpty ? null : local.first;
    final visible = draft == null
        ? created
        : created.copyWith(
            messages: [...draft.messages, ...created.messages],
            lastMessagePreview: draft.lastMessagePreview,
            updatedAt: draft.updatedAt,
          );
    final greetingPath = _initialGreetingPaths.remove(_localDraftId);
    if (greetingPath != null) _initialGreetingPaths[created.id] = greetingPath;
    if (_composerTexts.remove(_localDraftId) case final text?) {
      _composerTexts[created.id] = text;
    }
    if (_composerAttachments.remove(_localDraftId) case final attachment?) {
      _composerAttachments[created.id] = attachment;
    }
    conversations = [
      visible,
      ...conversations.where((item) => item.id != _localDraftId),
    ];
    if (selectedConversationId == _localDraftId) {
      selectedConversationId = created.id;
    }
    notifyListeners();
    if (_watchUpdates) unawaited(_syncWatch());
    return visible;
  }

  String? _conversationIdForPending(String messageId) {
    for (final conversation in conversations) {
      if (conversation.messages.any((message) => message.id == messageId)) {
        return conversation.id;
      }
    }
    return null;
  }

  void selectConversation(String id) {
    if (!conversations.any((item) => item.id == id)) return;
    if (selectedConversationId != id) _stopTyping();
    selectedConversationId = id;
    notifyListeners();
  }

  void draftChanged(String text) {
    final id = selectedConversationId;
    if (id != null) _composerTexts[id] = text;
    final conversation = selectedConversation;
    if (conversation == null ||
        conversation.id == _localDraftId ||
        conversation.chatStatus == CocolyChatStatus.closed ||
        text.trim().isEmpty) {
      _stopTyping();
      return;
    }
    final now = DateTime.now();
    if (_typingConversationId != conversation.id ||
        _typingSentAt == null ||
        now.difference(_typingSentAt!) >= const Duration(seconds: 3)) {
      _typingConversationId = conversation.id;
      _typingSentAt = now;
      unawaited(
        dataSource
            .setTyping(
              installationId: installationId,
              conversationId: conversation.id,
              typing: true,
            )
            .catchError((Object _) {}),
      );
    }
    _stopTypingTimer?.cancel();
    _stopTypingTimer = Timer(const Duration(seconds: 3), _stopTyping);
  }

  void _stopTyping() {
    _stopTypingTimer?.cancel();
    _stopTypingTimer = null;
    final id = _typingConversationId;
    _typingConversationId = null;
    _typingSentAt = null;
    if (id != null) {
      unawaited(
        dataSource
            .setTyping(
              installationId: installationId,
              conversationId: id,
              typing: false,
            )
            .catchError((Object _) {}),
      );
    }
  }

  Future<void> markSelectedRead() async {
    final conversation = selectedConversation;
    if (conversation == null ||
        conversation.unreadCount == 0 ||
        !_markingRead.add(conversation.id)) {
      return;
    }
    try {
      await dataSource.markRead(installationId, conversation);
      if (_disposed) return;
      final current = selectedConversation;
      if (current == null || current.id != conversation.id) return;
      final acknowledgedIds = conversation.messages
          .where((message) => !message.fromVisitor)
          .map((message) => message.id)
          .toSet();
      final updatedMessages = [
        for (final message in current.messages)
          acknowledgedIds.contains(message.id)
              ? message.copyWith(status: CocolyMessageStatus.read)
              : message,
      ];
      _replace(
        current.copyWith(
          unreadCount: updatedMessages
              .where(
                (message) =>
                    !message.fromVisitor &&
                    message.status != CocolyMessageStatus.read,
              )
              .length,
          messages: updatedMessages,
        ),
      );
    } catch (_) {
      // The next refresh will retry while the conversation remains visible.
    } finally {
      _markingRead.remove(conversation.id);
    }
  }

  Future<Uint8List> downloadAttachment(CocolyMessage message) async {
    final conversation = selectedConversation;
    final serverId = message.serverId;
    if (conversation == null ||
        serverId == null ||
        message.attachment == null) {
      throw const CocolyChatException('Attachment is unavailable.');
    }
    return dataSource.downloadAttachment(
      installationId: installationId,
      conversationId: conversation.id,
      messageId: serverId,
    );
  }

  Future<bool> shareIdentity({
    String? name,
    String? email,
    String? phoneNumber,
  }) async {
    final conversation = selectedConversation;
    if (conversation == null) return false;
    try {
      final remote = await _ensureRemoteConversation(conversation.id);
      if (remote == null) return false;
      await dataSource.updateIdentity(
        installationId: installationId,
        conversationId: remote.id,
        name: name,
        email: email,
        phoneNumber: phoneNumber,
      );
      if (_disposed) return false;
      final current = selectedConversation;
      if (current != null && current.id == remote.id) {
        _replace(
          current.copyWith(identityProvided: true, visitorName: name?.trim()),
        );
      }
      return true;
    } catch (cause) {
      if (_disposed) return false;
      error = _message(cause, 'Your details could not be saved.');
      notifyListeners();
      return false;
    }
  }

  Future<bool> respondToComponent(
    CocolyMessage message,
    CocolyComponentResponse response, {
    CocolyChatAttachment? attachment,
  }) async {
    final conversation = selectedConversation;
    final serverId = message.serverId;
    if (conversation == null || serverId == null || message.component == null) {
      return false;
    }
    try {
      final updated = await dataSource.respondToComponent(
        installationId: installationId,
        conversationId: conversation.id,
        messageId: serverId,
        response: response,
        attachment: attachment,
      );
      if (_disposed) return false;
      _updateMessage(conversation.id, message.copyWith(component: updated));
      return true;
    } catch (cause) {
      if (_disposed) return false;
      error = _message(cause, 'Could not submit your response. Try again.');
      notifyListeners();
      return false;
    }
  }

  Future<void> send(
    String text, {
    CocolyChatAttachment? attachment,
    String? replyToMessageId,
  }) async {
    _stopTyping();
    final conversation = selectedConversation;
    final value = text.trim();
    if (conversation == null ||
        conversation.chatStatus == CocolyChatStatus.closed ||
        (value.isEmpty && attachment == null)) {
      return;
    }
    final clientMessageId = _newId();
    final pending = CocolyMessage(
      id: clientMessageId,
      text: value,
      attachment: attachment,
      replyToMessageId: replyToMessageId,
      direction: CocolyMessageDirection.visitor,
      createdAt: DateTime.now(),
      status: CocolyMessageStatus.sending,
    );
    _replace(
      conversation.copyWith(
        messages: [...conversation.messages, pending],
        lastMessagePreview: value.isNotEmpty ? value : attachment?.previewLabel,
        updatedAt: pending.createdAt,
      ),
    );
    await _deliver(conversation.id, pending);
  }

  Future<void> retry(String messageId) async {
    final conversation = selectedConversation;
    if (conversation == null ||
        conversation.chatStatus == CocolyChatStatus.closed) {
      return;
    }
    for (final message in conversation.messages) {
      if (message.id != messageId ||
          message.status != CocolyMessageStatus.failed) {
        continue;
      }
      error = null;
      _updateMessage(
        conversation.id,
        message.copyWith(status: CocolyMessageStatus.sending),
      );
      await _deliver(conversation.id, message);
      return;
    }
  }

  Future<void> _deliver(String conversationId, CocolyMessage pending) async {
    try {
      final remote = await _ensureRemoteConversation(conversationId);
      if (remote == null) {
        throw const CocolyChatException(
          'Conversation is unavailable. Reopen chat.',
        );
      }
      final sent = await dataSource.sendMessage(
        installationId: installationId,
        conversationId: remote.id,
        clientMessageId: pending.id,
        text: pending.text,
        attachment: pending.attachment,
        replyToMessageId: pending.replyToMessageId,
        initialGreetingPathname: _initialGreetingPaths[remote.id],
      );
      await discardCocolyRecordedVoice(pending.attachment);
      if (!_disposed) _updateMessage(remote.id, sent);
    } catch (cause) {
      if (_disposed) {
        await discardCocolyRecordedVoice(pending.attachment);
        return;
      }
      final currentId = _conversationIdForPending(pending.id) ?? conversationId;
      _updateMessage(
        currentId,
        pending.copyWith(status: CocolyMessageStatus.failed),
      );
      error = _message(cause, 'Message could not be sent. Tap to retry.');
      notifyListeners();
    }
  }

  void _apply(CocolyChatSnapshot snapshot) {
    if (_disposed) return;
    installation = snapshot.installation;
    if (snapshot.incomingCalls case final calls?) {
      incomingCalls = List.unmodifiable(calls);
      final activeIds = calls.map((call) => call.callId).toSet();
      _presentedIncomingCallIds.removeWhere((id) => !activeIds.contains(id));
    }
    _scheduleAvailabilityRefresh();
    final localDraft = conversations.where((item) => item.id == _localDraftId);
    conversations = List.unmodifiable([
      ...localDraft,
      ...snapshot.conversations.map((incoming) {
        CocolyConversation? current;
        for (final item in conversations) {
          if (item.id == incoming.id) current = item;
        }
        if (current == null) return incoming;
        final ids = incoming.messages.map((message) => message.id).toSet();
        final greeting = current.messages.where(
          (message) =>
              message.id == 'initial-greeting' &&
              _initialGreetingPaths[incoming.id] != null &&
              !ids.contains(message.id),
        );
        final pending = current.messages.where(
          (message) =>
              (message.status == CocolyMessageStatus.sending ||
                  message.status == CocolyMessageStatus.failed) &&
              !ids.contains(message.id),
        );
        return incoming.copyWith(
          messages: [...greeting, ...incoming.messages, ...pending],
        );
      }),
    ]);
    for (final timer in _typingExpiry.values) {
      timer.cancel();
    }
    _typingExpiry.clear();
    for (final conversation in conversations) {
      if (conversation.typingNames.isEmpty) continue;
      _typingExpiry[conversation.id] = Timer(const Duration(seconds: 6), () {
        if (_disposed) return;
        for (final current in conversations) {
          if (current.id == conversation.id && current.typingNames.isNotEmpty) {
            _replace(current.copyWith(typingNames: const []));
            break;
          }
        }
      });
    }
    if (selectedConversationId != null && selectedConversation == null) {
      selectedConversationId = null;
    }
    notifyListeners();
  }

  void _scheduleAvailabilityRefresh() {
    _availabilityRefresh?.cancel();
    if (!_watchUpdates || _disposed) return;
    final nextChange = installation?.supportAvailability?.nextChangeAt;
    if (nextChange == null) return;
    final until =
        nextChange.difference(DateTime.now()) + const Duration(seconds: 1);
    final delay = until.isNegative ? const Duration(seconds: 30) : until;
    _availabilityRefresh = Timer(delay, () => unawaited(refresh()));
  }

  void _replace(CocolyConversation value) {
    conversations = [
      for (final item in conversations) item.id == value.id ? value : item,
    ];
    notifyListeners();
  }

  void _updateMessage(String conversationId, CocolyMessage value) {
    for (final conversation in conversations) {
      if (conversation.id != conversationId) continue;
      _replace(
        conversation.copyWith(
          messages: [
            for (final message in conversation.messages)
              message.id == value.id ? value : message,
          ],
        ),
      );
      return;
    }
  }

  String _newId() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    return base64Url.encode(bytes).replaceAll('=', '');
  }

  String _message(Object cause, String fallback) =>
      cause is CocolyChatException ? cause.message : fallback;

  @override
  void dispose() {
    _disposed = true;
    for (final attachment in _composerAttachments.values) {
      unawaited(discardCocolyRecordedVoice(attachment));
    }
    for (final conversation in conversations) {
      for (final message in conversation.messages) {
        if (message.status == CocolyMessageStatus.failed) {
          unawaited(discardCocolyRecordedVoice(message.attachment));
        }
      }
    }
    _composerAttachments.clear();
    _composerTexts.clear();
    _stopTyping();
    _availabilityRefresh?.cancel();
    for (final timer in _typingExpiry.values) {
      timer.cancel();
    }
    _watchGeneration++;
    unawaited(_subscription?.cancel());
    super.dispose();
  }
}
