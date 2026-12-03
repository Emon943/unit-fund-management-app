
import 'package:flutter/material.dart';
import '../services/api_service.dart';

// ------------------------------------------------------------------
// Subscription Report Widget
// Approve / Disapprove / Pending
// ------------------------------------------------------------------

class SubscriptionReportView extends StatefulWidget {
  const SubscriptionReportView({super.key});

  @override
  State<SubscriptionReportView> createState() =>
      _SubscriptionReportViewState();
}

class _SubscriptionReportViewState
    extends State<SubscriptionReportView>
    with SingleTickerProviderStateMixin {

  late Future<Map<String, List<Map<String, dynamic>>>> _future;
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();

    _future = ApiService.instance.getSubscriptionReport();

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

  void _retry() {
    setState(() {
      _future = ApiService.instance.getSubscriptionReport();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 3,
      child: FutureBuilder<
          Map<String, List<Map<String, dynamic>>>>(
        future: _future,
        builder: (context, snap) {

          // Loading
          if (snap.connectionState != ConnectionState.done) {
            return const Padding(
              padding: EdgeInsets.all(32),
              child: Center(
                child: CircularProgressIndicator(),
              ),
            );
          }

          // Error
          if (snap.hasError) {
            return Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    snap.error
                        .toString()
                        .replaceFirst('Exception: ', ''),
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

          // API Data
          final data = snap.data ?? {};

          final lists = [
            data['approve'] ?? <Map<String, dynamic>>[],
            data['disapprove'] ?? <Map<String, dynamic>>[],
            data['pending'] ?? <Map<String, dynamic>>[],
          ];

          const empties = [
            'No approved subscription',
            'No disapproved subscription',
            'No pending subscription',
          ];

          final i = _tabController.index;

          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [

              // Tabs
              TabBar(
                controller: _tabController,
                labelColor: Colors.blue,
                unselectedLabelColor: Colors.black54,
                tabs: const [
                  Tab(
                    icon: Icon(Icons.check, color: Colors.green),
                    text: 'Approve',
                  ),
                  Tab(
                    icon: Icon(Icons.close, color: Colors.red),
                    text: 'Disapprove',
                  ),
                  Tab(
                    icon: Icon(
                      Icons.hourglass_empty,
                      color: Colors.blueGrey,
                    ),
                    text: 'Pending',
                  ),
                ],
              ),

              // Portfolio-wise Table
              _SubscriptionGroupedTables(
                rows: lists[i],
                emptyText: empties[i],
              ),
            ],
          );
        },
      ),
    );
  }
}

// ------------------------------------------------------------------
// Group Subscription Report by PRO_REG_ID
// ------------------------------------------------------------------

class _SubscriptionGroupedTables extends StatelessWidget {
  final List<Map<String, dynamic>> rows;
  final String emptyText;

  const _SubscriptionGroupedTables({
    required this.rows,
    required this.emptyText,
  });

  String _fmtNum(dynamic v) {
    if (v == null) return '-';

    if (v is num) {
      return v.toStringAsFixed(2);
    }

    return v.toString();
  }

  String _fmtDate(dynamic v) {
    if (v == null) return '-';

    final d = DateTime.tryParse(v.toString());

    if (d == null) return v.toString();

    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];

    return '${d.day.toString().padLeft(2, '0')}-'
        '${months[d.month - 1]}-${d.year}';
  }

  @override
  Widget build(BuildContext context) {

    // Empty Data
    if (rows.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(32),
        child: Center(
          child: Text(
            emptyText,
            style: const TextStyle(
              fontSize: 16,
              color: Colors.black54,
            ),
          ),
        ),
      );
    }

    // Group by PRO_REG_ID
    final groups = <String, List<Map<String, dynamic>>>{};

    for (final r in rows) {
      groups
          .putIfAbsent(
        r['PRO_REG_ID'].toString(),
            () => <Map<String, dynamic>>[],
      )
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

            const Divider(
              height: 32,
              thickness: 1.5,
              color: Color(0xFF2B8A78),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTable(List<Map<String, dynamic>> list) {

    Widget cell(
        String text, {
          bool header = false,
          bool right = false,
        }) {
      return Padding(
        padding: const EdgeInsets.symmetric(
          vertical: 10,
          horizontal: 8,
        ),
        child: Text(
          text,
          textAlign:
          right ? TextAlign.right : TextAlign.left,
          style: header
              ? const TextStyle(fontWeight: FontWeight.bold)
              : null,
        ),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 560),
        child: Table(
          defaultColumnWidth: const IntrinsicColumnWidth(),
          border: TableBorder.all(
            color: Colors.grey.shade300,
          ),
          children: [
            TableRow(
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
              ),
              children: [
                cell('Unit', header: true, right: true),
                cell('Rate', header: true, right: true),
                cell('Total Amount', header: true, right: true),
                cell('Transaction No', header: true),
                cell('Subscription Date', header: true),
              ],
            ),

            for (final r in list)
              TableRow(
                children: [
                  cell(_fmtNum(r['UNIT']), right: true),
                  cell(_fmtNum(r['RATE']), right: true),
                  cell(_fmtNum(r['TOTAL_AMOUNT']), right: true),
                  cell(
                    '${r['PURCHASE_NO'] ?? ''}-'
                        '${r['PURCHASE_NO'] ?? ''}',
                  ),
                  cell(_fmtDate(r['created_at'])),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
