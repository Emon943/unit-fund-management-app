import 'package:flutter/material.dart';

import '../services/api_service.dart';
import 'sell_advice_page.dart';

/// Laravel এর sell blade এর Flutter রূপ (Surrender of Units)।
/// Navigator.push দিয়ে খুলবে; সফল হলে pop(true) করবে।
class SellPage extends StatefulWidget {
  final int fundId; // PRO_REG_ID
  final Map<String, dynamic> user;

  const SellPage({super.key, required this.fundId, required this.user});

  @override
  State<SellPage> createState() => _SellPageState();
}

enum SellPayMode { eft, mb }

class _SellPageState extends State<SellPage> {
  final _formKey = GlobalKey<FormState>();
  final _qty = TextEditingController();
  final _mbAc = TextEditingController(); // mb_ac
  final _mNo = TextEditingController(); // m_no
  final _banks = TextEditingController(); // banks

  SellPayMode? _mode;
  bool _modeError = false;

  // Units
  double _holding = 0;
  double _immature = 0;
  double _rem = 0;
  bool _loadingUnits = true;
  String? _unitsError;

  // Rate
  double? _rate;
  String? _rateError;
  bool _loadingRate = true;

  String _fundName = '';
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _loadUnits();
    _loadRate();
    _loadFundName();
  }

  @override
  void dispose() {
    _qty.dispose();
    _mbAc.dispose();
    _mNo.dispose();
    _banks.dispose();
    super.dispose();
  }

  String _u(String key) => (widget.user[key] ?? '').toString();

  /// Sales Center (SC_ID) — login data-তে যে নামেই থাকুক
  String _scId() {
    const keys = [
      'ta', 'TA', 'ta_id', 'TA_ID',
      'sc_id', 'SC_ID', 'scid',
      'salescenter_id', 'SALESCENTER_ID',
      'sales_center_id', 'SALES_CENTER_ID',
    ];
    for (final k in keys) {
      final v = (widget.user[k] ?? '').toString().trim();
      if (v.isNotEmpty) return v;
    }
    return '';
  }

  /// Investor ID: user map-এ না পেলে session এর regNo
  String get _reg {
    const keys = ['registration_no', 'REGISTRATION_NO', 'regno', 'reg_no', 'id_no'];
    for (final k in keys) {
      final v = (widget.user[k] ?? '').toString().trim();
      if (v.isNotEmpty) return v;
    }
    return ApiService.instance.regNo ?? '';
  }

  double _n(dynamic v) => double.tryParse(v?.toString() ?? '') ?? 0;

  String _fmt(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toString();

  // Holding / Immature / Remaining units
  Future<void> _loadUnits() async {
    setState(() {
      _loadingUnits = true;
      _unitsError = null;
    });
    try {
      // Holding: Holding table এর API থেকেই (আগে থেকে কাজ করছে)

      final rows = await ApiService.instance.getBuySellRate(widget.fundId);
      final holding = rows.isEmpty ? 0.0 : _n(rows.last['TOTAL_UNITS']);

      // Immature / Remaining: sell info API থেকে (না পেলে immature = 0)
      double immature = 0;
      double? rem;
      try {
        final info = await ApiService.instance.getSellInfo(widget.fundId);
        immature = _n(info['total_immature_unit']);
        if (info['rem'] != null) rem = _n(info['rem']);
      } catch (_) {}

      if (!mounted) return;
      setState(() {
        _holding = holding;
        _immature = immature;
        _rem = rem ?? (holding - immature);
        _loadingUnits = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _unitsError = e.toString();
        _loadingUnits = false;
      });
    }
  }

  Future<void> _loadRate() async {
    setState(() {
      _loadingRate = true;
      _rateError = null;
    });
    try {
      final rows = await ApiService.instance.getSellRate(widget.fundId);
      if (!mounted) return;
      setState(() {
        _rate = rows.isEmpty ? null : _n(rows.last['SELL_RATE']);
        if (_rate == null) _rateError = 'Surrender rate not available';
        _loadingRate = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _rateError = e.toString();
        _loadingRate = false;
      });
    }
  }

  Future<void> _loadFundName() async {
    try {
      final list = await ApiService.instance.getPortfolios();
      for (final p in list) {
        if (p['PRO_REG_ID'].toString() == widget.fundId.toString()) {
          if (mounted) {
            setState(() => _fundName = p['PORTFOLIO_NAME']?.toString() ?? '');
          }
          break;
        }
      }
    } catch (_) {}
  }

  double get _total {
    final q = int.tryParse(_qty.text.trim()) ?? 0;
    return (_rate ?? 0) * q;
  }

  void _reset() {
    _formKey.currentState?.reset();
    _qty.clear();
    _mbAc.clear();
    _mNo.clear();
    _banks.clear();
    setState(() {
      _mode = null;
      _modeError = false;
    });
  }

  Future<void> _submit() async {
    final okForm = _formKey.currentState?.validate() ?? false;
    setState(() => _modeError = _mode == null);
    if (!okForm || _mode == null) return;
    if (_rate == null) {
      _snack('Surrender rate not loaded yet', error: true);
      return;
    }

    setState(() => _submitting = true);
    try {
      final isMb = _mode == SellPayMode.mb;
      final sc = _scId();

      // investor এর নাম/ব্যাংক/ইমেইল এখন সার্ভার নিজে regno দিয়ে ডাটাবেস থেকে নেয়
      final json = await ApiService.instance.post('sell/save', extra: {
        'SC_ID': sc.isEmpty ? 1 : sc,
        'fund': widget.fundId,
        'quantity': int.parse(_qty.text.trim()),
        'SELLRATE': _rate,
        'TOTALAMOUNT': double.parse(_total.toStringAsFixed(2)),
        'pay_mode': isMb ? 'mb' : 'eft',
        if (isMb) 'mb_ac': _mbAc.text.trim(),
        if (isMb) 'm_no': _mNo.text.trim(),
        if (isMb) 'banks': _banks.text.trim(),
      });
      if (!mounted) return;

      // Surrender Acknowledgement খোলো; OK চাপলে ফিরে এসে Sell পেজ বন্ধ (pop(true))
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => SellAdvicePage(
            response: json,
            fallback: {
              'fund_name': _fundName,
              'apl_name': _u('name'),
              'appl_bank': _u('bank_name'),
              'appl_ac': _u('account_no'),
              'reg_no': _reg,
              'unit': _qty.text.trim(),
              'rate': _rate,
              'total': _total.toStringAsFixed(2),
            },
          ),
        ),
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _submitting = false);
      _snack(e.toString(), error: true);
    }
  }



  void _snack(String msg, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: error ? Colors.red : null,
    ));
  }

  // ------------------------------------------------------------------ UI
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(
        title: const Text('Surrender of Units'),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _investorCard(),
                const SizedBox(height: 16),
                _formCard(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _investorCard() {
    Widget row(String l, String v) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(l,
                style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
          Expanded(child: Text(v.isEmpty ? '-' : v)),
        ],
      ),
    );

    Widget units;
    if (_loadingUnits) {
      units = const Padding(
        padding: EdgeInsets.only(top: 12),
        child: Center(child: CircularProgressIndicator()),
      );
    } else if (_unitsError != null) {
      units = Row(
        children: [
          Expanded(
            child: Text(_unitsError!,
                style: const TextStyle(color: Colors.red)),
          ),
          TextButton.icon(
            onPressed: _loadUnits,
            icon: const Icon(Icons.refresh),
            label: const Text('Retry'),
          ),
        ],
      );
    } else {
      units = Column(
        children: [
          row('Holding Units:', _fmt(_holding)),
          if (_immature > 0) row('Immature Units:', _fmt(_immature)),
          row('Remaining Units:', _fmt(_rem)),
        ],
      );
    }

    return Card(
      elevation: 3,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            row('Investor ID:', _u('registration_no')),
            row('Name:', _u('name')),
            row('Bank Name:', _u('bank_name')),
            row('Bank A/C:', _u('account_no')),
            units,
          ],
        ),
      ),
    );
  }

  Widget _formCard() {
    return Card(
      elevation: 3,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Fund (শুধু দেখানো)
              InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Fund',
                  border: OutlineInputBorder(),
                ),
                child: Text(_fundName.isEmpty ? '...' : _fundName),
              ),
              const SizedBox(height: 16),

              // Quantity
              TextFormField(
                controller: _qty,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Quantity',
                  border: OutlineInputBorder(),
                ),
                onChanged: (_) => setState(() {}),
                validator: (v) {
                  final s = (v ?? '').trim();
                  if (s.isEmpty) return 'Please Enter Quantity';
                  final n = int.tryParse(s);
                  if (n == null) return 'Quantity Must be Numeric Value';
                  if (n < 10) return 'Quantity Must be Greater or Equal 10';
                  if (n % 10 != 0) return 'Quantity Must be Divisible by 10';
                  if (_rem - n < 0) {
                    return 'Your Remaining Units Are Less Than Your Quantity';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // Rate + Total + Net payable
              if (_loadingRate)
                const Center(
                    child: Padding(
                      padding: EdgeInsets.all(8),
                      child: CircularProgressIndicator(),
                    ))
              else if (_rateError != null)
                Row(
                  children: [
                    Expanded(
                      child: Text(_rateError!,
                          style: const TextStyle(color: Colors.red)),
                    ),
                    TextButton.icon(
                      onPressed: _loadRate,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Retry'),
                    ),
                  ],
                )
              else
                Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: _readOnly(
                              'Price Per Unit (Tk)', _rate!.toStringAsFixed(2)),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _readOnly(
                              'Total Amount (Tk)', _total.toStringAsFixed(2)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _readOnly('Net Payable (Tk)', _total.toStringAsFixed(2)),
                  ],
                ),
              const SizedBox(height: 20),

              // Payment advise
              const Text('Payment Advise',
                  style: TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _modeChip('EFT', SellPayMode.eft),
                  _modeChip('Mobile Banking', SellPayMode.mb),
                ],
              ),
              if (_modeError)
                const Padding(
                  padding: EdgeInsets.only(top: 6),
                  child: Text('Please Select One Payment Advise',
                      style: TextStyle(color: Colors.red, fontSize: 12)),
                ),
              const SizedBox(height: 16),

              // Mobile banking হলে অতিরিক্ত ফিল্ড
              if (_mode == SellPayMode.mb) ...[
                const Text('Mobile Banking',
                    style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _mbAc,
                  decoration: const InputDecoration(
                    labelText: 'Mobile Bank A/C',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) => (v ?? '').trim().isEmpty
                      ? 'Please Enter Mobile Bank A/C'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _mNo,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Mobile No',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) => (v ?? '').trim().isEmpty
                      ? 'Please Enter Mobile No'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _banks,
                  decoration: const InputDecoration(
                    labelText: 'Bank',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) => (v ?? '').trim().isEmpty
                      ? 'Please Enter Bank Name'
                      : null,
                ),
                const SizedBox(height: 20),
              ],

              // Buttons
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _submitting ? null : _reset,
                      child: const Text('Reset'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed:
                      (_submitting || _loadingUnits) ? null : _submit,
                      child: _submitting
                          ? const SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                          : const Text('Submit'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _readOnly(String label, String value) {
    return InputDecorator(
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
      child: Text(value),
    );
  }

  Widget _modeChip(String label, SellPayMode m) {
    return ChoiceChip(
      label: Text(label),
      selected: _mode == m,
      onSelected: (_) => setState(() {
        _mode = m;
        _modeError = false;
      }),
    );
  }
}