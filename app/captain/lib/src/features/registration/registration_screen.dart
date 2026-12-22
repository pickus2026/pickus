import '../../core/field_validation.dart';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/captain_locale.dart';
import '../../core/captain_api.dart';
import '../../core/widgets/welcome_layout.dart';

class RegistrationScreen extends StatefulWidget {
  const RegistrationScreen({super.key});
  @override
  State<RegistrationScreen> createState() => _RegistrationScreenState();
}

class _RegistrationScreenState extends State<RegistrationScreen> {
  final _form = GlobalKey<FormState>();
  static final _phonePattern = RegExp(r'^(?:[0-9]{10}|\+[1-9][0-9]{7,14})$');
  final _phone = TextEditingController();
  final _username = TextEditingController();
  final _password = TextEditingController();

  String get _phoneNumber => _phone.text.replaceAll(' ', '');

  final _name = TextEditingController();
  final _email = TextEditingController();
  final _otherCity = TextEditingController();
  String? _city;
  String? _error;
  bool _saving = false;
  static const _cities = [
    'Chennai',
    'Bengaluru',
    'Hyderabad',
    'Mumbai',
    'Delhi',
    'Pune',
    'Coimbatore',
    'Erode',
    'Other',
  ];

  @override
  void dispose() {
    _phone.dispose();
    _username.dispose();
    _password.dispose();
    _name.dispose();
    _email.dispose();
    _otherCity.dispose();
    super.dispose();
  }

  Future<void> _continue() async {
    if (_saving || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final api = CaptainApi.instance;
      await api.register({
        'phone': _phoneNumber,
        'username': _username.text.trim(),
        'password': _password.text,
        'name': _name.text.trim(),
        'email': _email.text.trim(),
        'city': _city == 'Other' ? _otherCity.text.trim() : _city,
      });
      if (mounted) {
        Navigator.of(context).pushReplacementNamed('/kyc');
      }
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => WelcomeLayout(
    children: [
      const WelcomeTitle('Enter your details'),
      AutofillGroup(
        child: Form(
          key: _form,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: Column(
            children: [
              TextFormField(
                controller: _name,
                enabled: !_saving,
                autofillHints: const [AutofillHints.name],
                textInputAction: TextInputAction.next,
                decoration: welcomeInput(context, 'Enter your name', 'Name'),
                validator: (value) =>
                    FieldValidation.text(value, 'your full name', min: 2),
              ),
              const SizedBox(height: 24),
              TextFormField(
                controller: _email,
                enabled: !_saving,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                textInputAction: TextInputAction.next,
                decoration: welcomeInput(
                  context,
                  'Enter your email',
                  'user@email.com',
                ),
                validator: FieldValidation.email,
              ),
              const SizedBox(height: 24),
              TextFormField(
                controller: _phone,
                enabled: !_saving,
                keyboardType: TextInputType.phone,
                autofillHints: const [AutofillHints.telephoneNumber],
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9+ ]')),
                  LengthLimitingTextInputFormatter(18),
                ],
                decoration: welcomeInput(
                  context,
                  'Enter your phone',
                  'Mobile number',
                ),
                validator: (_) => _phonePattern.hasMatch(_phoneNumber)
                    ? null
                    : context.tr('Enter a valid mobile number'),
              ),
              const SizedBox(height: 24),
              TextFormField(
                controller: _username,
                enabled: !_saving,
                autocorrect: false,
                autofillHints: const [AutofillHints.newUsername],
                decoration: welcomeInput(context, 'Username', 'Username'),
                validator: (value) =>
                    RegExp(
                      r'^[a-zA-Z][a-zA-Z0-9_.-]{2,29}$',
                    ).hasMatch(value?.trim() ?? '')
                    ? null
                    : context.tr(
                        'Use 3–30 characters, starting with a letter. Letters, digits, dots, underscores and hyphens are allowed.',
                      ),
              ),
              const SizedBox(height: 24),
              TextFormField(
                controller: _password,
                enabled: !_saving,
                obscureText: true,
                autocorrect: false,
                enableSuggestions: false,
                autofillHints: const [AutofillHints.newPassword],
                decoration: welcomeInput(
                  context,
                  'Enter your password',
                  'Password',
                ),
                validator: (value) =>
                    value != null &&
                        value.length >= 8 &&
                        value.length <= 128 &&
                        utf8.encode(value).length <= 72
                    ? null
                    : context.tr(
                        'Use at least 8 characters and at most 72 UTF-8 bytes.',
                      ),
              ),
              const SizedBox(height: 24),
              DropdownButtonFormField<String>(
                initialValue: _city,
                isExpanded: true,
                decoration: welcomeInput(context, 'Enter your city', 'City'),
                hint: Text(context.tr('City')),
                items: [
                  for (final city in _cities)
                    DropdownMenuItem(
                      value: city,
                      child: Text(context.tr(city)),
                    ),
                ],
                onChanged: _saving
                    ? null
                    : (value) => setState(() => _city = value),
                validator: (value) =>
                    value == null ? context.tr('Select your city') : null,
              ),
              if (_city == 'Other') ...[
                const SizedBox(height: 24),
                TextFormField(
                  controller: _otherCity,
                  enabled: !_saving,
                  decoration: welcomeInput(context, 'Enter your city', 'City'),
                  validator: (value) =>
                      FieldValidation.text(value, 'your city', min: 2),
                ),
              ],
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    context.tr(_error!),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              const SizedBox(height: 34),
              WelcomeButton('Continue', onPressed: _continue, busy: _saving),
            ],
          ),
        ),
      ),
    ],
  );
}
