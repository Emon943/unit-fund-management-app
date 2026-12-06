import 'package:flutter/material.dart';

import '../services/api_service.dart';

/// Dropdown এ Fund বেছে নিলে buy_sell_rate/{f_id}/{r_id} API load করে
/// holding table দেখায় (Web এর tbl_inv এর Flutter version)।
class HoldingCard extends StatefulWidget {
  /// PRO_REG_ID (dropdown এর selected value). null হলে সব 0 দেখায়।
  final int? fundId;

  const HoldingCard({super.key, required this.fundId});

  @override
  State<HoldingCard> createState() => _HoldingCardState();
}

class _HoldingCardState extends State<HoldingCard> {
  bool _loading = false;
  String? _error;

  String _conf = '0';
  String _avg = '0';
  String _sur = '0';
  String _surVal = '0';
  String _gl = '0';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant HoldingCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Dropdown এ fund বদলালেই API আবার load হবে
    if (oldWidget.fundId != widget.fundId) _load();
  }

  void _reset() {
    _conf = '0';
    _avg = '0';
    _sur = '0';
    _surVal = '0';
    _gl = '0';
  }

  double _num(dynamic v) => double.tryParse(v?.toString() ?? '') ?? 0;

  Future<void> _load() async {
    final fundId = widget.fundId;

    setState(() {
      _error = null;
      _reset();
    });
    if (fundId == null) return;

    setState(() => _loading = true);
    try {
      final rows = await ApiService.instance.getBuySellRate(fundId.toString());

      // dropdown অন্য fund এ চলে গেলে পুরনো response বাদ
      if (!mounted || widget.fundId != fundId) return;

      // Web এর $.each এর মতো: শেষ row এর value টাই থাকে
      for (final v in rows) {
        final unit = _num(v['TOTAL_UNITS']);
        final remCost = _num(v['rc']);
        final remTot = _num(v['rt']);
        final sellRate = _num(v['SELL_RATE']);

        final avg = remTot == 0 ? 0.0 : remCost / remTot;
        final totalValue = unit * sellRate;
        final totalCost = unit * avg;
        final glPer =
        totalCost == 0 ? 0.0 : ((totalValue - totalCost) * 100) / totalCost;

        _conf = v['TOTAL_UNITS']?.toString() ?? '0';
        _avg = avg.toStringAsFixed(2);
        _sur = v['SELL_RATE']?.toString() ?? '0';
        _surVal = totalValue.toStringAsFixed(2);
        _gl = '${glPer.toStringAsFixed(2)} %';
      }
    } catch (e) {
      if (mounted && widget.fundId == fundId) {
        _error = e.toString().replaceFirst('Exception: ', '');
      }
    } finally {
      if (mounted && widget.fundId == fundId) {
        setState(() => _loading = false);
      }
    }
  }

  Widget _cell(String text, {bool header = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
      child: Text(
        text,
        textAlign: header ? TextAlign.left : TextAlign.right,
        style: header ? const TextStyle(fontWeight: FontWeight.bold) : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 320, maxWidth: 760),
      child: Card(
        elevation: 3,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('My Holding',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              const Divider(height: 28),
              if (_loading)
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Center(child: CircularProgressIndicator()),
                )
              else ...[
                if (_error != null) ...[
                  Text(_error!, style: const TextStyle(color: Colors.red)),
                  const SizedBox(height: 8),
                  TextButton.icon(
                    onPressed: _load,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Retry'),
                  ),
                ] else if (widget.fundId == null)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 12),
                    child: Text('Please select a fund',
                        style: TextStyle(color: Colors.black54)),
                  ),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Table(
                    defaultColumnWidth: const IntrinsicColumnWidth(),
                    border: TableBorder.all(color: Colors.grey.shade300),
                    children: [
                      TableRow(
                        decoration: BoxDecoration(color: Colors.grey.shade100),
                        children: [
                          _cell('Confirm Holding (Units)', header: true),
                          _cell('Avg. Cost Price (Tk / Unit)', header: true),
                          _cell('Surrender Price (Tk / Unit)', header: true),
                          _cell('Total Value (Tk)', header: true),
                          _cell('Gain / Loss ( % )', header: true),
                        ],
                      ),
                      TableRow(children: [
                        _cell(_conf),
                        _cell(_avg),
                        _cell(_sur),
                        _cell(_surVal),
                        _cell(_gl),
                      ]),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}