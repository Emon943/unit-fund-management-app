import 'package:flutter/material.dart';

import '../services/api_service.dart';
import 'buy_advice_page.dart';

/// Laravel এর buy blade এর Flutter রূপ।
/// Navigator.push দিয়ে খুলবে; সফল হলে pop(true) করবে।
class BuyPage extends StatefulWidget {
  final int fundId; // PRO_REG_ID
  final Map<String, dynamic> user;

  const BuyPage({super.key, required this.fundId, required this.user});

  @override
  State<BuyPage> createState() => _BuyPageState();
}

enum PayMode { chq, pay, dd }

class _BuyPageState extends State<BuyPage> {
  final _formKey = GlobalKey<FormState>();
  final _qty = TextEditingController();
  final _refNo = TextEditingController(); // BCPODDTC_NO
  final _refDate = TextEditingController(); // BCPODDTC_DATE (yyyy-MM-dd)
  final _bank = TextEditingController(); // BANK

  PayMode? _mode;
  bool _modeError = false;

  double? _rate;
  String? _rateError;
  bool _loadingRate = true;
  String _fundName = '';
  bool _submitting = false;

  void _snack(String msg, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: error ? Colors.red : null,
    ));
  }

  @override
  void initState() {
    super.initState();
    _loadRate();
    _loadFundName();
  }

  @override
  void dispose() {
    _qty.dispose();
    _refNo.dispose();
    _refDate.dispose();
    _bank.dispose();
    super.dispose();
  }

  String _u(String key) => (widget.user[key] ?? '').toString();

  /// login data-তে key-এর নাম যেটাই হোক, না পেলে session-এর regNo নেবে
  String get _reg {
    const keys = ['registration_no', 'REGISTRATION_NO', 'regno', 'reg_no', 'id_no'];
    for (final k in keys) {
      final v = (widget.user[k] ?? '').toString().trim();
      if (v.isNotEmpty) return v;
    }
    return ApiService.instance.regNo ?? '';
  }

  /// Sales Center (SC_ID) — Laravel এর Session 'ta'। login data তে যে নামেই
  /// থাকুক, নিচের তালিকা থেকে প্রথম পাওয়া মানটা নেবে।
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

  double _n(dynamic v) => double.tryParse(v?.toString() ?? '') ?? 0;

  // jQuery তে qty blur হলে rate আনা হতো; rate qty এর উপর নির্ভর করে না,
  // তাই এখানে পেজ খুললেই একবার আনছি।
  Future<void> _loadRate() async {
    setState(() {
      _loadingRate = true;
      _rateError = null;
    });
    try {
      final rows = await ApiService.instance.getBuyRate(widget.fundId);
      if (!mounted) return;
      setState(() {
        _rate = rows.isEmpty ? null : _n(rows.last['BUY_RATE']);
        if (_rate == null) _rateError = 'Buy rate not available';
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

  // ---- Payment mode এর label (jQuery paymode() এর মতো) ----
  String get _payHead {
    switch (_mode) {
      case PayMode.pay:
        return 'Pay Order Info';
      case PayMode.dd:
        return 'Demand Draft Info';
      default:
        return 'Bank Cheque Info';
    }
  }

  String get _noLabel {
    switch (_mode) {
      case PayMode.pay:
        return 'PO No';
      case PayMode.dd:
        return 'DD No';
      default:
        return 'Cheque No';
    }
  }

  String get _dateLabel {
    switch (_mode) {
      case PayMode.pay:
        return 'PO Date';
      case PayMode.dd:
        return 'DD Date';
      default:
        return 'Cheque Date';
    }
  }

  String get _modeValue {
    switch (_mode) {
      case PayMode.pay:
        return 'pay';
      case PayMode.dd:
        return 'dd';
      default:
        return 'chq';
    }
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 1),
    );
    if (d != null) {
      final mm = d.month.toString().padLeft(2, '0');
      final dd = d.day.toString().padLeft(2, '0');
      _refDate.text = '${d.year}-$mm-$dd';
    }
  }

  void _reset() {
    _formKey.currentState?.reset();
    _qty.clear();
    _refNo.clear();
    _refDate.clear();
    _bank.clear();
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
      _snack('Buy rate not loaded yet');
      return;
    }

    setState(() => _submitting = true);

    try {
      final total = double.parse(_total.toStringAsFixed(2));
      final sc = _scId();
      final json = await ApiService.instance.post('buy/save', extra: {
        'apl_name': _u('name'),
        'appl_bank': _u('bank_name'),
        'appl_ac': _u('account_no'),
        'appl_mail': _u('email'),
        'fund': widget.fundId,
        'SC_ID': sc.isEmpty ? 1 : sc,
        'id_no': _reg,
        'registration_no': _reg,
        'REGISTRATION_NO': _reg,
        'quantity': int.parse(_qty.text.trim()),
        'BUYRATE': _rate,
        'TOTALAMOUNT': total,
        'pay_mode': _modeValue,
        'BCPODDTC_NO': _refNo.text.trim(),
        'BCPODDTC_DATE': _refDate.text.trim(),
        'BANK': _bank.text.trim(),
      });
      if (!mounted) return;

      // Payment Advice খোলো; OK চাপলে ফিরে এসে Buy পেজ বন্ধ হবে (pop(true))
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => BuyAdvicePage(
            response: json,
            fallback: {
              'fund_name': _fundName,
              'apl_name': _u('name'),
              'appl_bank': _u('bank_name'),
              'appl_ac': _u('account_no'),
              'reg_no': _reg,
              'unit': _qty.text.trim(),
              'rate': _rate,
              'total': total,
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

  // ------------------------------------------------------------------ UI
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(
        title: const Text('Subscription of Units'),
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
            width: 110,
            child: Text(l,
                style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
          Expanded(child: Text(v.isEmpty ? '-' : v)),
        ],
      ),
    );

    return Card(
      elevation: 3,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            row('Investor ID:', _u('_reg')),
            row('Name:', _u('name')),
            row('Bank Name:', _u('bank_name')),
            row('Bank A/C:', _u('account_no')),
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
              // Fund (শুধু দেখানো, বদলানো যাবে না)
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
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // Rate + Total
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
                Row(
                  children: [
                    Expanded(
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'Price Per Unit (Tk)',
                          border: OutlineInputBorder(),
                        ),
                        child: Text(_rate!.toStringAsFixed(2)),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'Total Cost (Tk)',
                          border: OutlineInputBorder(),
                        ),
                        child: Text(_total.toStringAsFixed(2)),
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: 20),

              // Payment mode
              const Text('Payment Mode',
                  style: TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _modeChip('Bank Cheque', PayMode.chq),
                  _modeChip('Pay Order', PayMode.pay),
                  _modeChip('Demand Draft', PayMode.dd),
                ],
              ),
              if (_modeError)
                const Padding(
                  padding: EdgeInsets.only(top: 6),
                  child: Text('Please Select One Payment Mode',
                      style: TextStyle(color: Colors.red, fontSize: 12)),
                ),
              const SizedBox(height: 16),

              // Payment info (mode সিলেক্ট করলে আসবে)
              if (_mode != null) ...[
                Text(_payHead,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _refNo,
                  decoration: InputDecoration(
                    labelText: _noLabel,
                    border: const OutlineInputBorder(),
                  ),
                  validator: (v) => (v ?? '').trim().isEmpty
                      ? 'Please Fill Up This Field'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _refDate,
                  readOnly: true,
                  onTap: _pickDate,
                  decoration: InputDecoration(
                    labelText: _dateLabel,
                    suffixIcon: const Icon(Icons.calendar_today),
                    border: const OutlineInputBorder(),
                  ),
                  validator: (v) =>
                  (v ?? '').isEmpty ? 'Please Enter Date' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _bank,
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
                      onPressed: _submitting ? null : _submit,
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

  Widget _modeChip(String label, PayMode m) {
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