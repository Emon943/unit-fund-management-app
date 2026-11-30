import 'package:flutter/material.dart';
import 'investor_login_widget.dart';
import 'api_service.dart';

enum DashPage { dashboard, subscription, surrender }

class DashboardWidget extends StatefulWidget {
  final String token;
  final Map<String, dynamic> user;

  const DashboardWidget({
    super.key,
    required this.token,
    required this.user,
  });

  @override
  State<DashboardWidget> createState() => _DashboardWidgetState();
}

class _DashboardWidgetState extends State<DashboardWidget> {
  DashPage _page = DashPage.dashboard;

  static const double _wideBreakpoint = 900;
  static const double _sidebarWidth = 260;

  String _s(String key) => (widget.user[key] ?? '-').toString();

  String get _title {
    switch (_page) {
      case DashPage.dashboard:
        return 'Dashboard';
      case DashPage.subscription:
        return 'Subscription Report';
      case DashPage.surrender:
        return 'Surrender Report';
    }
  }

  void _select(DashPage page, {bool closeDrawer = false}) {
    setState(() => _page = page);
    if (closeDrawer) Navigator.of(context).pop();
  }

  void _logout() {
    ApiService.instance.clearSession();
    loggedInUser.value = null;
    passwordController.clear();
    errorMessage.value = null;

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => LoginWidget()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.of(context).size.width >= _wideBreakpoint;

    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(
        title: Text(_title),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
        actions: [
          Center(
            child: Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Text(_s('name')),
            ),
          ),
          IconButton(
            tooltip: 'Logout',
            icon: const Icon(Icons.logout),
            onPressed: _logout,
          ),
        ],
      ),
      // Small screens: sidebar becomes a drawer.
      drawer: isWide
          ? null
          : Drawer(child: _Sidebar(page: _page, onSelect: (p) => _select(p, closeDrawer: true))),
      body: Row(
        children: [
          // LEFT SIDE
          if (isWide)
            SizedBox(
              width: _sidebarWidth,
              child: _Sidebar(page: _page, onSelect: _select),
            ),

          // RIGHT SIDE
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: _buildContent(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContent() {
    switch (_page) {
      case DashPage.dashboard:
        return Wrap(
          spacing: 24,
          runSpacing: 24,
          crossAxisAlignment: WrapCrossAlignment.start,
          children: [
            _InvestorInfoCard(
              rows: [
                _InfoRow('Investor ID', _s('registration_no')),
                _InfoRow('Name', _s('name')),
                _InfoRow('Bank Name', _s('bank_name')),
                _InfoRow('Bank A/C', _s('account_no')),
              ],
            ),
            _FundRateCard(
              regNo: _s('registration_no'),
              token: widget.token,
            ),
          ],
        );
      case DashPage.subscription:
      // TODO: call your subscription report API
        return const _ReportPlaceholder(title: 'Subscription Report');
      case DashPage.surrender:
        return const _SurrenderReportView(key: ValueKey('sur'));
    }
  }
}

// ---------------------------------------------------------------------------
// LEFT SIDE: navigation menu
// ---------------------------------------------------------------------------
class _Sidebar extends StatelessWidget {
  final DashPage page;
  final ValueChanged<DashPage> onSelect;

  const _Sidebar({required this.page, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    final reportOpen =
        page == DashPage.subscription || page == DashPage.surrender;

    return Material(
      color: Colors.white,
      elevation: 2,
      child: ListView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: [
          ListTile(
            leading: const Icon(Icons.home_outlined),
            title: const Text('Dashboard'),
            selected: page == DashPage.dashboard,
            selectedTileColor: Colors.blue.shade50,
            onTap: () => onSelect(DashPage.dashboard),
          ),
          ExpansionTile(
            key: PageStorageKey('report_menu_$reportOpen'),
            initiallyExpanded: reportOpen,
            leading: const Icon(Icons.info_outline),
            title: const Text('Investor Report'),
            children: [
              ListTile(
                contentPadding: const EdgeInsets.only(left: 72, right: 16),
                title: const Text('Subscription Report'),
                selected: page == DashPage.subscription,
                selectedTileColor: Colors.blue.shade50,
                onTap: () => onSelect(DashPage.subscription),
              ),
              ListTile(
                contentPadding: const EdgeInsets.only(left: 72, right: 16),
                title: const Text('Surrender Report'),
                selected: page == DashPage.surrender,
                selectedTileColor: Colors.blue.shade50,
                onTap: () => onSelect(DashPage.surrender),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// RIGHT SIDE: investor info
// ---------------------------------------------------------------------------
class _InfoRow {
  final String label;
  final String value;
  const _InfoRow(this.label, this.value);
}

class _InvestorInfoCard extends StatelessWidget {
  final List<_InfoRow> rows;

  const _InvestorInfoCard({required this.rows});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topLeft,
      widthFactor: 1,
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 320, maxWidth: 460),
        child: Card(
          elevation: 3,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Investor Information',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                const Divider(height: 28),
                Table(
                  columnWidths: const {
                    0: IntrinsicColumnWidth(),
                    1: FlexColumnWidth(),
                  },
                  children: [
                    for (final r in rows)
                      TableRow(
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(
                                right: 24, top: 0, bottom: 8),
                            child: Text(
                              '${r.label}:',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                color: Colors.black54,
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: SelectableText(r.value),
                          ),
                        ],
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ReportPlaceholder extends StatelessWidget {
  final String title;

  const _ReportPlaceholder({required this.title});

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 3,
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Center(
          child: Text(
            '$title will appear here',
            style: const TextStyle(fontSize: 18, color: Colors.black54),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// RIGHT SIDE: CAPM fund rate (next to investor information)
// ---------------------------------------------------------------------------
class _FundRateCard extends StatefulWidget {
  final String regNo;
  final String token;

  const _FundRateCard({required this.regNo, required this.token});

  @override
  State<_FundRateCard> createState() => _FundRateCardState();
}

class _FundRateCardState extends State<_FundRateCard> {
  late Future<List<Map<String, dynamic>>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<Map<String, dynamic>>> _load() =>
      ApiService.instance.getFundRates();

  void _retry() => setState(() => _future = _load());

  String _fmt(dynamic v) {
    if (v == null) return '-';
    if (v is num) return v.toStringAsFixed(2);
    return v.toString();
  }

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topLeft,
      widthFactor: 1,
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 320, maxWidth: 560),
        child: Card(
          elevation: 3,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Fund Rate',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                const Divider(height: 28),
                FutureBuilder<List<Map<String, dynamic>>>(
                  future: _future,
                  builder: (context, snap) {
                    if (snap.connectionState != ConnectionState.done) {
                      return const Padding(
                        padding: EdgeInsets.all(16),
                        child: Center(child: CircularProgressIndicator()),
                      );
                    }

                    if (snap.hasError) {
                      final msg = snap.error
                          .toString()
                          .replaceFirst('Exception: ', '');
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(msg,
                              style: const TextStyle(color: Colors.red)),
                          const SizedBox(height: 8),
                          TextButton.icon(
                            onPressed: _retry,
                            icon: const Icon(Icons.refresh),
                            label: const Text('Retry'),
                          ),
                        ],
                      );
                    }

                    final rates = snap.data ?? [];
                    if (rates.isEmpty) {
                      return const Text('No fund rate available');
                    }

                    const headStyle = TextStyle(fontWeight: FontWeight.bold);

                    Widget cell(String text,
                        {bool header = false, TextAlign align = TextAlign.left}) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                        child: Text(
                          text,
                          textAlign: align,
                          style: header ? headStyle : null,
                        ),
                      );
                    }

                    return Table(
                      columnWidths: const {
                        0: FlexColumnWidth(2),   // Fund Name
                        1: FlexColumnWidth(1.4), // Subscription Price
                        2: FlexColumnWidth(1.4), // Surrender Price
                      },
                      border: TableBorder(
                        horizontalInside: BorderSide(color: Colors.grey.shade300),
                        bottom: BorderSide(color: Colors.grey.shade300),
                      ),
                      children: [
                        TableRow(
                          decoration: BoxDecoration(color: Colors.grey.shade100),
                          children: [
                            cell('Fund Name', header: true),
                            cell('Subscription Price', header: true, align: TextAlign.right),
                            cell('Surrender Price', header: true, align: TextAlign.right),
                          ],
                        ),
                        for (final r in rates)
                          TableRow(children: [
                            cell((r['PORTFOLIO_NAME'] ?? 'CAPM Fund').toString()),
                            cell(_fmt(r['BUY_RATE']), align: TextAlign.right),
                            cell(_fmt(r['SELL_RATE']), align: TextAlign.right),
                          ]),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Surrender report: Approve / Disapprove / Pending tabs
// ---------------------------------------------------------------------------
class _SurrenderReportView extends StatefulWidget {
  const _SurrenderReportView({super.key});

  @override
  State<_SurrenderReportView> createState() => _SurrenderReportViewState();
}

class _SurrenderReportViewState extends State<_SurrenderReportView>
    with SingleTickerProviderStateMixin {
  late Future<Map<String, List<Map<String, dynamic>>>> _future;
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _future = ApiService.instance.getSurrenderReport();
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _retry() =>
      setState(() => _future = ApiService.instance.getSurrenderReport());

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 3,
      child: FutureBuilder<Map<String, List<Map<String, dynamic>>>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            );
          }

          if (snap.hasError) {
            return Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    snap.error.toString().replaceFirst('Exception: ', ''),
                    style: const TextStyle(color: Colors.red),
                  ),
                  const SizedBox(height: 8),
                  TextButton.icon(
                    onPressed: _retry,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Retry'),
                  ),
                ],
              ),
            );
          }

          final data = snap.data!;
          final lists = <List<Map<String, dynamic>>>[
            data['approve'] ?? <Map<String, dynamic>>[],
            data['disapprove'] ?? <Map<String, dynamic>>[],
            data['pending'] ?? <Map<String, dynamic>>[],
          ];
          const empties = [
            'No approved surrender',
            'No disapproved surrender',
            'No pending surrender',
          ];
          final i = _tabController.index;

          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TabBar(
                controller: _tabController,
                labelColor: Colors.blue,
                unselectedLabelColor: Colors.black54,
                tabs: const [
                  Tab(
                      icon: Icon(Icons.check, color: Colors.green),
                      text: 'Approve'),
                  Tab(
                      icon: Icon(Icons.close, color: Colors.red),
                      text: 'Disapprove'),
                  Tab(
                      icon: Icon(Icons.hourglass_empty, color: Colors.blueGrey),
                      text: 'Pending'),
                ],
              ),
              _GroupedTables(rows: lists[i], emptyText: empties[i]),
            ],
          );
        },
      ),
    );
  }
}

/// PRO_REG_ID অনুযায়ী গ্রুপ করে প্রতিটা Portfolio-র আলাদা টেবিল দেখায়
class _GroupedTables extends StatelessWidget {
  final List<Map<String, dynamic>> rows;
  final String emptyText;

  const _GroupedTables({required this.rows, required this.emptyText});

  String _fmtNum(dynamic v) {
    if (v == null) return '-';
    if (v is num) return v.toStringAsFixed(2);
    return v.toString();
  }

  String _fmtDate(dynamic v) {
    if (v == null) return '-';
    final d = DateTime.tryParse(v.toString());
    if (d == null) return v.toString();
    const m = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return '${d.day.toString().padLeft(2, '0')}-${m[d.month - 1]}-${d.year}';
  }

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(32),
        child: Center(
          child: Text(emptyText,
              style: const TextStyle(fontSize: 16, color: Colors.black54)),
        ),
      );
    }

    final groups = <String, List<Map<String, dynamic>>>{};
    for (final r in rows) {
      groups
          .putIfAbsent(
          r['PRO_REG_ID'].toString(), () => <Map<String, dynamic>>[])
          .add(r);
    }

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final g in groups.values) ...[
            Text(
              'Portfolio: ${g.first['PORTFOLIO_NAME'] ?? '-'}',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Color(0xFF2B8A78),
              ),
            ),
            const SizedBox(height: 8),
            _buildTable(g),
            const Divider(height: 32, thickness: 1.5, color: Color(0xFF2B8A78)),
          ],
        ],
      ),
    );
  }

  Widget _buildTable(List<Map<String, dynamic>> list) {
    Widget cell(String text, {bool header = false, bool right = false}) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        child: Text(
          text,
          textAlign: right ? TextAlign.right : TextAlign.left,
          style: header ? const TextStyle(fontWeight: FontWeight.bold) : null,
        ),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 560),
        child: Table(
          defaultColumnWidth: const IntrinsicColumnWidth(),
          border: TableBorder.all(color: Colors.grey.shade300),
          children: [
            TableRow(
              decoration: BoxDecoration(color: Colors.grey.shade100),
              children: [
                cell('Unit', header: true, right: true),
                cell('Rate', header: true, right: true),
                cell('Total Amount', header: true, right: true),
                cell('Transaction No', header: true),
                cell('Surrender Date', header: true),
              ],
            ),
            for (final r in list)
              TableRow(children: [
                cell(_fmtNum(r['UNIT']), right: true),
                cell(_fmtNum(r['RATE']), right: true),
                cell(_fmtNum(r['TOTAL_AMOUNT']), right: true),
                cell('${r['SALES_PERSON_ID'] ?? ''}${r['SALE_NO'] ?? ''}'),
                cell(_fmtDate(r['created_at'])),
              ]),
          ],
        ),
      ),
    );
  }
}