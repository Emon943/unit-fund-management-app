import 'package:flutter/material.dart';

import '../services/api_service.dart';
import 'buy_page.dart';
import 'sell_page.dart';

// ---------------------------------------------------------------------------
// Fund-wise holding table (jQuery #fund change এর Flutter রূপ)
// ---------------------------------------------------------------------------

class FundHoldingCard extends StatefulWidget {
final int fundId;
final Map<String, dynamic> user;
const FundHoldingCard({super.key, required this.fundId, required this.user});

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


  Future<void> _onAction(String type) async {
    final page = type == 'Buy'
        ? BuyPage(fundId: widget.fundId, user: widget.user)
        : SellPage(fundId: widget.fundId, user: widget.user);

    final ok = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => page),
    );
    if (ok == true && mounted) _retry(); // সফল হলে টেবিল রিফ্রেশ
  }
}   // ← এটা class বন্ধ করার }, আগে থেকেই আছে

