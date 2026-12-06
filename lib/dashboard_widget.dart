import 'package:flutter/material.dart';
import 'investor_login_widget.dart';
import 'services/api_service.dart';
import 'widgets/subscription_report_widget.dart';
import 'widgets/surrender_report_widget.dart';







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

  int? _selectedFundId; // PRO_REG_ID
  late Future<List<Map<String, dynamic>>> _portfoliosFuture;

  @override
  void initState() {
    super.initState();
    _portfoliosFuture = ApiService.instance.getPortfolios();
  }

  void _reloadPortfolios() => setState(
          () => _portfoliosFuture = ApiService.instance.getPortfolios());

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
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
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
                // Fund (Portfolio) dropdown: PRO_REG_ID + PORTFOLIO_NAME
                SizedBox(
                  width: 360,
                  child: FutureBuilder<List<Map<String, dynamic>>>(
                    future: _portfoliosFuture,
                    builder: (context, snap) {
                      if (snap.connectionState != ConnectionState.done) {
                        return const Card(
                          child: Padding(
                            padding: EdgeInsets.all(24),
                            child: Center(child: CircularProgressIndicator()),
                          ),
                        );
                      }
                      if (snap.hasError) {
                        return Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  snap.error
                                      .toString()
                                      .replaceFirst('Exception: ', ''),
                                  style: const TextStyle(color: Colors.red),
                                ),
                                TextButton.icon(
                                  onPressed: _reloadPortfolios,
                                  icon: const Icon(Icons.refresh),
                                  label: const Text('Retry'),
                                ),
                              ],
                            ),
                          ),
                        );
                      }
                      return FundDropdownWidget(
                        portfolios: snap.data ?? [],
                        selectedFundId: _selectedFundId,
                        onChanged: (id) => setState(() => _selectedFundId = id),
                      );
                    },
                  ),
                ),
              ],
            ),

            // ← এটাই নতুন: fund সিলেক্ট করলে টেবিল আসবে ও API call হবে
            if (_selectedFundId != null) ...[
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: FundHoldingCard(
                  key: ValueKey(_selectedFundId),
                  fundId: _selectedFundId!,
                ),
              ),
            ],
          ],
        );
      case DashPage.subscription:
        return const SubscriptionReportView(key: ValueKey('sub'));
      case DashPage.surrender:
        return const SurrenderReportView(key: ValueKey('sur'));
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



class FundDropdownWidget extends StatelessWidget {
  final List<Map<String, dynamic>> portfolios;
  final int? selectedFundId;
  final ValueChanged<int?> onChanged;

  const FundDropdownWidget({
    super.key,
    required this.portfolios,
    required this.selectedFundId,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: DropdownButtonFormField<int>(
          value: selectedFundId,
          isExpanded: true,
          decoration: const InputDecoration(
            labelText: 'Select Fund',
            prefixIcon: Icon(Icons.account_balance),
            border: OutlineInputBorder(),
          ),
          hint: const Text('--- Select Fund ---'),
          items: portfolios.map((portfolio) {
            return DropdownMenuItem<int>(
              value: int.tryParse(
                portfolio['PRO_REG_ID'].toString(),
              ),
              child: Text(
                portfolio['PORTFOLIO_NAME']?.toString() ?? '',
              ),
            );
          }).toList(),
          onChanged: onChanged,
        ),
      ),
    );
  }
}



// ---------------------------------------------------------------------------
// Fund-wise holding table (jQuery #fund change এর Flutter রূপ)
// ---------------------------------------------------------------------------
class FundHoldingCard extends StatefulWidget {
  final int fundId;
  const FundHoldingCard({super.key, required this.fundId});

  @override
  State<FundHoldingCard> createState() => _FundHoldingCardState();
}

class _FundHoldingCardState extends State<FundHoldingCard> {
  late Future<List<Map<String, dynamic>>> _future;

  @override
  void initState() {
    super.initState();
    _future = ApiService.instance.getBuySellRate(widget.fundId);
  }

  void _retry() => setState(
          () => _future = ApiService.instance.getBuySellRate(widget.fundId));

  double _n(dynamic v) => double.tryParse(v?.toString() ?? '') ?? 0;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 3,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: FutureBuilder<List<Map<String, dynamic>>>(
          future: _future,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            if (snap.hasError) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(snap.error.toString(),
                      style: const TextStyle(color: Colors.red)),
                  TextButton.icon(
                    onPressed: _retry,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Retry'),
                  ),
                ],
              );
            }

            final rows = snap.data ?? [];
            if (rows.isEmpty) {
              return const Text('No holding data available');
            }

            return LayoutBuilder(
              builder: (context, c) {
                final wide = c.maxWidth >= 900;
                return wide
                    ? _buildTable(rows, c.maxWidth)
                    : _buildCards(rows);
              },
            );
          },
        ),
      ),
    );
  }

  // ---- হিসাব (এক জায়গায়, দুই layout-ই ব্যবহার করবে) ----
  ({
  double units,
  double avg,
  double rate,
  double value,
  double pendSub,
  double pendSur,
  double gl,
  }) _calc(Map<String, dynamic> r) {
    final units = _n(r['TOTAL_UNITS']);
    final remCost = _n(r['rc']);
    final remTot = _n(r['rt']);
    final rate = _n(r['SELL_RATE']);

    final avg = remTot == 0 ? 0.0 : remCost / remTot;
    final value = units * rate;
    final cost = units * avg;
    final gl = cost == 0 ? 0.0 : ((value - cost) * 100) / cost;

    return (
    units: units,
    avg: avg,
    rate: rate,
    value: value,
    pendSub: _n(r['BUY_PADDING_UNIT']),
    pendSur: _n(r['SELL_PADDING_UNIT']),
    gl: gl,
    );
  }

  Widget _glText(double gl) => Text(
    '${gl.toStringAsFixed(2)} %',
    style: TextStyle(
      color: gl < 0 ? Colors.red : Colors.green.shade700,
      fontWeight: FontWeight.w600,
    ),
  );

  Widget _actions({bool expand = false}) {
    final buy = ElevatedButton(
      onPressed: () => _onAction('Buy'),
      child: const Text('Buy'),
    );
    final sell = OutlinedButton(
      onPressed: () => _onAction('Sell'),
      child: const Text('Sell'),
    );
    if (expand) {
      return Row(
        children: [
          Expanded(child: buy),
          const SizedBox(width: 12),
          Expanded(child: sell),
        ],
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [buy, const SizedBox(width: 8), sell],
    );
  }

  // ---- চওড়া স্ক্রিন: পুরো width জুড়ে DataTable ----
  Widget _buildTable(List<Map<String, dynamic>> rows, double maxWidth) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: ConstrainedBox(
        constraints: BoxConstraints(minWidth: maxWidth),
        child: DataTable(
          columnSpacing: 24,
          headingRowColor: WidgetStatePropertyAll(Colors.grey.shade100),
          border: TableBorder.all(color: Colors.grey.shade300),
          columns: const [
            DataColumn(label: Text('Confirm Holding\n(Units)'), numeric: true),
            DataColumn(label: Text('Avg. Cost Price\n(Tk / Unit)'), numeric: true),
            DataColumn(label: Text('Surrender Price\n(Tk / Unit)'), numeric: true),
            DataColumn(label: Text('Total Value\n(Tk)'), numeric: true),
            DataColumn(label: Text('Pending\nSub.'), numeric: true),
            DataColumn(label: Text('Pending\nSur.'), numeric: true),
            DataColumn(label: Text('Gain / Loss\n(%)'), numeric: true),
            DataColumn(label: Text('Action')),
          ],
          rows: [
            for (final r in rows)
                  () {
                final d = _calc(r);
                return DataRow(cells: [
                  DataCell(Text(d.units.toString())),
                  DataCell(Text(d.avg.toStringAsFixed(2))),
                  DataCell(Text(d.rate.toString())),
                  DataCell(Text(d.value.toStringAsFixed(2))),
                  DataCell(Text(d.pendSub.toString())),
                  DataCell(Text(d.pendSur.toString())),
                  DataCell(_glText(d.gl)),
                  DataCell(_actions()),
                ]);
              }(),
          ],
        ),
      ),
    );
  }

  // ---- ছোট স্ক্রিন: প্রতিটা row একটা কার্ড ----
  Widget _buildCards(List<Map<String, dynamic>> rows) {
    Widget line(String label, Widget value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 5,
            child: Text(label,
                style: TextStyle(color: Colors.grey.shade700, fontSize: 13)),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 4,
            child: Align(alignment: Alignment.centerRight, child: value),
          ),
        ],
      ),
    );

    return Column(
      children: [
        for (final r in rows)
              () {
            final d = _calc(r);
            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey.shade300),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                children: [
                  line('Confirm Holding (Units)', Text(d.units.toString())),
                  const Divider(height: 1),
                  line('Avg. Cost Price (Tk / Unit)',
                      Text(d.avg.toStringAsFixed(2))),
                  const Divider(height: 1),
                  line('Surrender Price (Tk / Unit)', Text(d.rate.toString())),
                  const Divider(height: 1),
                  line('Total Value (Tk)', Text(d.value.toStringAsFixed(2))),
                  const Divider(height: 1),
                  line('Pending Sub.', Text(d.pendSub.toString())),
                  const Divider(height: 1),
                  line('Pending Sur.', Text(d.pendSur.toString())),
                  const Divider(height: 1),
                  line('Gain / Loss (%)', _glText(d.gl)),
                  const SizedBox(height: 12),
                  _actions(expand: true),
                ],
              ),
            );
          }(),
      ],
    );
  }


  void _onAction(String type) {
    // এখানে আপনার mybootBox() এর মতো dialog/পেজ খুলুন
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('$type clicked')));
  }
}

