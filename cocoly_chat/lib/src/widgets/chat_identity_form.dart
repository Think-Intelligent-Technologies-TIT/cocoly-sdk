import 'package:country_code_picker/country_code_picker.dart';
import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:phone_numbers_parser/phone_numbers_parser.dart';

import '../../cocoly_chat.dart';

typedef CocolySubmitIdentity =
    Future<bool> Function({String? name, String? email, String? phoneNumber});

class CocolyChatIdentityForm extends StatefulWidget {
  const CocolyChatIdentityForm({
    super.key,
    required this.organizationName,
    required this.fields,
    required this.onSubmit,
    required this.onCancel,
    this.forCall = false,
  });

  final String organizationName;
  final List<String> fields;
  final CocolySubmitIdentity onSubmit;
  final VoidCallback onCancel;
  final bool forCall;

  @override
  State<CocolyChatIdentityForm> createState() => _CocolyChatIdentityFormState();
}

class _CocolyChatIdentityFormState extends State<CocolyChatIdentityForm> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  bool _busy = false;
  String? _countryCode;

  @override
  void initState() {
    super.initState();
    _name.addListener(_refresh);
    _email.addListener(_refresh);
    _phone.addListener(_refresh);
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _countryCode ??= Localizations.localeOf(context).countryCode?.toUpperCase();
    if (!codes.any((country) => country['code'] == _countryCode)) {
      _countryCode = 'US';
    }
  }

  PhoneNumber? get _parsedPhone {
    final value = _phone.text.trim();
    if (value.isEmpty) return null;
    try {
      final country = IsoCode.values.firstWhere(
        (iso) => iso.name == _countryCode,
        orElse: () => IsoCode.US,
      );
      final parsed = PhoneNumber.parse(value, callerCountry: country);
      return parsed.isValid() ? parsed : null;
    } catch (_) {
      return null;
    }
  }

  bool get _canSubmit {
    final email = _email.text.trim();
    if (widget.fields.contains('email') &&
        !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      return false;
    }
    return _name.text.trim().isNotEmpty ||
        email.isNotEmpty ||
        _phone.text.trim().isNotEmpty;
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() => _busy = true);
    final saved = await widget.onSubmit(
      name: _name.text.trim().isEmpty ? null : _name.text.trim(),
      email: _email.text.trim().isEmpty ? null : _email.text.trim(),
      phoneNumber: _parsedPhone?.international,
    );
    if (mounted && !saved) setState(() => _busy = false);
  }

  InputDecoration _decoration(String hint, IconData icon) => InputDecoration(
    hintText: hint,
    hintStyle: CocolyChatTheme.text(14, color: CocolyChatTheme.secondaryText),
    errorStyle: CocolyChatTheme.text(12, color: CocolyChatTheme.error),
    counterText: '',
    isDense: true,
    filled: true,
    fillColor: CocolyChatTheme.surface,
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    prefixIcon: Icon(icon, size: 18, color: CocolyChatTheme.secondaryText),
    prefixIconConstraints: const BoxConstraints(minWidth: 40, minHeight: 40),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: const BorderSide(color: CocolyChatTheme.border),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: const BorderSide(color: CocolyChatTheme.border),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: BorderSide(
        color: CocolyChatTheme.primaryText(context),
        width: 2,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
    child: Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.forCall ? 'Start audio call' : 'Send your message',
            style: CocolyChatTheme.text(17, weight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          Text(
            widget.forCall
                ? 'Share your details so ${widget.organizationName} can connect your call.'
                : 'Share your details so ${widget.organizationName} can follow up.',
            style: CocolyChatTheme.text(
              13,
              color: CocolyChatTheme.secondaryText,
            ),
          ),
          const SizedBox(height: 16),
          if (widget.fields.contains('name')) ...[
            Text(
              'Name',
              style: CocolyChatTheme.text(13, weight: FontWeight.w500),
            ),
            const SizedBox(height: 6),
            TextFormField(
              controller: _name,
              style: CocolyChatTheme.text(14),
              textCapitalization: TextCapitalization.words,
              autofillHints: const [AutofillHints.name],
              maxLength: 200,
              decoration: _decoration('Your name', PhosphorIconsRegular.user),
            ),
            const SizedBox(height: 8),
          ],
          if (widget.fields.contains('email')) ...[
            Text(
              'Email',
              style: CocolyChatTheme.text(13, weight: FontWeight.w500),
            ),
            const SizedBox(height: 6),
            TextFormField(
              controller: _email,
              style: CocolyChatTheme.text(14),
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              maxLength: 254,
              decoration: _decoration(
                'you@example.com',
                PhosphorIconsRegular.envelope,
              ),
              validator: (value) =>
                  value != null &&
                      RegExp(
                        r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                      ).hasMatch(value.trim())
                  ? null
                  : 'Enter a valid email address.',
            ),
            const SizedBox(height: 8),
          ],
          if (widget.fields.contains('phone')) ...[
            Text(
              'Phone',
              style: CocolyChatTheme.text(13, weight: FontWeight.w500),
            ),
            const SizedBox(height: 6),
            TextFormField(
              controller: _phone,
              style: CocolyChatTheme.text(14),
              keyboardType: TextInputType.phone,
              autofillHints: const [AutofillHints.telephoneNumberNational],
              maxLength: 32,
              decoration:
                  _decoration(
                    'Your phone number',
                    PhosphorIconsRegular.phone,
                  ).copyWith(
                    prefixIcon: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Theme(
                          data: Theme.of(context).copyWith(
                            textSelectionTheme: TextSelectionThemeData(
                              cursorColor: CocolyChatTheme.primaryText(context),
                              selectionColor: CocolyChatTheme.primaryText(
                                context,
                              ).withValues(alpha: 0.2),
                            ),
                          ),
                          child: CountryCodePicker(
                            initialSelection: _countryCode,
                            pickerStyle: PickerStyle.bottomSheet,
                            onChanged: (country) => setState(
                              () => _countryCode = country.code ?? 'US',
                            ),
                            builder: (country) => Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (country?.flagUri case final flag?)
                                  Image.asset(
                                    flag,
                                    package: 'country_code_picker',
                                    width: 20,
                                    height: 14,
                                    fit: BoxFit.cover,
                                  ),
                                const SizedBox(width: 4),
                                Text(
                                  country?.dialCode ?? '+1',
                                  style: CocolyChatTheme.text(13),
                                ),
                                const Icon(Icons.arrow_drop_down, size: 17),
                              ],
                            ),
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            dialogTextStyle: CocolyChatTheme.text(14),
                            searchDecoration: InputDecoration(
                              focusedBorder: UnderlineInputBorder(
                                borderSide: BorderSide(
                                  color: CocolyChatTheme.primaryText(context),
                                  width: 2,
                                ),
                              ),
                            ),
                          ),
                        ),
                        Container(
                          height: 22,
                          width: 1,
                          color: CocolyChatTheme.border,
                        ),
                        const SizedBox(width: 8),
                      ],
                    ),
                    prefixIconConstraints: const BoxConstraints(minHeight: 40),
                  ),
              validator: (value) =>
                  value == null || value.trim().isEmpty || _parsedPhone != null
                  ? null
                  : 'Enter a valid phone number.',
            ),
            const SizedBox(height: 8),
          ],
          FilledButton(
            onPressed: _busy || !_canSubmit ? null : _submit,
            style: FilledButton.styleFrom(
              backgroundColor: CocolyChatTheme.primaryText(context),
              foregroundColor: Colors.white,
              disabledBackgroundColor: const Color(0xFF8D7B88),
              disabledForegroundColor: Colors.white,
              minimumSize: const Size.fromHeight(40),
            ),
            child: Text(
              _busy
                  ? 'Saving…'
                  : widget.forCall
                  ? 'Save details'
                  : 'Send message',
              style: CocolyChatTheme.text(
                15,
                weight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ),
          TextButton(
            onPressed: _busy ? null : widget.onCancel,
            child: Text(
              'Back',
              style: CocolyChatTheme.text(
                14,
                color: CocolyChatTheme.primaryText(context),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
