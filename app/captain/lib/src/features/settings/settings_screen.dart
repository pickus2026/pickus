import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import '../../core/captain_api.dart';
import '../../core/captain_locale.dart';
import '../../core/push_notifications.dart';
import '../../core/rider_presence.dart';
import '../../core/widgets/account_header.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen>
    with WidgetsBindingObserver {
  static const _overlay = MethodChannel('com.rydo.captain/overlay');
  bool floatingLogo = false;
  bool get _supportsOverlay =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  final api = CaptainApi.instance;
  bool notifications = true;
  bool busy = false;
  String? error;
  List<Map<String, dynamic>> legalDocuments = [];

  Future<void> _loadLegal() async {
    try {
      final documents = await loadLegalDocuments();
      if (mounted) setState(() => legalDocuments = documents);
    } catch (_) {
      // Keep existing visibility on a temporary connection failure.
    }
  }

  bool _legalVisible(String id) =>
      legalDocuments.any((d) => d['id'] == id && d['visible'] == true);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadOverlay();
    _load();
    _loadLegal();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _loadOverlay();
      _loadLegal();
    }
  }

  Future<void> _loadOverlay() async {
    if (!_supportsOverlay) return;
    try {
      final enabled = await _overlay.invokeMethod<bool>('status') ?? false;
      if (mounted) setState(() => floatingLogo = enabled);
    } on PlatformException {
      // The rest of settings remains available when the platform denies access.
    } on MissingPluginException {
      // Widget tests and older native builds do not register this channel.
    }
  }

  Future<void> _setOverlay(bool value) async {
    try {
      final enabled =
          await _overlay.invokeMethod<bool>('setEnabled', value) ?? false;
      if (mounted) setState(() => floatingLogo = enabled);
    } catch (_) {
      if (mounted) {
        setState(
          () => error =
              'Could not change floating logo. Check display over other apps permission.',
        );
      }
    }
  }

  Future<void> _load() async {
    if (!api.enabled || api.token == null) return;
    try {
      final data = await api.settings();
      if (mounted && data != null) {
        setState(() => notifications = data['notifications'] == true);
      }
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    }
  }

  Future<void> _setNotifications(bool value) async {
    setState(() {
      notifications = value;
      error = null;
    });
    if (!api.enabled || api.token == null) return;
    try {
      await api.updateSettings({'notifications': value});
      if (value) await PushNotifications.instance.reconnect();
    } catch (e) {
      if (mounted) {
        setState(() {
          notifications = !value;
          error = e.toString();
        });
      }
    }
  }

  Future<void> _copyDeviceToken() async {
    try {
      final token = await PushNotifications.instance.deviceTokenForTesting();
      if (!mounted) return;
      if (token == null || token.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Allow notifications in phone settings, then try again.',
            ),
          ),
        );
        return;
      }
      await Clipboard.setData(ClipboardData(text: token));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'FCM token copied. Share it only with your test administrator.',
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not get the FCM token. Check your connection and try again.',
            ),
          ),
        );
      }
    }
  }

  Future<void> _deleteAccount() async {
    if (!api.enabled || api.token == null || busy) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const CaptainText('Delete account?'),
        content: const CaptainText(
          'This removes your profile, photo, support tickets, and sessions from this development service. It cannot be undone. Active deliveries must be resolved first.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const CaptainText('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const CaptainText('Delete account'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await api.deleteAccount();
      if (_supportsOverlay) await _setOverlay(false);
      if (mounted) {
        Navigator.of(context).pushNamedAndRemoveUntil('/login', (_) => false);
      }
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _logout() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      if (api.enabled && api.token != null) {
        await api.request('POST', '/auth/logout');
      }
      await api.clearSession();
      if (_supportsOverlay) await _setOverlay(false);
      if (mounted) {
        Navigator.of(context).pushNamedAndRemoveUntil('/login', (_) => false);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          error = e.toString();
          busy = false;
        });
      }
    }
  }

  Widget _tile(
    String title,
    IconData icon, {
    String? subtitle,
    VoidCallback? onTap,
    Widget? trailing,
    bool danger = false,
  }) => Container(
    margin: const EdgeInsets.only(bottom: 10),
    decoration: BoxDecoration(
      color: danger ? const Color(0xFFFFF0F3) : const Color(0xFFFCFDFF),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: Colors.white, width: 1.5),
      boxShadow: const [
        BoxShadow(
          color: Color(0x100087A0),
          blurRadius: 10,
          offset: Offset(0, 4),
        ),
      ],
    ),
    child: ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
      leading: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: danger ? const Color(0xFFFFDFE5) : const Color(0xFFE1F9FC),
          borderRadius: BorderRadius.circular(15),
        ),
        child: Icon(
          icon,
          color: danger ? Colors.red : const Color(0xFF008994),
          size: 28,
        ),
      ),
      title: CaptainText(
        title,
        style: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w700,
          color: danger ? Colors.red : const Color(0xFF101828),
        ),
      ),
      subtitle: subtitle == null
          ? null
          : CaptainText(
              subtitle,
              style: const TextStyle(fontSize: 13, color: Color(0xFF4B6080)),
            ),
      trailing:
          trailing ??
          Icon(
            Icons.chevron_right,
            color: danger ? Colors.red : const Color(0xFF4B6080),
          ),
      onTap: busy ? null : onTap,
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFF0FAFD),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 550),
        child: Stack(
          children: [
            const Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 160,
              child: AccountHeader(settings: true),
            ),
            SafeArea(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
                children: [
                  Row(
                    children: [
                      Container(
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                        ),
                        child: const BackButton(color: Color(0xFF008C99)),
                      ),
                      const SizedBox(width: 18),
                      const CaptainText(
                        'Settings',
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 42),
                  _tile(
                    'Language',
                    Icons.language,
                    subtitle:
                        captainLanguages[Localizations.localeOf(context)]!,
                    onTap: () => Navigator.pushNamed(context, '/language'),
                  ),
                  _tile(
                    'Notifications',
                    Icons.notifications_none_rounded,
                    subtitle: 'Receive optional push notifications',
                    trailing: Switch(
                      value: notifications,
                      activeTrackColor: const Color(0xFF00AFBA),
                      activeThumbColor: Colors.white,
                      onChanged: busy ? null : _setNotifications,
                    ),
                  ),
                  _tile(
                    'Notification connection',
                    Icons.sync,
                    subtitle: 'Tap to reconnect this phone',
                    onTap: () => PushNotifications.instance.reconnect(),
                  ),
                  ValueListenableBuilder<String>(
                    valueListenable: PushNotifications.instance.connectionStatus,
                    builder: (_, status, _) => Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                      child: Text(status),
                    ),
                  ),
                  _tile(
                    'Copy FCM token',
                    Icons.copy_rounded,
                    subtitle: 'For a test notification to this phone',
                    onTap: _copyDeviceToken,
                  ),
                  if (_supportsOverlay)
                    _tile(
                      'Floating rider logo',
                      Icons.picture_in_picture_alt,
                      subtitle:
                          'Show over other apps while online. Tap × on the logo to hide; enable here to show again.',
                      trailing: Switch(
                        value: floatingLogo,
                        onChanged: busy ? null : _setOverlay,
                      ),
                    ),
                  if (_supportsOverlay)
                    ValueListenableBuilder<String?>(
                      valueListenable: RiderPresence.status,
                      builder: (_, status, _) => status == null ? const SizedBox.shrink() : Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12), child: Text(status),
                      ),
                    ),
                  _tile(
                    'Navigation',
                    Icons.map_outlined,
                    subtitle: 'Google Maps',
                    trailing: const SizedBox.shrink(),
                  ),
                  if (_legalVisible('privacy'))
                    _tile(
                      'Privacy policy',
                      Icons.verified_user_outlined,
                      onTap: () => Navigator.pushNamed(context, '/privacy'),
                    ),
                  if (_legalVisible('disclaimer'))
                    _tile(
                      'Disclaimer',
                      Icons.info_outline,
                      onTap: () => Navigator.pushNamed(context, '/disclaimer'),
                    ),
                  _tile(
                    'Help & support',
                    Icons.headset_mic_outlined,
                    onTap: () => Navigator.pushNamed(context, '/support'),
                  ),
                  if (error != null)
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: CaptainText(
                        error!,
                        style: const TextStyle(color: Colors.red),
                      ),
                    ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Divider(color: Color(0xFFD0E9EE)),
                  ),
                  _tile('Log out', Icons.logout_rounded, onTap: _logout),
                  _tile(
                    'Delete account',
                    Icons.delete_outline_rounded,
                    danger: true,
                    onTap: !api.enabled || api.token == null
                        ? null
                        : _deleteAccount,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
