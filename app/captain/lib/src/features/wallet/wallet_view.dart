import 'package:captain/src/core/widgets/bike_loader.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/captain_api.dart';
import '../../core/captain_locale.dart';
import '../errors/error_screen.dart';

const _brand = Color(0xFF05A5C9);
const _teal = Color(0xFF008BA5);
const _background = Color(0xFFF2F9FC);
const _ink = Color(0xFF101828);
const _muted = Color(0xFF667085);
const _light = Color(0xFFE5F6FA);
const _credit = Color(0xFF16A34A);
const _debit = Color(0xFFDC2626);

class WalletView extends StatefulWidget {
  const WalletView({super.key, required this.bottomClearance});

  final double bottomClearance;

  @override
  State<WalletView> createState() => _WalletViewState();
}

class _WalletViewState extends State<WalletView> {
  final _api = CaptainApi.instance;
  final _expanded = <String>{};
  final _pages = <String, _HistoryPage>{};
  Map<String, dynamic>? _wallet;
  Object? _error;
  bool _refreshing = false;
  bool _hasOpenedMonth = false;
  bool _earningsOnly = false;

  bool get _historySupported => _wallet?['months'] is List;
  List<Map<String, dynamic>> get _months =>
      (_wallet?['months'] as List? ?? []).cast<Map<String, dynamic>>();

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    if (_refreshing || !_api.enabled) return;
    setState(() {
      _refreshing = true;
      _error = null;
    });
    try {
      final wallet = await _api.wallet();
      if (!mounted) return;
      setState(() {
        _wallet = wallet;
        final months = _months.map((month) => month['month'] as String);
        _expanded.retainAll(months);
        if (!_hasOpenedMonth && months.isNotEmpty) {
          _hasOpenedMonth = true;
          _expanded.add(months.first);
        }
        _pages.removeWhere((month, _) => !_expanded.contains(month));
      });
      await Future.wait(
        _expanded.map((month) => _loadMonth(month, reset: true)),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error;
        if (_expired(error)) {
          _wallet = null;
          _pages.clear();
        }
      });
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  Future<void> _loadMonth(String month, {bool reset = false}) async {
    final previous = _pages[month];
    if (!reset && previous?.loading == true) return;
    final page = _HistoryPage(
      items: previous?.items ?? const [],
      cursor: reset ? null : previous?.cursor,
    );
    setState(() => _pages[month] = page);
    try {
      final result = await _api.walletTransactions(month, after: page.cursor);
      if (!mounted || _pages[month] != page) return;
      setState(() {
        page.items = [
          ...{
            if (!reset)
              for (final item in page.items) item['id']: item,
            for (final item
                in (result['items'] as List).cast<Map<String, dynamic>>())
              item['id']: item,
          }.values,
        ];
        page.cursor = result['nextCursor'] as String?;
      });
    } catch (error) {
      if (!mounted || _pages[month] != page) return;
      setState(() {
        if (_expired(error)) {
          _error = error;
          _wallet = null;
          _pages.clear();
        } else {
          page.error = error;
          page.retryFromStart = reset;
        }
      });
    } finally {
      if (mounted && _pages[month] == page) {
        setState(() => page.loading = false);
      }
    }
  }

  bool _expired(Object error) =>
      error is CaptainApiException && error.statusCode == 401;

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
                  colors: [Color(0x40F2F9FC), _background, Color(0xDDF2F9FC)],
                  stops: [0, .32, 1],
                ),
              ),
            ),
            SafeArea(
              bottom: false,
              child: BikeRefreshIndicator(
                color: _brand,
                onRefresh: _refresh,
                child: CustomScrollView(
                  key: const PageStorageKey('wallet-scroll'),
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    _section(_header(context)),
                    if (_wallet == null && _refreshing && _error == null)
                      _section(const _WalletSkeleton())
                    else if (_wallet == null && _error != null)
                      _section(_errorCard(_error!))
                    else ...[
                      _section(_balanceCard(context)),
                      _section(_todayEarnings()),
                      _section(_withdrawAction()),
                      _section(_historyHeader(context)),
                      if (_error != null) _section(_errorCard(_error!)),
                      if (_months.isEmpty)
                        _section(
                          _historySupported
                              ? _emptyHistory()
                              : const _WalletCard(
                                  child: Padding(
                                    padding: EdgeInsets.all(16),
                                    child: CaptainText(
                                      'Transaction history is unavailable.',
                                    ),
                                  ),
                                ),
                        )
                      else
                        SliverPadding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          sliver: SliverList.builder(
                            itemCount: _months.length,
                            itemBuilder: (context, index) =>
                                _monthCard(context, _months[index]),
                          ),
                        ),
                    ],
                    SliverToBoxAdapter(
                      child: SizedBox(height: widget.bottomClearance + 16),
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
    padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
    sliver: SliverToBoxAdapter(child: child),
  );

  Widget _header(BuildContext context) {
    final actionStyle = IconButton.styleFrom(
      backgroundColor: const Color(0xEFFFFFFF),
      foregroundColor: _ink,
      minimumSize: const Size.square(44),
    );
    return Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: const CaptainText(
              'Wallet & Payout',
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
          style: actionStyle,
          onPressed: () => Navigator.of(context).pushNamed('/notifications'),
          icon: const Icon(Icons.notifications_none_rounded),
        ),
        const SizedBox(width: 8),
        IconButton(
          tooltip: context.tr('Profile'),
          style: actionStyle,
          onPressed: () => Navigator.of(context).pushNamed('/profile'),
          icon: Image.asset(
            'assets/images/tabs/profile.png',
            width: 24,
            color: _ink,
          ),
        ),
      ],
    );
  }

  Widget _balanceCard(BuildContext context) {
    final balance =
        _wallet?['balancePaise'] as int? ??
        ((_wallet?['balance'] as num?) == null
            ? null
            : ((_wallet!['balance'] as num) * 100).round());
    final earned = _wallet?['totalEarnedPaise'] as int?;
    return _WalletCard(
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF00C5CF), Color(0xFF0093A5)],
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 18, 0, 0),
          child: Row(
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const CircleAvatar(
                        radius: 23,
                        backgroundColor: Color(0xFFF0FDFF),
                        child: Icon(
                          Icons.account_balance_wallet_outlined,
                          color: Color(0xFF00A4B4),
                          size: 26,
                        ),
                      ),
                      const SizedBox(height: 10),
                      const CaptainText(
                        'Wallet Balance',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        balance == null ? '—' : _money(balance),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 36,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (earned != null)
                        Text(
                          '${context.tr('Total Earned')} · ${_money(earned)}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              Flexible(
                child: Align(
                  alignment: Alignment.bottomRight,
                  heightFactor: 1,
                  child: ExcludeSemantics(
                    child: const Icon(
                      Icons.account_balance_wallet_outlined,
                      size: 110,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _todayEarnings() {
    final amount = _wallet?['todayEarnedPaise'] as int?;
    return _WalletCard(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
        leading: const _IconBadge(Icons.today_outlined),
        title: const CaptainText(
          "Today's Earnings",
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        subtitle: const CaptainText('Today (IST)'),
        trailing: Text(
          amount == null ? '—' : _money(amount),
          style: const TextStyle(
            color: _teal,
            fontSize: 20,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }

  Widget _withdrawAction() {
    final payouts = (_wallet?['payouts'] as List? ?? []);
    return _WalletCard(
      child: Column(
        children: [
          ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 18,
              vertical: 4,
            ),
            leading: const _IconBadge(Icons.payments_outlined),
            title: const CaptainText(
              'Withdraw',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
            subtitle: const CaptainText(
              'Weekly withdrawal requests open every Saturday (IST)',
              style: TextStyle(color: _muted),
            ),
            trailing: const Icon(Icons.chevron_right, color: _teal),
            onTap: _showWithdrawal,
          ),
          const Divider(height: 1),
          Container(
            margin: const EdgeInsets.fromLTRB(16, 12, 16, 13),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFFE8F8FA), Color(0xFFDEF5F9)],
              ),
            ),
            child: Row(
              children: [
                const Expanded(flex: 2, child: _WithdrawalIllustration()),
                const SizedBox(width: 12),
                Expanded(
                  flex: 5,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const CaptainText(
                        'Withdrawal Summary',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                          color: Color(0xFF101018),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.only(left: 18),
                        decoration: const BoxDecoration(
                          border: Border(
                            left: BorderSide(color: Color(0xFFB8D4DE)),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Available: ${_money(_wallet?['withdrawablePaise'] as int? ?? 0)}',
                              style: const TextStyle(
                                color: Color(0xFF29354D),
                                fontSize: 15,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              'Requests: ${payouts.length}',
                              style: const TextStyle(
                                color: Color(0xFF29354D),
                                fontSize: 15,
                              ),
                            ),
                            if (payouts.isNotEmpty)
                              Text(
                                'Latest: ${_money((payouts.first as Map)['amountPaise'] as int)} · ${(payouts.first as Map)['status']}',
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showWithdrawal() async {
    final bank = _wallet?['bankAccount'] as Map?;
    final holder = TextEditingController(
      text: bank?['accountHolderName'] as String? ?? '',
    );
    final number = TextEditingController(
      text: bank?['accountNumber'] as String? ?? '',
    );
    final ifsc = TextEditingController(
      text: bank?['ifscCode'] as String? ?? '',
    );
    final form = GlobalKey<FormState>();
    var saving = false;
    String? error;
    final route = ModalBottomSheetRoute<void>(
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheet) => StatefulBuilder(
        builder: (sheet, update) => Padding(
          padding: EdgeInsets.fromLTRB(
            22,
            22,
            22,
            MediaQuery.viewInsetsOf(sheet).bottom + 22,
          ),
          child: SingleChildScrollView(
            child: Form(
              key: form,
              autovalidateMode: AutovalidateMode.onUserInteraction,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const CaptainText(
                    'Withdraw Earnings',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 16),
                  _WithdrawalBalance(
                    amount: _wallet?['withdrawablePaise'] as int? ?? 0,
                  ),
                  TextFormField(
                    controller: holder,
                    enabled: !saving,
                    maxLength: 120,
                    decoration: const InputDecoration(
                      labelText: 'Account holder name',
                    ),
                    validator: (v) => (v?.trim().length ?? 0) >= 2
                        ? null
                        : 'Enter the account holder name',
                  ),
                  TextFormField(
                    controller: number,
                    enabled: !saving,
                    maxLength: 18,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(
                      labelText: 'Account number',
                    ),
                    validator: (v) => RegExp(r'^\d{9,18}$').hasMatch(v ?? '')
                        ? null
                        : 'Enter a valid 9–18 digit account number',
                  ),
                  TextFormField(
                    controller: ifsc,
                    enabled: !saving,
                    maxLength: 11,
                    textCapitalization: TextCapitalization.characters,
                    decoration: const InputDecoration(labelText: 'IFSC code'),
                    validator: (v) =>
                        RegExp(
                          r'^[A-Z]{4}0[A-Z0-9]{6}$',
                        ).hasMatch(v?.trim().toUpperCase() ?? '')
                        ? null
                        : 'Enter a valid IFSC code',
                  ),
                  const CaptainText(
                    'Withdrawal requests open every Saturday (IST).',
                  ),
                  if (error != null)
                    Text(error!, style: const TextStyle(color: Colors.red)),
                  FilledButton(
                    onPressed: saving
                        ? null
                        : () async {
                            if (!form.currentState!.validate()) return;
                            update(() {
                              saving = true;
                              error = null;
                            });
                            try {
                              await _api.saveBankAccount(
                                holder.text,
                                number.text,
                                ifsc.text,
                              );
                              if (_wallet?['withdrawalDay'] == true &&
                                  (_wallet?['withdrawablePaise'] as int? ?? 0) >
                                      0) {
                                await _api.requestWithdrawal();
                              }
                              if (!sheet.mounted) return;
                              Navigator.of(sheet).pop();
                              await _refresh();
                            } catch (e) {
                              if (sheet.mounted) {
                                update(() {
                                  saving = false;
                                  error = e.toString();
                                });
                              }
                            }
                          },
                    child: CaptainText(
                      saving
                          ? 'Saving…'
                          : _wallet?['withdrawalDay'] == true &&
                                (_wallet?['withdrawablePaise'] as int? ?? 0) > 0
                          ? 'Request withdrawal'
                          : 'Save bank account',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await Navigator.of(context).push(route);
    await route.completed;
    holder.dispose();
    number.dispose();
    ifsc.dispose();
  }

  Widget _historyHeader(BuildContext context) => Wrap(
    alignment: WrapAlignment.spaceBetween,
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: 12,
    children: [
      Semantics(
        header: true,
        child: const CaptainText(
          'Transaction History',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: _ink,
          ),
        ),
      ),
      if (_historySupported && _months.isNotEmpty)
        PopupMenuButton<bool>(
          tooltip: context.tr('Filter transactions'),
          initialValue: _earningsOnly,
          onSelected: (value) => setState(() => _earningsOnly = value),
          itemBuilder: (_) => const [
            PopupMenuItem(value: false, child: CaptainText('All Transactions')),
            PopupMenuItem(value: true, child: CaptainText('Delivery Earnings')),
          ],
          child: Chip(
            backgroundColor: Colors.white,
            label: CaptainText(
              _earningsOnly ? 'Delivery Earnings' : 'All Transactions',
            ),
            avatar: const Icon(
              Icons.keyboard_arrow_down,
              size: 18,
              color: _teal,
            ),
          ),
        ),
    ],
  );

  Widget _monthCard(BuildContext context, Map<String, dynamic> summary) {
    final month = summary['month'] as String;
    final date = DateTime.tryParse('$month-01');
    final title = date == null
        ? context.tr('Date unavailable')
        : MaterialLocalizations.of(context).formatMonthYear(date);
    final page = _pages[month];
    final open = _expanded.contains(month);
    final total = summary['earnedPaise'] as int;
    return Padding(
      key: ValueKey(month),
      padding: const EdgeInsets.only(top: 8, bottom: 6),
      child: _WalletCard(
        child: Column(
          children: [
            Material(
              color: _light,
              child: ListTile(
                leading: const Icon(
                  Icons.calendar_today_outlined,
                  color: _teal,
                  size: 20,
                ),
                title: Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: _ink,
                  ),
                ),
                subtitle: Text(
                  '${context.tr('Monthly Total')} · ${_signedMoney(total)}',
                  style: TextStyle(
                    color: total < 0 ? _debit : _credit,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                trailing: AnimatedRotation(
                  turns: open ? .5 : 0,
                  duration: _duration(context),
                  child: const Icon(Icons.keyboard_arrow_down, color: _teal),
                ),
                onTap: () {
                  setState(() {
                    open ? _expanded.remove(month) : _expanded.add(month);
                  });
                  if (!open && page == null) _loadMonth(month);
                },
              ),
            ),
            AnimatedSize(
              duration: _duration(context),
              alignment: Alignment.topCenter,
              curve: Curves.easeInOut,
              child: !open
                  ? const SizedBox(width: double.infinity)
                  : Column(
                      children: [
                        for (final item
                            in page?.items ?? const <Map<String, dynamic>>[])
                          if (!_earningsOnly ||
                              item['type'] == 'delivery_earnings')
                            _transactionTile(context, item),
                        if (page?.loading == true)
                          if (page!.items.isEmpty)
                            const _SkeletonBlock(height: 56)
                          else
                            const BikeLoader(color: _brand),
                        if (page?.error != null)
                          _errorCard(
                            page!.error!,
                            retry: () =>
                                _loadMonth(month, reset: page.retryFromStart),
                          )
                        else if (page?.loading == false && page?.cursor != null)
                          TextButton(
                            onPressed: () => _loadMonth(month),
                            child: const CaptainText('Load more transactions'),
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _transactionTile(BuildContext context, Map<String, dynamic> item) {
    final amount = item['amountPaise'] as int;
    return Column(
      children: [
        ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 3,
          ),
          leading: const _IconBadge(Icons.inventory_2_outlined),
          title: const CaptainText(
            'Delivery Earnings',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          subtitle: Text(
            '${item['orderId']}',
            style: const TextStyle(color: _muted),
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    _signedMoney(amount),
                    style: TextStyle(
                      color: amount < 0 ? _debit : _credit,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    _dateTime(context, item['postedAt'] as String?),
                    style: const TextStyle(color: _muted, fontSize: 11),
                  ),
                ],
              ),
              const Icon(Icons.chevron_right, color: _teal, size: 18),
            ],
          ),
          onTap: () => _showDetails(context, item),
        ),
        const Divider(height: 1, indent: 60, endIndent: 12, color: _light),
      ],
    );
  }

  Future<void> _showDetails(BuildContext context, Map<String, dynamic> item) {
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    return showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheet) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const CaptainText(
                'Transaction Details',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 12),
              const CaptainText('Delivery Earnings'),
              Text(
                _signedMoney(item['amountPaise'] as int),
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                ),
              ),
              _detail('Status', sheet.tr('Posted')),
              if ((item['incentivePaise'] as num? ?? 0) > 0)
                _detail(
                  'Includes incentive',
                  _signedMoney(item['incentivePaise'] as int),
                ),
              _detail(
                'Date and time',
                _dateTime(sheet, item['postedAt'] as String?, full: true),
              ),
              _detail('Transaction ID', item['id'] as String),
              _detail('Order ID', item['orderId'] as String),
              OutlinedButton.icon(
                onPressed: () async {
                  await Clipboard.setData(
                    ClipboardData(text: item['id'] as String),
                  );
                  if (messenger.mounted) {
                    messenger.showSnackBar(
                      const SnackBar(
                        content: CaptainText('Transaction ID copied'),
                      ),
                    );
                  }
                },
                icon: const Icon(Icons.copy_outlined),
                label: const CaptainText('Copy Transaction ID'),
              ),
              TextButton(
                onPressed: () {
                  Navigator.of(sheet).pop();
                  navigator.pushNamed('/support');
                },
                child: const CaptainText('Contact Support'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _detail(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: CaptainText(label, style: const TextStyle(color: _muted)),
        ),
        Expanded(child: Text(value, textAlign: TextAlign.end)),
      ],
    ),
  );

  Widget _emptyHistory() => _WalletCard(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          const ExcludeSemantics(
            child: Icon(
              Icons.account_balance_wallet_outlined,
              size: 100,
              color: _teal,
            ),
          ),
          const CaptainText(
            'No Transactions Yet',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
          ),
          const SizedBox(height: 6),
          const CaptainText(
            'Your delivery earnings and withdrawal history will appear here.',
            textAlign: TextAlign.center,
            style: TextStyle(color: _muted),
          ),
        ],
      ),
    ),
  );

  Widget _errorCard(Object error, {VoidCallback? retry}) {
    final kind = switch (error) {
      CaptainApiException(statusCode: 401) => CaptainErrorKind.sessionExpired,
      CaptainApiException(isNetwork: true) => CaptainErrorKind.network,
      CaptainApiException(statusCode: final code) when (code ?? 0) >= 500 =>
        CaptainErrorKind.server,
      _ => CaptainErrorKind.applicationCrash,
    };
    return _WalletCard(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            ExcludeSemantics(child: Image.asset(kind.image, height: 100)),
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
                  : retry ?? _refresh,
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

class _WithdrawalIllustration extends StatelessWidget {
  const _WithdrawalIllustration();

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      height: 80,
      child: FittedBox(
        child: SizedBox(
          width: 96,
          height: 80,
          child: Stack(
            children: [
              Positioned(
                left: 6,
                top: 2,
                child: Container(
                  width: 73,
                  height: 73,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFFF5FDFF), Color(0xFFB7E8FA)],
                    ),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x1900A2BC),
                        blurRadius: 5,
                        offset: Offset(0, 3),
                      ),
                    ],
                  ),
                ),
              ),
              const Positioned(
                right: 2,
                top: 11,
                width: 57,
                height: 57,
                child: CustomPaint(painter: _CoinsPainter()),
              ),
              Positioned(
                left: 20,
                top: 32,
                child: Container(
                  width: 49,
                  height: 34,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(7),
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF00B6C4), Color(0xFF007E91)],
                    ),
                    border: Border.all(color: const Color(0xFF54DEEB)),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x44006983),
                        blurRadius: 5,
                        offset: Offset(0, 4),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                left: 53,
                top: 42,
                child: Container(
                  width: 20,
                  height: 13,
                  decoration: BoxDecoration(
                    color: const Color(0xFF0095A6),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  alignment: Alignment.centerLeft,
                  padding: const EdgeInsets.only(left: 4),
                  child: const Icon(
                    Icons.circle,
                    color: Color(0xFFCBFBFF),
                    size: 6,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _WithdrawalBalance extends StatelessWidget {
  const _WithdrawalBalance({required this.amount});
  final int amount;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(17),
      gradient: const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFEAF3FB), Color(0xFFE0F8FA)],
      ),
    ),
    child: LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 340;
        return Row(
          children: [
            if (!compact) ...[
              Container(
                width: 49,
                height: 49,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: [Colors.white, Color(0xFFBCE8FF)],
                  ),
                ),
                child: const CustomPaint(painter: _CoinsPainter()),
              ),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const CaptainText(
                    'Available Balance',
                    style: TextStyle(
                      color: Color(0xFF25304F),
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    _money(amount),
                    style: const TextStyle(
                      color: Color(0xFF008C9B),
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              width: 1,
              height: 36,
              margin: const EdgeInsets.symmetric(horizontal: 12),
              color: const Color(0xFFBDDAE7),
            ),
            if (!compact) ...[
              Container(
                width: 49,
                height: 49,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xFFF4FCFF),
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFFD4EEF9)),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x1100A4B4),
                      blurRadius: 4,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
                child: RichText(
                  text: const TextSpan(
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                    children: [
                      TextSpan(
                        text: 'G',
                        style: TextStyle(
                          color: Color(0xFF4285F4),
                          fontWeight: FontWeight.w900,
                          fontSize: 19,
                        ),
                      ),
                      TextSpan(
                        text: 'Pay',
                        style: TextStyle(color: Color(0xFF303848)),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
            ],
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CaptainText(
                    'Payout via',
                    style: TextStyle(color: Color(0xFF25304F), fontSize: 12),
                  ),
                  SizedBox(height: 3),
                  CaptainText(
                    'Bank account',
                    style: TextStyle(
                      color: Color(0xFF25304F),
                      fontWeight: FontWeight.w500,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    ),
  );
}

class _CoinsPainter extends CustomPainter {
  const _CoinsPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 49;
    canvas.save();
    canvas.scale(scale);
    void stack(double x, double y, int count) {
      for (var i = 0; i < count; i++) {
        final top = y - i * 4;
        final rect = Rect.fromLTWH(x, top, 17, 7);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x, top + 2, 17, 5),
            const Radius.circular(2),
          ),
          Paint()
            ..shader = const LinearGradient(
              colors: [Color(0xFFE6A000), Color(0xFFFFDD28), Color(0xFFCC8C00)],
            ).createShader(rect),
        );
        canvas.drawOval(rect, Paint()..color = const Color(0xFFFFD525));
        canvas.drawOval(
          rect.deflate(2),
          Paint()
            ..color = const Color(0xFFFFE66B)
            ..style = PaintingStyle.stroke
            ..strokeWidth = .7,
        );
      }
    }

    stack(22, 31, 5);
    stack(8, 35, 3);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _CoinsPainter oldDelegate) => false;
}

class _HistoryPage {
  _HistoryPage({required this.items, this.cursor});

  List<Map<String, dynamic>> items;
  String? cursor;
  Object? error;
  bool retryFromStart = false;
  bool loading = true;
}

class _WalletCard extends StatelessWidget {
  const _WalletCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      borderRadius: BorderRadius.all(Radius.circular(22)),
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
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: child,
    ),
  );
}

class _IconBadge extends StatelessWidget {
  const _IconBadge(this.icon);

  final IconData icon;

  @override
  Widget build(BuildContext context) => CircleAvatar(
    radius: 19,
    backgroundColor: _light,
    foregroundColor: _teal,
    child: Icon(icon, size: 21),
  );
}

class _WalletSkeleton extends StatelessWidget {
  const _WalletSkeleton();

  @override
  Widget build(BuildContext context) => Semantics(
    label: context.tr('Loading wallet'),
    child: const Column(
      children: [
        ExcludeSemantics(child: BikeLoader()),
        _SkeletonBlock(height: 178),
        _SkeletonBlock(height: 64),
        _SkeletonBlock(height: 56),
        _SkeletonBlock(height: 50),
      ],
    ),
  );
}

class _SkeletonBlock extends StatelessWidget {
  const _SkeletonBlock({required this.height});

  final double height;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    height: height,
    margin: const EdgeInsets.only(bottom: 10),
    decoration: BoxDecoration(
      color: _light,
      borderRadius: BorderRadius.circular(16),
    ),
  );
}

Duration _duration(BuildContext context) =>
    MediaQuery.disableAnimationsOf(context)
    ? Duration.zero
    : const Duration(milliseconds: 220);

String _money(int paise) {
  final absolute = paise.abs();
  final digits = (absolute ~/ 100).toString();
  final grouped = digits.replaceAllMapped(
    RegExp(r'\B(?=(?:\d{2})*\d{3}$)'),
    (_) => ',',
  );
  final fraction = (absolute % 100).toString().padLeft(2, '0');
  return '${paise < 0 ? '−' : ''}₹$grouped.$fraction';
}

String _signedMoney(int paise) =>
    paise < 0 ? '− ${_money(-paise)}' : '+ ${_money(paise)}';

String _dateTime(BuildContext context, String? timestamp, {bool full = false}) {
  final posted = DateTime.tryParse(timestamp ?? '')?.toUtc();
  if (posted == null) return context.tr('Date unavailable');
  final indiaTime = posted.add(const Duration(hours: 5, minutes: 30));
  final locale = MaterialLocalizations.of(context);
  final date = full
      ? locale.formatMediumDate(indiaTime)
      : locale.formatShortMonthDay(indiaTime);
  final time = locale.formatTimeOfDay(TimeOfDay.fromDateTime(indiaTime));
  return '$date, $time${full ? ' IST' : ''}';
}
