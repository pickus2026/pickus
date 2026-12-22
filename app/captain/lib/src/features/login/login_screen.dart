import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/app_palette.dart';
import '../../core/captain_api.dart';
import '../../core/captain_locale.dart';
import '../../core/widgets/welcome_layout.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.setupDestination});

  final String? setupDestination;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  static final _username = RegExp(r'^[a-zA-Z][a-zA-Z0-9_.-]{2,29}$');
  static final _phone = RegExp(r'^\+?[0-9]{10,15}$');
  final _form = GlobalKey<FormState>();
  final _identifier = TextEditingController();
  final _password = TextEditingController();
  bool _obscurePassword = true;
  bool _busy = false;
  String? _error;

  bool get _settingUp => widget.setupDestination != null;

  @override
  void dispose() {
    _identifier.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });

    final api = CaptainApi.instance;
    try {
      if (_settingUp) {
        await api.setCredentials(_identifier.text.trim(), _password.text);
      } else {
        await api.login(_identifier.text.trim(), _password.text);
      }
      if (!mounted) return;
      TextInput.finishAutofillContext(shouldSave: api.enabled);
      final navigator = Navigator.of(context);
      if (widget.setupDestination == '/kyc') {
        navigator.pushReplacementNamed('/kyc');
      } else {
        navigator.pushNamedAndRemoveUntil('/dashboard', (_) => false);
      }
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String? _validateIdentifier(String? input) {
    final value = input?.trim() ?? '';
    if (_username.hasMatch(value) ||
        (!_settingUp && _phone.hasMatch(value.replaceAll(RegExp(r'\s'), '')))) {
      return null;
    }
    return context.tr(
      _settingUp
          ? 'Use 3–30 characters, starting with a letter. Letters, digits, dots, underscores and hyphens are allowed.'
          : 'Enter a valid username or phone number.',
    );
  }

  String? _validatePassword(String? value) {
    if (value == null || value.isEmpty) {
      return context.tr('Enter your password.');
    }
    if (value.length > 128 ||
        (_settingUp && (value.length < 8 || utf8.encode(value).length > 72))) {
      return context.tr(_settingUp
          ? 'Use at least 8 characters and at most 72 UTF-8 bytes.'
          : 'Use at most 128 characters for your password.');
    }
    return null;
  }

  @override
  Widget build(BuildContext context) => WelcomeLayout(
    topSpacing: _settingUp ? 28 : 56,
    children: [
      if (!_settingUp) ...[
        Text.rich(
          TextSpan(
            text: context.tr('Welcome Back, '),
            children: [
              TextSpan(
                text: context.tr('Rider!'),
                style: const TextStyle(color: AppPalette.navy),
              ),
            ],
          ),
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: AppPalette.ink,
            fontSize: 25,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 42),
      ],
      WelcomeTitle(_settingUp ? 'Set up your login' : 'Enter your credentials'),
      AutofillGroup(
        onDisposeAction: AutofillContextAction.cancel,
        child: Form(
          key: _form,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: Column(
            children: [
              TextFormField(
                controller: _identifier,
                enabled: !_busy,
                maxLength: 64,
                autocorrect: false,
                enableSuggestions: false,
                keyboardType: TextInputType.visiblePassword,
                textInputAction: TextInputAction.next,
                autofillHints: [
                  if (_settingUp)
                    AutofillHints.newUsername
                  else
                    AutofillHints.username,
                ],
                decoration: welcomeInput(
                  context,
                  _settingUp ? 'Username' : 'Enter your User ID',
                  _settingUp ? 'Username' : 'Enter username or phone number',
                ).copyWith(counterText: ''),
                validator: _validateIdentifier,
              ),
              const SizedBox(height: 24),
              TextFormField(
                controller: _password,
                enabled: !_busy,
                obscureText: _obscurePassword,
                autocorrect: false,
                enableSuggestions: false,
                textInputAction: TextInputAction.done,
                autofillHints: [
                  if (_settingUp)
                    AutofillHints.newPassword
                  else
                    AutofillHints.password,
                ],
                decoration:
                    welcomeInput(
                      context,
                      'Enter your password',
                      'Password',
                    ).copyWith(
                      suffixIcon: IconButton(
                        tooltip: context.tr(
                          _obscurePassword ? 'Show password' : 'Hide password',
                        ),
                        icon: Icon(
                          _obscurePassword
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                        ),
                        onPressed: () => setState(
                          () => _obscurePassword = !_obscurePassword,
                        ),
                      ),
                    ),
                validator: _validatePassword,
                onFieldSubmitted: (_) => _submit(),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    context.tr(_error!),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              const SizedBox(height: 34),
              WelcomeButton('Continue', onPressed: _submit, busy: _busy),
            ],
          ),
        ),
      ),
    ],
  );
}
