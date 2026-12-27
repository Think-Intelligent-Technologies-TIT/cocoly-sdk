import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../cocoly_chat.dart';
import '../data/native_attachment_picker.dart';
import 'chat_component_form.dart';

typedef CocolyRespondToComponent =
    Future<bool> Function(
      CocolyComponentResponse response,
      CocolyChatAttachment? attachment,
    );

class CocolyChatComponentCard extends StatefulWidget {
  const CocolyChatComponentCard({
    super.key,
    required this.component,
    this.onRespond,
  });

  final CocolyChatComponent component;
  final CocolyRespondToComponent? onRespond;

  @override
  State<CocolyChatComponentCard> createState() =>
      _CocolyChatComponentCardState();
}

class _CocolyChatComponentCardState extends State<CocolyChatComponentCard> {
  bool _busy = false;
  bool _ticketExpanded = false;
  CocolyChatAttachment? _file;

  Future<bool> _submit(
    CocolyComponentResponse response, [
    CocolyChatAttachment? file,
  ]) async {
    if (_busy || !widget.component.active || widget.onRespond == null) {
      return false;
    }
    setState(() => _busy = true);
    try {
      return await widget.onRespond!(response, file);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickFile() async {
    try {
      final picked = await const CocolyNativeAttachmentPicker().pick(
        CocolyAttachmentKind.file,
      );
      if (mounted) setState(() => _file = picked);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not choose this file.')),
        );
      }
    }
  }

  Future<void> _openUrl(String? value) async {
    final url = value == null ? null : Uri.tryParse(value);
    if (url == null ||
        url.scheme != 'https' ||
        !await launchUrl(url, mode: LaunchMode.externalApplication)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open this link.')),
        );
      }
    }
  }

  Widget _button(
    String label,
    VoidCallback? onPressed, {
    bool filled = false,
  }) => filled
      ? FilledButton(
          onPressed: onPressed,
          style: FilledButton.styleFrom(
            backgroundColor: CocolyChatTheme.primaryText(context),
            foregroundColor: Colors.white,
          ),
          child: Text(
            label,
            style: CocolyChatTheme.text(
              13,
              weight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
        )
      : OutlinedButton(
          onPressed: onPressed,
          child: Text(
            label,
            style: CocolyChatTheme.text(13, weight: FontWeight.w600),
          ),
        );

  @override
  Widget build(BuildContext context) {
    final component = widget.component;
    final response = component.response;
    if (component.state == 'dismissed' || response?.action == 'dismiss') {
      return const SizedBox.shrink();
    }
    return Container(
      constraints: const BoxConstraints(maxWidth: 360),
      margin: const EdgeInsets.symmetric(vertical: 12),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            component.title,
            textAlign: TextAlign.center,
            style: CocolyChatTheme.text(14, weight: FontWeight.w600),
          ),
          if (component.description?.isNotEmpty == true) ...[
            const SizedBox(height: 4),
            Text(
              component.description!,
              textAlign: TextAlign.center,
              style: CocolyChatTheme.text(
                13,
                color: CocolyChatTheme.secondaryText,
              ),
            ),
          ],
          const SizedBox(height: 10),
          if (response != null)
            _response(response)
          else if (!component.active)
            Text(
              'This request is no longer active.',
              style: CocolyChatTheme.text(
                13,
                color: CocolyChatTheme.secondaryText,
              ),
            )
          else
            _active(component),
        ],
      ),
    );
  }

  Widget _response(CocolyComponentResponse response) => Column(
    children: [
      const Icon(
        PhosphorIconsRegular.checkCircle,
        color: Color(0xFF27845B),
        size: 24,
      ),
      const SizedBox(height: 5),
      Text(switch (widget.component.type) {
        'feedback' => 'Thanks for your feedback.',
        'resolution' =>
          response.action == 'resolve'
              ? 'Marked as resolved'
              : 'The team will keep helping.',
        'form' => 'Details submitted',
        _ => 'Response submitted',
      }, style: CocolyChatTheme.text(13, color: CocolyChatTheme.secondaryText)),
      if (response.rating != null)
        Text('${response.rating}/5', style: CocolyChatTheme.text(13)),
      if (response.optionId != null)
        Text(
          widget.component.options
                  .where((item) => item.id == response.optionId)
                  .firstOrNull
                  ?.label ??
              '',
          style: CocolyChatTheme.text(13, weight: FontWeight.w500),
        ),
    ],
  );

  Widget _active(CocolyChatComponent component) => switch (component.type) {
    'quick_replies' => Wrap(
      alignment: WrapAlignment.center,
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final option in component.options)
          _button(
            option.label,
            _busy
                ? null
                : () => _submit(
                    CocolyComponentResponse(
                      action: 'submit',
                      optionId: option.id,
                    ),
                  ),
          ),
      ],
    ),
    'confirmation' || 'resolution' => Wrap(
      alignment: WrapAlignment.center,
      spacing: 8,
      children: [
        _button(
          component.type == 'resolution'
              ? 'Mark as resolved'
              : component.confirmLabel ?? 'Confirm',
          _busy
              ? null
              : () => _submit(
                  CocolyComponentResponse(
                    action: component.type == 'resolution'
                        ? 'resolve'
                        : 'confirm',
                  ),
                ),
        ),
        _button(
          component.type == 'resolution'
              ? 'I still need help'
              : component.declineLabel ?? 'Decline',
          _busy
              ? null
              : () => _submit(
                  CocolyComponentResponse(
                    action: component.type == 'resolution' ? 'help' : 'decline',
                  ),
                ),
        ),
      ],
    ),
    'feedback' => Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var rating = 1; rating <= 5; rating++)
              IconButton(
                tooltip: '$rating ${rating == 1 ? 'star' : 'stars'}',
                onPressed: _busy
                    ? null
                    : () => _submit(
                        CocolyComponentResponse(
                          action: 'submit',
                          rating: rating,
                        ),
                      ),
                icon: const Icon(
                  PhosphorIconsRegular.star,
                  color: Color(0xFFB56B00),
                ),
              ),
          ],
        ),
        Text(
          'Select a rating',
          style: CocolyChatTheme.text(12, color: CocolyChatTheme.secondaryText),
        ),
      ],
    ),
    'form' => CocolyChatComponentForm(
      fields: component.fields,
      submitLabel: component.submitLabel ?? 'Submit',
      busy: _busy,
      onSubmit: (values) =>
          _submit(CocolyComponentResponse(action: 'submit', values: values)),
    ),
    'file_request' => Column(
      children: [
        const Icon(PhosphorIconsRegular.uploadSimple, size: 22),
        const SizedBox(height: 6),
        Text(_file?.name ?? 'Choose a file', style: CocolyChatTheme.text(13)),
        const SizedBox(height: 8),
        _button(
          _file == null ? 'Browse files' : 'Change file',
          _busy ? null : _pickFile,
        ),
        if (_file != null)
          _button(
            'Upload',
            _busy
                ? null
                : () => _submit(
                    const CocolyComponentResponse(action: 'submit'),
                    _file,
                  ),
            filled: true,
          ),
      ],
    ),
    'resource' || 'booking' => Column(
      children: [
        Icon(
          component.type == 'booking'
              ? PhosphorIconsRegular.calendarBlank
              : PhosphorIconsRegular.link,
          size: 22,
        ),
        const SizedBox(height: 8),
        if (component.bookingName != null)
          Text(component.bookingName!, style: CocolyChatTheme.text(13)),
        if (component.bookingDurationMinutes != null)
          Text(
            '${component.bookingDurationMinutes} minutes',
            style: CocolyChatTheme.text(
              12,
              color: CocolyChatTheme.secondaryText,
            ),
          ),
        const SizedBox(height: 8),
        _button(
          component.type == 'resource'
              ? component.resourceLabel ?? 'Open link'
              : 'Choose a time',
          (component.resolvedUrl ?? component.resourceUrl) == null
              ? null
              : () => _openUrl(component.resolvedUrl ?? component.resourceUrl),
        ),
      ],
    ),
    'ticket' => Column(
      children: [
        Text(
          component.ticketNumber == null
              ? 'Ticket'
              : '#${component.ticketNumber}',
          style: CocolyChatTheme.text(13, weight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        _button(
          _ticketExpanded ? 'Hide ticket' : 'View ticket',
          () => setState(() => _ticketExpanded = !_ticketExpanded),
        ),
        if (_ticketExpanded)
          Text(
            component.ticketTitle ?? component.title,
            style: CocolyChatTheme.text(13),
          ),
      ],
    ),
    _ => const SizedBox.shrink(),
  };
}
