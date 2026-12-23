import '../../core/field_validation.dart';
import 'package:captain/src/core/widgets/bike_loader.dart';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:geolocator/geolocator.dart';

import '../../core/captain_api.dart';
import '../../core/captain_locale.dart';
import '../../core/widgets/account_header.dart';
import '../errors/error_screen.dart';

const _brand = Color(0xFF00ADB8);
const _navy = Color(0xFF003B70);
const _background = Color(0xFFF2F9FC);
const _ink = Color(0xFF101828);
const _muted = Color(0xFF667085);
const _light = Color(0xFFE5F6FA);
const _border = Color(0xFFDCE5EB);

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, this.bottomClearance = 0});

  final double bottomClearance;

  @override
  ProfileScreenState createState() => ProfileScreenState();
}

class ProfileScreenState extends State<ProfileScreen> {
  final _api = CaptainApi.instance;
  final _fields = {
    for (final field in ['name', 'email', 'city'])
      field: TextEditingController(),
  };
  Map<String, dynamic>? _profile;
  Object? _loadError;
  String? _actionError;
  bool _loading = false;
  bool _saving = false;
  bool _photoBusy = false;
  bool _uploading = false;
  bool _confirming = false;
  bool _expired = false;

  String _text(String key) => _fields[key]!.text.trim();
  String _saved(String key) => _profile?[key] as String? ?? '';
  bool get _dirty =>
      _profile != null && _fields.keys.any((key) => _text(key) != _saved(key));
  bool get _valid =>
      _validation('name') == null &&
      _validation('city') == null &&
      _validation('email') == null;
  bool get _busy => _saving || _photoBusy;
  bool get _canSave => _dirty && _valid && !_busy && _api.token != null;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final controller in _fields.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    if (_loading || !_api.enabled || _api.token == null) return;
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final profile = await _api.profile();
      if (!mounted) return;
      if (profile == null) throw StateError('Missing profile');
      setState(() {
        _profile = profile;
        for (final entry in _fields.entries) {
          entry.value.text = _saved(entry.key);
        }
      });
    } catch (error) {
      if (mounted) setState(() => _loadError = error);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String? _validation(String key) {
    final value = _text(key);
    if (key == 'name') {
      return FieldValidation.text(value, 'your full name', min: 2);
    }
    if (key == 'city') return FieldValidation.text(value, 'your city');
    if (key == 'email') return FieldValidation.email(value, optional: true);
    return null;
  }

  Future<bool> _save() async {
    if (!_canSave) return false;
    final changes = <String, dynamic>{
      for (final key in _fields.keys)
        if (_text(key) != _saved(key))
          key: key == 'email' && _text(key).isEmpty ? null : _text(key),
    };
    setState(() {
      _saving = true;
      _actionError = null;
    });
    FocusScope.of(context).unfocus();
    try {
      final updated = await _api.updateProfile(changes);
      if (!mounted) return false;
      if (updated == null) throw StateError('Missing updated profile');
      setState(() {
        _profile = updated;
        for (final entry in _fields.entries) {
          entry.value.text = _saved(entry.key);
        }
      });
      _message('Profile updated successfully');
      return true;
    } catch (error) {
      if (mounted) {
        _showActionError(error, 'Could not save your profile. Try again.');
      }
      return false;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<bool> allowLeaving() async {
    if (_busy || _confirming) return false;
    if (!_dirty || _expired) return true;
    _confirming = true;
    try {
      final action = await showDialog<_LeaveAction>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: const CaptainText('Unsaved Changes'),
          content: const CaptainText(
            'You have unsaved changes. Would you like to save them before leaving?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: const CaptainText('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialog, _LeaveAction.discard),
              child: const CaptainText('Discard Changes'),
            ),
            FilledButton(
              onPressed: _canSave
                  ? () => Navigator.pop(dialog, _LeaveAction.save)
                  : null,
              child: const CaptainText('Save Changes'),
            ),
          ],
        ),
      );
      if (!mounted) return false;
      if (action == _LeaveAction.save) return await _save();
      if (action != _LeaveAction.discard) return false;
      setState(() {
        for (final entry in _fields.entries) {
          entry.value.text = _saved(entry.key);
        }
        _actionError = null;
      });
      return true;
    } finally {
      _confirming = false;
    }
  }

  Future<void> _open(String route) async {
    if (await allowLeaving() && mounted) {
      await Navigator.pushNamed(context, route);
    }
  }

  void _signIn() {
    Navigator.of(context).pushNamedAndRemoveUntil('/login', (_) => false);
  }

  void _message(String value) {
    ScaffoldMessenger.of(context)
      ..removeCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: CaptainText(value),
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        ),
      );
  }

  void _showActionError(Object error, String fallback) {
    setState(() {
      _expired = _errorKind(error) == CaptainErrorKind.sessionExpired;
      _actionError = switch (error) {
        FormatException(:final message) => message,
        CaptainApiException(isNetwork: true) =>
          'Check your connection and try again.',
        CaptainApiException(statusCode: final code) when (code ?? 0) < 500 =>
          error.message,
        _ => fallback,
      };
    });
  }

  Future<void> _changePhoto() async {
    if (_busy || _api.token == null) return;
    setState(() {
      _photoBusy = true;
      _actionError = null;
    });
    try {
      final option = await showModalBottomSheet<_PhotoAction>(
        context: context,
        showDragHandle: true,
        builder: (sheet) => SafeArea(
          child: Wrap(
            children: [
              if (kIsWeb ||
                  defaultTargetPlatform == TargetPlatform.android ||
                  defaultTargetPlatform == TargetPlatform.iOS)
                _photoOption(
                  sheet,
                  'Take Photo',
                  Icons.camera_alt_outlined,
                  _PhotoAction.camera,
                ),
              _photoOption(
                sheet,
                'Choose from Gallery',
                Icons.photo_library_outlined,
                _PhotoAction.gallery,
              ),
              if (_profile?['photoData'] != null)
                _photoOption(
                  sheet,
                  'Remove Photo',
                  Icons.delete_outline,
                  _PhotoAction.remove,
                ),
              ListTile(
                leading: const Icon(Icons.close),
                title: const CaptainText('Cancel'),
                onTap: () => Navigator.pop(sheet),
              ),
            ],
          ),
        ),
      );
      if (!mounted || option == null) return;
      String? data;
      if (option != _PhotoAction.remove) {
        final selected = await ImagePicker().pickImage(
          source: option == _PhotoAction.camera
              ? ImageSource.camera
              : ImageSource.gallery,
          maxWidth: 512,
          maxHeight: 512,
          imageQuality: 75,
          requestFullMetadata: false,
        );
        if (!mounted || selected == null) return;
        if (await selected.length() > 12 * 1024 * 1024) {
          throw const FormatException('Choose a photo smaller than 12 MB.');
        }
        final image = await _squarePhoto(await selected.readAsBytes());
        if (!mounted) return;
        final approved = await showDialog<bool>(
          context: context,
          builder: (dialog) => AlertDialog(
            title: const CaptainText('Square Photo Preview'),
            content: Image.memory(
              image,
              width: 224,
              height: 224,
              fit: BoxFit.contain,
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialog),
                child: const CaptainText('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialog, true),
                child: const CaptainText('Use Photo'),
              ),
            ],
          ),
        );
        if (!mounted || approved != true) return;
        data = 'data:image/png;base64,${base64Encode(image)}';
      }
      setState(() => _uploading = true);
      final updated = await _api.updateProfile({'photoData': data});
      if (!mounted) return;
      if (updated == null) throw StateError('Missing updated photo');
      setState(
        () => _profile = {..._profile!, 'photoData': updated['photoData']},
      );
      _message(
        data == null ? 'Profile photo removed' : 'Profile photo updated',
      );
    } on PlatformException catch (error) {
      if (!mounted) return;
      if (error.code.contains('access') ||
          error.code.contains('permission') ||
          error.code.contains('restricted')) {
        await showDialog<void>(
          context: context,
          builder: (dialog) => AlertDialog(
            title: const CaptainText('Photo access denied'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Image.asset(
                  CaptainErrorKind.permissionDenied.image,
                  height: 96,
                  excludeFromSemantics: true,
                ),
                const CaptainText(
                  'Allow camera or photo access in your device settings and try again.',
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialog),
                child: const CaptainText('Close'),
              ),
              FilledButton(
                onPressed: () async {
                  Navigator.pop(dialog);
                  try {
                    await Geolocator.openAppSettings();
                  } catch (_) {
                    /* Open settings manually on unsupported platforms. */
                  }
                },
                child: const Text('Open settings'),
              ),
            ],
          ),
        );
      } else {
        _showActionError(error, 'Could not open your photo. Try again.');
      }
    } catch (error) {
      if (mounted) {
        _showActionError(error, 'Could not update your photo. Try again.');
      }
    } finally {
      if (mounted) {
        setState(() {
          _photoBusy = false;
          _uploading = false;
        });
      }
    }
  }

  Widget _photoOption(
    BuildContext sheet,
    String label,
    IconData icon,
    _PhotoAction option,
  ) => ListTile(
    leading: Icon(icon, color: _navy),
    title: CaptainText(label),
    onTap: () => Navigator.pop(sheet, option),
  );

  @override
  Widget build(BuildContext context) {
    final namedRoute = ModalRoute.of(context)?.settings.name == '/profile';
    return PopScope(
      canPop: (!_dirty || _expired) && !_busy,
      onPopInvokedWithResult: (didPop, result) async {
        if (!didPop &&
            Navigator.canPop(context) &&
            await allowLeaving() &&
            context.mounted) {
          Navigator.of(context).pop(result);
        }
      },
      child: Scaffold(
        backgroundColor: _background,
        body: Center(
          child: SizedBox.expand(
            child: Stack(
              fit: StackFit.expand,
              children: [
                const Image(
                  image: AssetImage(
                    'assets/images/greetings/sky_blue_delivery_roadscape.png',
                  ),
                  fit: BoxFit.cover,
                  alignment: Alignment.topCenter,
                  excludeFromSemantics: true,
                ),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0xCCF2F9FC),
                        _background,
                        Color(0xDDF2F9FC),
                      ],
                    ),
                  ),
                ),
                const Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: 210,
                  child: AccountHeader(),
                ),
                SafeArea(
                  bottom: widget.bottomClearance == 0,
                  child: CustomScrollView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    slivers: [
                      SliverPadding(
                        padding: EdgeInsets.fromLTRB(
                          16,
                          12,
                          16,
                          16 + widget.bottomClearance,
                        ),
                        sliver: SliverToBoxAdapter(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Stack(
                                alignment: Alignment.center,
                                children: [
                                  const Center(
                                    child: CaptainText(
                                      'My Profile',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 26,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                  if (namedRoute && Navigator.canPop(context))
                                    const Align(
                                      alignment: Alignment.centerLeft,
                                      child: BackButton(color: Colors.white),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              if (_loading)
                                const _ProfileSkeleton()
                              else ...[
                                Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    _avatar(),
                                    if (MediaQuery.sizeOf(context).width > 380)
                                      const Positioned(
                                        right: 0,
                                        bottom: 0,
                                        child: ExcludeSemantics(
                                          child: TickerMode(
                                            enabled: false,
                                            child: BikeLoader(
                                              size: 72,
                                              color: _brand,
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 20),
                                if (_expired || _loadError != null)
                                  _errorPanel(
                                    _expired
                                        ? CaptainErrorKind.sessionExpired
                                        : _errorKind(_loadError!),
                                  )
                                else if (_profile == null)
                                  _card(
                                    Padding(
                                      padding: const EdgeInsets.all(18),
                                      child: Column(
                                        children: [
                                          const CaptainText(
                                            'Sign in to view and edit your profile.',
                                            textAlign: TextAlign.center,
                                          ),
                                          const SizedBox(height: 8),
                                          FilledButton(
                                            onPressed: _signIn,
                                            child: const CaptainText('Sign In'),
                                          ),
                                        ],
                                      ),
                                    ),
                                  )
                                else
                                  _form(),
                                const SizedBox(height: 24),
                                _links(),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _avatar() {
    final photo = _expired ? null : captainProfilePhoto(_profile?['photoData']);
    final canEdit = _profile != null && !_expired && _api.token != null;
    final hasName = !_expired && _saved('name').trim().isNotEmpty;
    return Column(
      children: [
        Stack(
          alignment: AlignmentDirectional.bottomEnd,
          children: [
            Container(
              padding: const EdgeInsets.all(5),
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Color(0x20008F9B),
                    blurRadius: 9,
                    offset: Offset(0, 3),
                  ),
                ],
              ),
              child: CircleAvatar(
                radius: 52,
                backgroundColor: const Color(0xFFC1EFF7),
                foregroundImage: photo,
                onForegroundImageError: photo == null ? null : (_, _) {},
                child: const Icon(Icons.person_rounded, size: 72, color: _navy),
              ),
            ),
            IconButton.filled(
              tooltip: context.tr('Change photo'),
              onPressed: canEdit && !_busy ? _changePhoto : null,
              style: IconButton.styleFrom(
                backgroundColor: _brand,
                foregroundColor: Colors.white,
              ),
              icon: _uploading
                  ? const SizedBox.square(
                      dimension: 20,
                      child: BikeLoader(
                        color: Colors.white,
                        semanticsLabel: 'Updating profile photo',
                      ),
                    )
                  : const Icon(Icons.edit_rounded, size: 18),
            ),
          ],
        ),
        const SizedBox(height: 9),
        Text(
          hasName ? _saved('name') : context.tr('Rider Profile'),
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: _ink,
            fontSize: 27,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 6),
        const CaptainText(
          'Update your personal information.',
          textAlign: TextAlign.center,
          style: TextStyle(color: _muted, fontSize: 15),
        ),
      ],
    );
  }

  Widget _form() => _card(
    Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _field('name', 'Full name', Icons.person_outline_rounded),
          const SizedBox(height: 16),
          _field(
            'email',
            'Email',
            Icons.mail_outline_rounded,
            keyboard: TextInputType.emailAddress,
          ),
          const SizedBox(height: 16),
          _field('city', 'City', Icons.location_on_outlined),
          const SizedBox(height: 16),
          TextFormField(
            initialValue: _saved('phone'),
            readOnly: true,
            enableInteractiveSelection: false,
            decoration: _input(
              'Phone number',
              Icons.phone_outlined,
              locked: true,
            ),
          ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: () => _open('/support'),
              icon: const Icon(Icons.info_outline, size: 18),
              label: const CaptainText(
                'Contact support to change your phone number.',
              ),
              style: TextButton.styleFrom(
                foregroundColor: _navy,
                alignment: AlignmentDirectional.centerStart,
              ),
            ),
          ),
          if (_actionError != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: CaptainText(
                _actionError!,
                style: const TextStyle(color: Color(0xFFDC2626)),
              ),
            ),
          const SizedBox(height: 6),
          FilledButton.icon(
            onPressed: _canSave ? _save : null,
            style: FilledButton.styleFrom(
              backgroundColor: _brand,
              foregroundColor: Colors.white,
              minimumSize: const Size(0, 56),
            ),
            icon: _saving
                ? const SizedBox.square(dimension: 18, child: BikeLoader())
                : const Icon(Icons.save_outlined),
            label: CaptainText(_saving ? 'Saving profile…' : 'Save Profile'),
          ),
        ],
      ),
    ),
  );

  Widget _field(
    String key,
    String label,
    IconData icon, {
    TextInputType? keyboard,
  }) => TextFormField(
    controller: _fields[key],
    enabled: !_busy,
    keyboardType: keyboard,
    textCapitalization: keyboard == TextInputType.emailAddress
        ? TextCapitalization.none
        : TextCapitalization.words,
    inputFormatters: [
      LengthLimitingTextInputFormatter(key == 'email' ? 254 : 120),
    ],
    onChanged: (_) => setState(() => _actionError = null),
    decoration: _input(label, icon).copyWith(
      errorText: _text(key) == _saved(key) || _validation(key) == null
          ? null
          : context.tr(_validation(key)!),
    ),
  );

  InputDecoration _input(
    String label,
    IconData icon, {
    bool locked = false,
  }) => InputDecoration(
    labelText: context.tr(label),
    prefixIcon: Container(
      margin: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: const Color(0xFFEFFCFD),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(icon, color: _brand),
    ),
    suffixIcon: locked ? const Icon(Icons.lock_outline, color: _muted) : null,
    filled: true,
    fillColor: const Color(0xFFFCFDFF),
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: _border),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: _brand, width: 2),
    ),
  );

  Widget _links() => _card(
    Column(
      children: [
        _link(
          'Settings & Account',
          'Manage app settings and account',
          '/settings',
          const Icon(Icons.settings_outlined, color: _navy),
        ),
        const Divider(height: 1, indent: 16, endIndent: 16, color: _border),
        _link(
          'Help & Support',
          'Get help or raise a support ticket',
          '/support',
          Image.asset(
            'assets/images/tabs/support.png',
            width: 24,
            color: _navy,
            excludeFromSemantics: true,
          ),
        ),
      ],
    ),
  );

  Widget _link(String title, String subtitle, String route, Widget icon) =>
      ListTile(
        leading: Container(
          width: 44,
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: _light,
            borderRadius: BorderRadius.circular(12),
          ),
          child: icon,
        ),
        title: CaptainText(
          title,
          style: const TextStyle(fontWeight: FontWeight.w800, color: _ink),
        ),
        subtitle: CaptainText(subtitle, style: const TextStyle(color: _muted)),
        trailing: const Icon(Icons.chevron_right, color: _navy),
        onTap: () => _open(route),
      );

  Widget _errorPanel(CaptainErrorKind kind) => _card(
    Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Image.asset(kind.image, height: 96, excludeFromSemantics: true),
          CaptainText(
            kind.title,
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          CaptainText(kind.description, textAlign: TextAlign.center),
          TextButton(
            onPressed: kind == CaptainErrorKind.sessionExpired
                ? _signIn
                : _load,
            child: CaptainText(
              kind == CaptainErrorKind.sessionExpired ? 'Sign In' : 'Try Again',
            ),
          ),
        ],
      ),
    ),
  );
}

enum _LeaveAction { save, discard }

enum _PhotoAction { camera, gallery, remove }

CaptainErrorKind _errorKind(Object error) => switch (error) {
  CaptainApiException(statusCode: 401) => CaptainErrorKind.sessionExpired,
  CaptainApiException(isNetwork: true) => CaptainErrorKind.network,
  CaptainApiException(statusCode: final code) when (code ?? 0) >= 500 =>
    CaptainErrorKind.server,
  _ => CaptainErrorKind.applicationCrash,
};

Widget _card(Widget child) => DecoratedBox(
  decoration: BoxDecoration(
    borderRadius: BorderRadius.circular(18),
    boxShadow: const [
      BoxShadow(color: Color(0x150084A1), blurRadius: 14, offset: Offset(0, 4)),
    ],
  ),
  child: Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(18),
    clipBehavior: Clip.antiAlias,
    child: child,
  ),
);

class _ProfileSkeleton extends StatelessWidget {
  const _ProfileSkeleton();

  @override
  Widget build(BuildContext context) => Semantics(
    label: context.tr('Loading profile'),
    child: Column(
      children: [
        const ExcludeSemantics(child: BikeLoader()),
        const CircleAvatar(radius: 53, backgroundColor: _light),
        const SizedBox(height: 14),
        _block(24, width: 140),
        for (var index = 0; index < 4; index++) _block(52),
        _block(100),
      ],
    ),
  );

  Widget _block(double height, {double width = double.infinity}) => Container(
    width: width,
    height: height,
    margin: const EdgeInsets.only(bottom: 12),
    decoration: BoxDecoration(
      color: _light,
      borderRadius: BorderRadius.circular(12),
    ),
  );
}

MemoryImage? captainProfilePhoto(Object? value) {
  if (value is! String || !value.startsWith('data:image/')) return null;
  try {
    return MemoryImage(base64Decode(value.split(',').last));
  } on FormatException {
    return null;
  }
}

Future<Uint8List> _squarePhoto(Uint8List bytes) async {
  final jpeg =
      bytes.length >= 3 &&
      bytes[0] == 255 &&
      bytes[1] == 216 &&
      bytes[2] == 255;
  final png =
      bytes.length >= 8 &&
      bytes[0] == 137 &&
      String.fromCharCodes(bytes.sublist(1, 4)) == 'PNG';
  final webp =
      bytes.length >= 12 &&
      String.fromCharCodes(bytes.sublist(0, 4)) == 'RIFF' &&
      String.fromCharCodes(bytes.sublist(8, 12)) == 'WEBP';
  if (!jpeg && !png && !webp) {
    throw const FormatException('Choose a JPEG, PNG, or WebP image.');
  }
  final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
  final codec = await ui.instantiateImageCodecWithSize(
    buffer,
    getTargetSize: (width, height) {
      if (width >= height && width > 512) {
        return const ui.TargetImageSize(width: 512);
      }
      if (height > 512) return const ui.TargetImageSize(height: 512);
      return const ui.TargetImageSize();
    },
  );
  try {
    final source = (await codec.getNextFrame()).image;
    try {
      final side = source.width < source.height
          ? source.width.toDouble()
          : source.height.toDouble();
      final crop = Rect.fromCenter(
        center: Offset(source.width / 2, source.height / 2),
        width: side,
        height: side,
      );
      for (final limit in [384, 320, 256, 224]) {
        final size = side < limit ? side.toInt() : limit;
        final recorder = ui.PictureRecorder();
        Canvas(recorder).drawImageRect(
          source,
          crop,
          Rect.fromLTWH(0, 0, size.toDouble(), size.toDouble()),
          Paint()..filterQuality = FilterQuality.medium,
        );
        final picture = recorder.endRecording();
        try {
          final image = await picture.toImage(size, size);
          try {
            final png = await image.toByteData(format: ui.ImageByteFormat.png);
            if (png != null && png.lengthInBytes <= 256000) {
              return png.buffer.asUint8List(
                png.offsetInBytes,
                png.lengthInBytes,
              );
            }
          } finally {
            image.dispose();
          }
        } finally {
          picture.dispose();
        }
      }
    } finally {
      source.dispose();
    }
  } finally {
    codec.dispose();
  }
  throw const FormatException('Choose a smaller photo.');
}
