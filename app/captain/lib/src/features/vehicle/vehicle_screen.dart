import '../../core/field_validation.dart';
import 'package:flutter/material.dart';
import '../../core/captain_api.dart';
import '../../core/module_screen.dart';
import '../../core/widgets/welcome_layout.dart';

class VehicleScreen extends StatefulWidget {
  const VehicleScreen({super.key});
  @override
  State<VehicleScreen> createState() => _VehicleScreenState();
}

class _VehicleScreenState extends State<VehicleScreen> {
  final _form = GlobalKey<FormState>();
  final _plate = TextEditingController();
  final _model = TextEditingController();
  String _type = 'Bike';
  bool _busy = false;
  String? _error;
  @override
  void dispose() {
    _plate.dispose();
    _model.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await CaptainApi.instance.request('PUT', '/captain/vehicle', {
        'plate': _plate.text.trim().toUpperCase(),
        'model': _model.text.trim(),
        'type': _type,
      });
      if (mounted) {
        Navigator.of(
          context,
        ).pushNamedAndRemoveUntil('/dashboard', (_) => false);
      }
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => !CaptainApi.instance.enabled
      ? const ModuleScreen(id: 'vehicle')
      : WelcomeLayout(
          children: [
            const WelcomeTitle('Vehicle Management'),
            Form(
              key: _form,
              autovalidateMode: AutovalidateMode.onUserInteraction,
              child: Column(
                children: [
                  TextFormField(
                    controller: _plate,
                    enabled: !_busy,
                    decoration: const InputDecoration(
                      labelText: 'Registration number',
                    ),
                    validator: (value) => FieldValidation.text(
                      value,
                      'your vehicle registration',
                      max: 30,
                    ),
                  ),
                  const SizedBox(height: 20),
                  TextFormField(
                    controller: _model,
                    enabled: !_busy,
                    decoration: const InputDecoration(
                      labelText: 'Vehicle model',
                    ),
                    validator: (value) =>
                        FieldValidation.text(value, 'your vehicle model'),
                  ),
                  const SizedBox(height: 20),
                  DropdownButtonFormField<String>(
                    initialValue: _type,
                    validator: (value) =>
                        ['Bike', 'Scooter', 'Bicycle', 'Car'].contains(value)
                        ? null
                        : 'Select a vehicle type.',
                    decoration: const InputDecoration(
                      labelText: 'Vehicle type',
                    ),
                    items: ['Bike', 'Scooter', 'Bicycle', 'Car']
                        .map(
                          (value) => DropdownMenuItem(
                            value: value,
                            child: Text(value),
                          ),
                        )
                        .toList(),
                    onChanged: _busy
                        ? null
                        : (value) => setState(() => _type = value!),
                  ),
                  const SizedBox(height: 20),
                  if (_error != null)
                    Text(_error!, style: const TextStyle(color: Colors.red)),
                  const Text(
                    'Your documents and vehicle details will be reviewed by an administrator.',
                  ),
                  const SizedBox(height: 20),
                  WelcomeButton(
                    _busy ? 'Saving…' : 'Submit application',
                    onPressed: _save,
                  ),
                ],
              ),
            ),
          ],
        );
}
