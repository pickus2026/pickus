import '../../core/field_validation.dart';
import 'package:captain/src/core/widgets/bike_loader.dart';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/captain_api.dart';
import '../../core/captain_locale.dart';
import '../errors/error_screen.dart';

const _brand = Color(0xFF05A5C9);
const _teal = Color(0xFF008BA5);
const _background = Color(0xFFF2F9FC);
const _ink = Color(0xFF101828);
const _muted = Color(0xFF667085);
const _light = Color(0xFFE5F6FA);
const _notice =
    'Tickets can be submitted and stored here. Live support is not currently connected. For immediate danger, contact local emergency services.';

const _categories = {
  'orders': 'Order-related issue',
  'wallet': 'Earnings and wallet',
  'bank': 'Bank account and withdrawal',
  'kyc': 'KYC and verification',
  'account': 'Profile and account',
  'gps': 'GPS and location',
  'app': 'Application technical issue',
  'other': 'Other',
};

const _quickHelp = [
  (category: 'orders', title: 'Orders', asset: 'orders'),
  (category: 'wallet', title: 'Wallet', asset: 'wallet'),
  (category: 'account', title: 'Account', asset: 'profile'),
  (category: 'app', title: 'App Issues', asset: null),
];

const _faqs = [
  (
    'orders',
    'How do I receive orders?',
    'Sign in, go Online from Home, and keep the app open.',
  ),
  (
    'orders',
    'Why can’t I see an order?',
    'A request may expire or another rider may accept it first.',
  ),
  (
    'wallet',
    'How are earnings shown?',
    'The development API totals fees from delivered orders. Payouts are not available.',
  ),
  (
    'orders',
    'How do I accept a package delivery?',
    'Go online, open Orders, and select an available package request. Review the pickup and delivery details before accepting.',
  ),
  (
    'orders',
    'What should I do if a customer is unavailable?',
    'Use Report an issue on the active delivery, or raise a ticket here and include the order ID.',
  ),
  (
    'wallet',
    'Can I add a bank account or withdraw?',
    'Open Wallet & Payout to add your account holder name, bank account number and IFSC code. You can request a withdrawal every Saturday (IST).',
  ),
  (
    'account',
    'How do I update my profile?',
    'Open Profile to update your personal information.',
  ),
  (
    'account',
    'How do I complete KYC verification?',
    'Complete the KYC step during onboarding and submit the requested details. Submission and verification are separate steps.',
  ),
  (
    'app',
    'Why is my GPS not working?',
    'Turn on device location and allow location access for the rider app.',
  ),
  (
    'app',
    'Why am I not receiving notifications?',
    'Check the notification setting in the app and your device settings. Go online to see available order requests.',
  ),
  (
    'app',
    'How do I report an application issue?',
    'Raise a ticket and explain what happened, what you expected, and how to reproduce it.',
  ),
];

class SupportScreen extends StatefulWidget {
  const SupportScreen({super.key, this.bottomClearance});

  final double? bottomClearance;

  @override
  State<SupportScreen> createState() => _SupportScreenState();
}

class _SupportScreenState extends State<SupportScreen> {
  final _api = CaptainApi.instance;
  List<Map<String, dynamic>> _tickets = [];
  Object? _error;
  bool _loading = false;
  bool _openingForm = false;
  int _loadRevision = 0;
  String? _category;
  String? _expanded;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool afterSubmission = false}) async {
    if ((_loading && !afterSubmission) || !_api.enabled) return;
    final revision = ++_loadRevision;
    if (_api.token == null) {
      setState(() {
        _tickets = [];
        _loading = false;
        _error = const CaptainApiException('Sign in again.', statusCode: 401);
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final rows = await _api.supportTickets();
      final tickets = rows.whereType<Map<String, dynamic>>().toList()
        ..sort((a, b) => _ticketTime(b).compareTo(_ticketTime(a)));
      if (mounted && revision == _loadRevision) {
        setState(() => _tickets = tickets);
      }
    } catch (error) {
      if (!mounted || revision != _loadRevision) return;
      setState(() {
        _error = error;
        if (_errorKind(error) == CaptainErrorKind.sessionExpired) _tickets = [];
      });
    } finally {
      if (mounted && revision == _loadRevision) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _raiseTicket() async {
    if (_openingForm) return;
    _openingForm = true;
    try {
      final ticket = await _openTicketForm(context, category: _category);
      if (!mounted) return;
      if (ticket != null) {
        _confirmTicket(context, ticket);
        await _load(afterSubmission: true);
      } else if (_api.enabled && _api.token == null) {
        await _load();
      }
    } finally {
      _openingForm = false;
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: _background,
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 550),
        child: Stack(
          fit: StackFit.expand,
          children: [
            const ExcludeSemantics(
              child: Image(
                image: AssetImage(
                  'assets/images/greetings/sky_blue_delivery_roadscape.png',
                ),
                fit: BoxFit.cover,
                alignment: Alignment.topCenter,
              ),
            ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x40F2F9FC), _background, Color(0xB8F2F9FC)],
                  stops: [0, .37, 1],
                ),
              ),
            ),
            SafeArea(
              bottom: widget.bottomClearance == null,
              child: BikeRefreshIndicator(
                color: _brand,
                onRefresh: _load,
                child: CustomScrollView(
                  key: const PageStorageKey('support-scroll'),
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    _section(_header(context)),
                    _section(const _WelcomeBanner()),
                    _section(_heading('Quick Help', _quickHelpCard())),
                    _section(_heading('FAQs', _faqCard())),
                    _section(
                      FilledButton.icon(
                        onPressed: _raiseTicket,
                        style: _primaryButton,
                        icon: const Icon(Icons.add_rounded),
                        label: const CaptainText('Raise a Ticket'),
                      ),
                    ),
                    _section(const _Notice()),
                    _section(_heading('My Tickets')),
                    if (_loading && _tickets.isEmpty)
                      _section(
                        const _SupportCard(
                          child: Padding(
                            padding: EdgeInsets.all(20),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                CaptainText('Loading ticket history'),
                                SizedBox(height: 10),
                                BikeLoader(color: _brand),
                              ],
                            ),
                          ),
                        ),
                      )
                    else if (_error == null && _tickets.isEmpty)
                      _section(const _EmptyTickets()),
                    if (_error != null)
                      _section(_SupportError(error: _error!, onRetry: _load)),
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      sliver: SliverList.builder(
                        itemCount: _tickets.length,
                        itemBuilder: (_, index) => _ticketCard(_tickets[index]),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: SizedBox(
                        height: 16 + (widget.bottomClearance ?? 0),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _section(Widget child) => SliverPadding(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
    sliver: SliverToBoxAdapter(child: child),
  );

  Widget _header(BuildContext context) {
    final style = IconButton.styleFrom(
      backgroundColor: const Color(0xEFFFFFFF),
      foregroundColor: _ink,
      minimumSize: const Size.square(44),
    );
    return Row(
      children: [
        if (ModalRoute.of(context)?.settings.name == '/support' &&
            Navigator.canPop(context))
          const BackButton(color: _ink),
        Expanded(
          child: Semantics(
            header: true,
            child: const CaptainText(
              'Help & Support',
              style: TextStyle(
                fontSize: 27,
                fontWeight: FontWeight.w800,
                color: _ink,
              ),
            ),
          ),
        ),
        IconButton(
          tooltip: context.tr('Notifications'),
          style: style,
          onPressed: () => Navigator.pushNamed(context, '/notifications'),
          icon: const Icon(Icons.notifications_none_rounded),
        ),
        const SizedBox(width: 8),
        IconButton(
          tooltip: context.tr('Profile'),
          style: style,
          onPressed: () => Navigator.pushNamed(context, '/profile'),
          icon: Image.asset(
            'assets/images/tabs/profile.png',
            width: 24,
            color: _ink,
          ),
        ),
      ],
    );
  }

  Widget _quickHelpCard() => _SupportCard(
    child: IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final entry in _quickHelp)
            Expanded(
              child: Semantics(
                selected: _category == entry.category,
                button: true,
                child: InkWell(
                  onTap: () => setState(() {
                    _category = _category == entry.category
                        ? null
                        : entry.category;
                    _expanded = null;
                  }),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 2,
                      vertical: 12,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 44,
                          height: 42,
                          decoration: BoxDecoration(
                            color: _category == entry.category
                                ? _brand
                                : _light,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          alignment: Alignment.center,
                          child: entry.asset == null
                              ? Icon(
                                  Icons.phonelink_setup_rounded,
                                  color: _category == entry.category
                                      ? Colors.white
                                      : _teal,
                                )
                              : Image.asset(
                                  'assets/images/tabs/${entry.asset}.png',
                                  width: 24,
                                  color: _category == entry.category
                                      ? Colors.white
                                      : _teal,
                                ),
                        ),
                        const SizedBox(height: 6),
                        CaptainText(
                          entry.title,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: _category == entry.category ? _teal : _ink,
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );

  Widget _faqCard() {
    final faqs = _category == null
        ? _faqs.take(3)
        : _faqs.where((faq) => faq.$1 == _category);
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 220);
    return _SupportCard(
      child: Column(
        children: [
          for (final (index, faq) in faqs.indexed) ...[
            if (index > 0)
              const Divider(
                height: 1,
                indent: 14,
                endIndent: 14,
                color: _light,
              ),
            Semantics(
              expanded: _expanded == faq.$2,
              child: ListTile(
                leading: const CircleAvatar(
                  radius: 15,
                  backgroundColor: _light,
                  foregroundColor: _teal,
                  child: Icon(Icons.question_mark_rounded, size: 18),
                ),
                title: CaptainText(
                  faq.$2,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: _ink,
                  ),
                ),
                trailing: AnimatedRotation(
                  turns: _expanded == faq.$2 ? .5 : 0,
                  duration: duration,
                  child: const Icon(
                    Icons.keyboard_arrow_down_rounded,
                    color: _teal,
                  ),
                ),
                onTap: () => setState(() {
                  _expanded = _expanded == faq.$2 ? null : faq.$2;
                }),
              ),
            ),
            AnimatedSize(
              duration: duration,
              alignment: Alignment.topCenter,
              curve: Curves.easeInOut,
              child: _expanded == faq.$2
                  ? Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: CaptainText(
                          faq.$3,
                          style: const TextStyle(color: _muted),
                        ),
                      ),
                    )
                  : const SizedBox(width: double.infinity),
            ),
          ],
        ],
      ),
    );
  }

  Widget _ticketCard(Map<String, dynamic> ticket) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: _SupportCard(
      child: ListTile(
        title: Text(
          '${ticket['subject']}',
          style: const TextStyle(fontWeight: FontWeight.w800, color: _ink),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SelectableText(
              '${context.tr('Ticket')} #${ticket['id']}',
              style: const TextStyle(color: _muted, fontSize: 12),
            ),
            if (_categories[ticket['category']] case final String category)
              CaptainText(category, style: const TextStyle(color: _muted)),
            Text(
              _ticketDate(context, ticket),
              style: const TextStyle(color: _muted),
            ),
            const SizedBox(height: 4),
            _TicketStatus(ticket['status']),
          ],
        ),
        trailing: const Icon(Icons.chevron_right, color: _teal),
        onTap: () => _showTicket(context, ticket),
      ),
    ),
  );
}

class _WelcomeBanner extends StatelessWidget {
  const _WelcomeBanner();

  @override
  Widget build(BuildContext context) => _SupportCard(
    child: DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFFF7FCFF), Color(0xFFA9EDFA)],
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -75,
            bottom: -112,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: _brand.withValues(alpha: .21),
                borderRadius: BorderRadius.circular(140),
              ),
              child: const SizedBox(width: 270, height: 190),
            ),
          ),
          Row(
            children: [
              Expanded(
                flex: 6,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 0, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const CaptainText(
                        'How can we help, Rider?',
                        style: TextStyle(
                          fontSize: 24,
                          height: 1.1,
                          fontWeight: FontWeight.w800,
                          color: _ink,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const CaptainText(
                        'Find answers or raise a support ticket.',
                        style: TextStyle(color: _muted),
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                flex: 4,
                child: ExcludeSemantics(
                  child: Image.asset(
                    'assets/images/support_captain.webp',
                    height: 142,
                    fit: BoxFit.contain,
                    alignment: Alignment.bottomRight,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

class _Notice extends StatelessWidget {
  const _Notice();

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: _light,
      borderRadius: BorderRadius.circular(16),
    ),
    child: const Padding(
      padding: EdgeInsets.all(12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline_rounded, color: _teal, size: 21),
          SizedBox(width: 10),
          Expanded(
            child: CaptainText(
              _notice,
              style: TextStyle(color: _ink, fontSize: 13),
            ),
          ),
        ],
      ),
    ),
  );
}

class _EmptyTickets extends StatelessWidget {
  const _EmptyTickets();

  @override
  Widget build(BuildContext context) => const _SupportCard(
    child: Padding(
      padding: EdgeInsets.all(16),
      child: Column(
        children: [
          CircleAvatar(
            radius: 26,
            backgroundColor: _light,
            foregroundColor: _teal,
            child: Icon(Icons.confirmation_number_outlined, size: 27),
          ),
          SizedBox(height: 10),
          CaptainText(
            'No Tickets Yet',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: _ink,
            ),
          ),
          SizedBox(height: 4),
          CaptainText(
            'Your support requests will appear here.',
            textAlign: TextAlign.center,
            style: TextStyle(color: _muted),
          ),
        ],
      ),
    ),
  );
}

class _SupportCard extends StatelessWidget {
  const _SupportCard({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      borderRadius: BorderRadius.all(Radius.circular(18)),
      boxShadow: [
        BoxShadow(
          color: Color(0x150084A1),
          blurRadius: 14,
          offset: Offset(0, 4),
        ),
      ],
    ),
    child: Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: child,
    ),
  );
}

Widget _heading(String title, [Widget? content]) => Column(
  crossAxisAlignment: CrossAxisAlignment.stretch,
  children: [
    Semantics(
      header: true,
      child: CaptainText(
        title,
        style: const TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w800,
          color: _ink,
        ),
      ),
    ),
    if (content != null) ...[const SizedBox(height: 8), content],
  ],
);

final _primaryButton = FilledButton.styleFrom(
  backgroundColor: _brand,
  foregroundColor: Colors.white,
  minimumSize: const Size(0, 52),
  textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
);

String _ticketTime(Map<String, dynamic> ticket) =>
    ticket['createdAt'] as String? ?? '';

String _ticketDate(BuildContext context, Map<String, dynamic> ticket) {
  final date = DateTime.tryParse(_ticketTime(ticket))?.toLocal();
  if (date == null) return context.tr('Date unavailable');
  final locale = MaterialLocalizations.of(context);
  return '${locale.formatFullDate(date)}, ${locale.formatTimeOfDay(TimeOfDay.fromDateTime(date))}';
}

class _TicketStatus extends StatelessWidget {
  const _TicketStatus(this.status);
  final Object? status;

  @override
  Widget build(BuildContext context) {
    final value = status;
    if (value is! String || value.isEmpty) {
      return const SizedBox.shrink();
    }
    final (label, color) = switch (value) {
      'open' => ('Open', const Color(0xFF175CD3)),
      'in_progress' => ('In Progress', const Color(0xFFB54708)),
      'resolved' => ('Resolved', const Color(0xFF147D43)),
      'closed' => ('Closed', _muted),
      _ => (value, _muted),
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color.withValues(alpha: .09),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        child: CaptainText(
          label,
          style: TextStyle(
            color: color,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

Future<void> _showTicket(BuildContext context, Map<String, dynamic> ticket) =>
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _heading('Ticket Details'),
              const SizedBox(height: 12),
              SelectableText('${context.tr('Ticket')} #${ticket['id']}'),
              const SizedBox(height: 6),
              Text(
                _ticketDate(context, ticket),
                style: const TextStyle(color: _muted),
              ),
              if (_categories[ticket['category']] case final String category)
                CaptainText(category, style: const TextStyle(color: _muted)),
              if (ticket['orderId'] case final String orderId)
                CaptainText('Order {id}', values: {'id': orderId}),
              const SizedBox(height: 8),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: _TicketStatus(ticket['status']),
              ),
              const SizedBox(height: 16),
              Text(
                '${ticket['subject']}',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: _ink,
                ),
              ),
              const SizedBox(height: 8),
              SelectableText('${ticket['message']}'),
            ],
          ),
        ),
      ),
    );

CaptainErrorKind _errorKind(Object error) => switch (error) {
  CaptainApiException(statusCode: 401) => CaptainErrorKind.sessionExpired,
  CaptainApiException(isNetwork: true) => CaptainErrorKind.network,
  CaptainApiException(statusCode: final code) when (code ?? 0) >= 500 =>
    CaptainErrorKind.server,
  _ => CaptainErrorKind.applicationCrash,
};

class _SupportError extends StatelessWidget {
  const _SupportError({required this.error, required this.onRetry});
  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final kind = _errorKind(error);
    return _SupportCard(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            ExcludeSemantics(child: Image.asset(kind.image, height: 76)),
            CaptainText(
              kind.title,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            CaptainText(kind.description, textAlign: TextAlign.center),
            TextButton(
              onPressed: kind == CaptainErrorKind.sessionExpired
                  ? () => Navigator.of(
                      context,
                    ).pushNamedAndRemoveUntil('/login', (_) => false)
                  : onRetry,
              child: CaptainText(
                kind == CaptainErrorKind.sessionExpired
                    ? 'Sign In'
                    : 'Try Again',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Future<bool> showSupportTicketDialog(
  BuildContext context, {
  String? orderId,
}) async {
  final ticket = await _openTicketForm(
    context,
    category: orderId == null ? null : 'orders',
    orderId: orderId,
  );
  if (ticket != null && context.mounted) _confirmTicket(context, ticket);
  return ticket != null;
}

Future<Map<String, dynamic>?> _openTicketForm(
  BuildContext context, {
  String? category,
  String? orderId,
}) => Navigator.of(context).push<Map<String, dynamic>>(
  MaterialPageRoute(
    builder: (_) => _TicketForm(category: category, orderId: orderId),
  ),
);

void _confirmTicket(BuildContext context, Map<String, dynamic> ticket) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: CaptainText(
        'Ticket submitted. Reference: {id}',
        values: {'id': '${ticket['id']}'},
      ),
    ),
  );
}

class _TicketForm extends StatefulWidget {
  const _TicketForm({this.category, this.orderId});
  final String? category;
  final String? orderId;

  @override
  State<_TicketForm> createState() => _TicketFormState();
}

class _TicketFormState extends State<_TicketForm> {
  final _key = GlobalKey<FormState>();
  final _subject = TextEditingController();
  final _message = TextEditingController();
  final _relatedOrder = TextEditingController();
  final _api = CaptainApi.instance;
  late String? _category = widget.category;
  String? _reason;
  String? _orderError;
  Object? _error;
  bool _sending = false;
  (String, String, String?, String)? _lastSubmission;
  String? _requestId;

  @override
  void dispose() {
    _subject.dispose();
    _message.dispose();
    _relatedOrder.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_sending || !_key.currentState!.validate()) return;
    if (!_api.enabled || _api.token == null) {
      setState(
        () => _error = const CaptainApiException(
          'Sign in to create a support ticket.',
          statusCode: 401,
        ),
      );
      return;
    }
    final note = _message.text.trim();
    final pinnedOrder = widget.orderId;
    final orderId =
        pinnedOrder ?? (_category == 'orders' ? _relatedOrder.text.trim() : '');
    final subject = pinnedOrder == null
        ? _subject.text.trim()
        : context.tr('Delivery issue: {id}', {'id': pinnedOrder});
    final message = _reason == null
        ? note
        : [context.tr(_reason!), if (note.isNotEmpty) note].join('\n\n');
    final submission = (subject, message, _category, orderId);
    if (_lastSubmission != submission) {
      final random = Random.secure();
      _requestId = List.generate(
        16,
        (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
      ).join();
      _lastSubmission = submission;
    }
    setState(() {
      _sending = true;
      _error = null;
      _orderError = null;
    });
    FocusScope.of(context).unfocus();
    try {
      final ticket = await _api.createSupportTicket(
        subject,
        message,
        category: _category,
        orderId: orderId.isEmpty ? null : orderId,
        requestId: _requestId,
      );
      if (mounted) Navigator.pop(context, ticket);
    } on CaptainApiException catch (error) {
      if (!mounted) return;
      setState(() {
        if (error.statusCode == 404 &&
            orderId.isNotEmpty &&
            pinnedOrder == null) {
          _orderError = 'Enter an order assigned to your account.';
        } else {
          _error = error;
        }
      });
    } catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pinnedOrder = widget.orderId;
    Widget label(String text, {bool required = true}) => Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text.rich(
        TextSpan(
          text: context.tr(text),
          style: const TextStyle(
            fontSize: 14,
            color: Color(0xFF152039),
            fontWeight: FontWeight.w800,
          ),
          children: [
            if (required)
              const TextSpan(
                text: ' *',
                style: TextStyle(color: Colors.red),
              ),
          ],
        ),
      ),
    );
    InputDecoration field(String hint, IconData icon) => InputDecoration(
      hintText: context.tr(hint),
      hintStyle: const TextStyle(fontSize: 13, color: Color(0xFF59667E)),
      prefixIcon: Icon(icon, color: const Color(0xFF00A5AE), size: 21),
      contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
      isDense: true,
      filled: true,
      fillColor: const Color(0xFFFAFDFF),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFC3CCE0)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFC3CCE0)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFF00ABB5), width: 1.5),
      ),
      counterStyle: const TextStyle(fontSize: 11, color: Color(0xFF52617C)),
    );
    String? mandatory(String? value) => value == null || value.trim().isEmpty
        ? context.tr('This field is required')
        : null;
    return PopScope(
      canPop: !_sending,
      child: Scaffold(
        backgroundColor: const Color(0xFFDDF8FC),
        appBar: AppBar(
          backgroundColor: const Color(0xFFDDF8FC),
          surfaceTintColor: Colors.transparent,
          leading: Padding(
            padding: const EdgeInsets.all(8),
            child: IconButton.filled(
              style: IconButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: const Color(0xFF008F9A),
                padding: EdgeInsets.zero,
              ),
              onPressed: _sending ? null : () => Navigator.pop(context),
              icon: const Icon(Icons.arrow_back, size: 21),
            ),
          ),
          title: CaptainText(
            pinnedOrder == null ? 'Raise a Ticket' : 'Report an issue',
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: Color(0xFF111B30),
            ),
          ),
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 550),
              child: Form(
                key: _key,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                child: ListView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.only(bottom: 6),
                  children: [
                    const ExcludeSemantics(
                      child: SizedBox(
                        height: 130,
                        child: Image(
                          image: AssetImage('assets/images/ticket_rider.png'),
                          fit: BoxFit.contain,
                          alignment: Alignment.bottomCenter,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.fromLTRB(14, 16, 14, 20),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(26),
                        gradient: const LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0xFFFBFEFF), Color(0xFFF4FCFF)],
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              const CircleAvatar(
                                radius: 23,
                                backgroundColor: Color(0xFFD2F7FA),
                                child: Icon(
                                  Icons.confirmation_number_outlined,
                                  color: Color(0xFF009DA7),
                                  size: 29,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    CaptainText(
                                      pinnedOrder == null
                                          ? 'Raise a Ticket'
                                          : 'Report an issue',
                                      style: const TextStyle(
                                        fontSize: 20,
                                        fontWeight: FontWeight.w800,
                                        color: Color(0xFF152039),
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    const CaptainText(
                                      'Tell us about the issue you’re facing.',
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: Color(0xFF52617C),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 20),
                          if (pinnedOrder == null) ...[
                            label('Issue Category'),
                            DropdownButtonFormField<String>(
                              initialValue: _category,
                              isExpanded: true,
                              validator: mandatory,
                              decoration: field(
                                'Select issue category',
                                Icons.grid_view_rounded,
                              ),
                              icon: const Icon(
                                Icons.keyboard_arrow_down,
                                color: Color(0xFF152039),
                              ),
                              items: [
                                for (final entry in _categories.entries)
                                  DropdownMenuItem(
                                    value: entry.key,
                                    child: CaptainText(entry.value),
                                  ),
                              ],
                              onChanged: _sending
                                  ? null
                                  : (value) => setState(() {
                                      _category = value;
                                      _orderError = null;
                                    }),
                            ),
                            if (_category == 'orders') ...[
                              const SizedBox(height: 14),
                              TextFormField(
                                enabled: !_sending,
                                controller: _relatedOrder,
                                validator: (value) => FieldValidation.text(
                                  value,
                                  'order ID',
                                  max: 100,
                                  optional: true,
                                ),
                                maxLength: 100,
                                onChanged: (_) {
                                  if (_orderError != null) {
                                    setState(() => _orderError = null);
                                  }
                                },
                                decoration: InputDecoration(
                                  labelText: context.tr(
                                    'Related order ID (optional)',
                                  ),
                                  errorText: _orderError == null
                                      ? null
                                      : context.tr(_orderError!),
                                ),
                              ),
                            ],
                            const SizedBox(height: 14),
                            label('Subject'),
                            TextFormField(
                              enabled: !_sending,
                              controller: _subject,
                              validator: mandatory,
                              maxLength: 120,
                              decoration: field(
                                'Enter a short subject',
                                Icons.edit_outlined,
                              ),
                            ),
                          ] else ...[
                            CaptainText(
                              'Order {id}',
                              values: {'id': pinnedOrder},
                            ),
                            const SizedBox(height: 12),
                            DropdownButtonFormField<String>(
                              isExpanded: true,
                              validator: mandatory,
                              decoration: InputDecoration(
                                labelText: context.tr('Issue'),
                              ),
                              items: const [
                                DropdownMenuItem(
                                  value: 'Pickup location closed',
                                  child: CaptainText('Pickup location closed'),
                                ),
                                DropdownMenuItem(
                                  value: 'Customer unreachable',
                                  child: CaptainText('Customer unreachable'),
                                ),
                                DropdownMenuItem(
                                  value: 'Other delivery issue',
                                  child: CaptainText('Other delivery issue'),
                                ),
                              ],
                              onChanged: _sending
                                  ? null
                                  : (value) => setState(() => _reason = value),
                            ),
                          ],
                          const SizedBox(height: 14),
                          label(
                            pinnedOrder == null
                                ? 'Describe the Issue'
                                : 'Additional details (optional)',
                            required: pinnedOrder == null,
                          ),
                          TextFormField(
                            enabled: !_sending,
                            controller: _message,
                            validator: (value) => FieldValidation.text(
                              value,
                              'issue details',
                              max: pinnedOrder == null ? 2000 : 1900,
                              optional: pinnedOrder != null,
                            ),
                            maxLength: pinnedOrder == null ? 2000 : 1900,
                            minLines: 4,
                            maxLines: 8,
                            decoration:
                                field(
                                  'Provide a detailed description of the issue...',
                                  Icons.article_outlined,
                                ).copyWith(
                                  prefixIconConstraints: const BoxConstraints(
                                    minWidth: 44,
                                    minHeight: 30,
                                  ),
                                ),
                          ),
                          if (_error != null)
                            if (_api.enabled &&
                                _errorKind(_error!) !=
                                    CaptainErrorKind.applicationCrash)
                              _SupportError(error: _error!, onRetry: _submit)
                            else
                              Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: Text(
                                  _error is CaptainApiException
                                      ? '$_error'
                                      : context.tr('Something went wrong'),
                                  style: TextStyle(
                                    color: Theme.of(context).colorScheme.error,
                                  ),
                                ),
                              ),
                          const SizedBox(height: 12),
                          DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(26),
                              gradient: const LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [Color(0xFF00C3C9), Color(0xFF008D94)],
                              ),
                            ),
                            child: FilledButton(
                              onPressed: _sending ? null : _submit,
                              style: FilledButton.styleFrom(
                                backgroundColor: Colors.transparent,
                                shadowColor: Colors.transparent,
                                foregroundColor: Colors.white,
                                minimumSize: const Size.fromHeight(46),
                                textStyle: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              child: _sending
                                  ? const SizedBox.square(
                                      dimension: 22,
                                      child: BikeLoader(
                                        semanticsLabel: 'Submitting ticket',
                                      ),
                                    )
                                  : const Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Icon(Icons.send_rounded, size: 22),
                                        SizedBox(width: 10),
                                        CaptainText('Submit Ticket'),
                                      ],
                                    ),
                            ),
                          ),
                          const SizedBox(height: 11),
                          OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFF00A1A9),
                              minimumSize: const Size.fromHeight(43),
                              side: const BorderSide(
                                color: Color(0xFF00B7BF),
                                width: 1.3,
                              ),
                              textStyle: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            onPressed: _sending
                                ? null
                                : () => Navigator.pop(context),
                            child: const CaptainText('Cancel'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
