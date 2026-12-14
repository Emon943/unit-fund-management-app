import 'package:flutter/material.dart';
import 'sub_upload_page.dart';
import 'blink_text.dart';

import '../services/api_service.dart';

class BuyAdvicePage extends StatelessWidget {
  final Map<String, dynamic> response; // Laravel JSON (success, data: {...})
  final Map<String, dynamic> fallback; // BuyPage থেকে পাঠানো নিজস্ব মান

  const BuyAdvicePage({
    super.key,
    required this.response,
    this.fallback = const {},
  });

  // response['data'] Map হলে সেটা, নাহলে response নিজেই
  Map<String, dynamic> get _root {
    final d = response['data'];
    return d is Map ? Map<String, dynamic>.from(d) : response;
  }

  Map<String, dynamic> _sub(String key) {
    final v = _root[key];
    return v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
  }

  // একাধিক সম্ভাব্য মানের মধ্যে প্রথম non-empty টা
  String _pick(List<dynamic> options) {
    for (final o in options) {
      final s = o?.toString().trim() ?? '';
      if (s.isNotEmpty && s != 'null') return s;
    }
    return '-';
  }

  @override
  Widget build(BuildContext context) {
    final fund = _sub('fund_name');
    final inv = _sub('inv_info');
    final data = _sub('data');
    final existing = _sub('existing');

    final banks = (_root['fund_bank_info'] is List)
        ? (_root['fund_bank_info'] as List)
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList()
        : <Map<String, dynamic>>[];

    final qr = _pick([_root['qr_code_name']]);
    final hasQr = qr != '-';
    // Laravel response এর যে জায়গাতেই থাকুক, প্রথম পাওয়া মানটা নেবে
    final purchaseNo = _pick([
      data['PURCHASE_NO'],        // data.data.PURCHASE_NO
      _root['purchase_no'],       // data.purchase_no
      _root['PURCHASE_NO'],
      response['purchase_no'],    // top-level
      response['PURCHASE_NO'],
    ]);

    final totalStr = _pick([data['TOTAL_AMOUNT'], fallback['total']]);
    final total = double.tryParse(totalStr) ?? 0;
    final deadline = total >= 100000 ? 'Next Working Day' : 'Two Working Days';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Payment Advice'),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
        automaticallyImplyLeading: false,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration:
          BoxDecoration(border: Border.all(color: Colors.red.shade400)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Center(
                child: Text(
                  'Payment Advice\nOf\nCAPM Managed Unit Funds',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              const SizedBox(height: 8),
              const Center(
                child: Text(
                  'CAPM (Capital & Asset Portfolio Management) Company Limited\n'
                      'Safura Tower (5th Floor), 20 Kemal Ataturk Avenue\n'
                      'Banani C/A, Dhaka - 1213',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12),
                ),
              ),
              const SizedBox(height: 16),
              Text('Receipt No: ${hasQr ? qr : purchaseNo}',
                  style: const TextStyle(fontWeight: FontWeight.bold)),
              Text('Trade Date: ${_today()}',
                  style: const TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),

              _row('Fund',
                  _pick([fund['PORTFOLIO_NAME'], fallback['fund_name']])),
              _row('Investor ID',
                  _pick([data['REGISTRATION_NO'], fallback['reg_no']])),
              _row('Investor Name',
                  _pick([inv['apl_name'], fallback['apl_name']])),
              _row('Bank Name',
                  _pick([inv['appl_bank'], fallback['appl_bank']])),
              _row("Client's Bank A/C No",
                  _pick([inv['appl_ac'], fallback['appl_ac']])),
              const SizedBox(height: 12),

              _row('Requested Buy (Units)',
                  _pick([data['UNIT'], fallback['unit']])),
              _row('Rate Per Unit (Tk)',
                  _pick([data['RATE'], fallback['rate']])),
              _row('Total Amount (Tk)', totalStr),
              _row('Existing Unit', _pick([existing['TOTAL_UNITS']])),
              _row('Pending Unit (Subscribe)',
                  _pick([existing['BUY_PADDING_UNIT']])),
              _row('Total Unit', _pick([_root['total_ex']])),
              const SizedBox(height: 16),

              const Text('Advice:',
                  style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              Text('1. Please make sure payment of BDT $totalStr '
                  '& attach the deposit slip to confirm your subscription '
                  'request by 4:30 PM'),
              if (purchaseNo != '-')
                TextButton(
                  onPressed: () async {
                    final done = await Navigator.of(context).push<bool>(
                      MaterialPageRoute(
                        builder: (_) => SubUploadPage(
                          purchaseNo: purchaseNo,
                          info: {
                            'UNIT': _pick([data['UNIT'], fallback['unit']]),
                            'RATE': _pick([data['RATE'], fallback['rate']]),
                            'TOTAL_AMOUNT': totalStr,
                          },
                        ),
                      ),
                    );
                    // আপলোড সফল হলে (SubUploadPage pop(true) করে) এই পেজও বন্ধ
                    if (done == true && context.mounted) {
                      Navigator.of(context).pop();
                    }
                  },
                  child: const BlinkText(
                    'Upload bank Slip',
                    style: TextStyle(
                      color: Colors.red,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              Text('2. If the Total Payable Amount is not cleared within '
                  '$deadline, your application will be cancelled.'),
              const SizedBox(height: 12),

              if (banks.isNotEmpty) ...[
                const Text('Bank Information',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                ...banks.map((b) => Card(
                  child: ListTile(
                    title: Text(_pick([b['ACCOUNT_NAME']])),
                    subtitle: Text('A/C: ${_pick([b['ACCOUNT_NO']])}\n'
                        '${_pick([b['BANK_NAME']])} • ${_pick([b['BRANCH']])}\n'
                        'Routing: ${_pick([b['ROUTING_NO']])}'),
                  ),
                )),
                const SizedBox(height: 12),
              ],

              const Text(
                'Important Note: This Confirmation is a confidential and a legal '
                    'document of purchasing this fund. The CAPM Managed Unit Fund '
                    '(Open-End) is registered with BSEC. Unauthorised use, disclosure '
                    'or copying of this document is strictly prohibited.',
                style: TextStyle(fontSize: 11),
                textAlign: TextAlign.justify,
              ),
              const SizedBox(height: 12),

              if (hasQr)
                Center(
                  child: Image.network(
                    '${ApiService.serverUrl}/qr_code/$qr.png',
                    width: 150,
                    errorBuilder: (_, __, ___) =>
                    const Text('QR not available'),
                  ),
                ),
              const SizedBox(height: 16),

              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  // শুধু এই পেজ বন্ধ; BuyPage এরপর নিজে pop(true) করবে
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('OK'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _row(String label, String value) => Container(
    padding: const EdgeInsets.all(8),
    decoration: BoxDecoration(
        border: Border.all(color: const Color(0xFF07223A), width: .5)),
    child: Row(
      children: [
        Expanded(
            flex: 4,
            child: Text(label,
                style: const TextStyle(
                    fontWeight: FontWeight.bold, fontSize: 13))),
        Expanded(
            flex: 5,
            child: Text(value, style: const TextStyle(fontSize: 13))),
      ],
    ),
  );

  String _today() {
    const m = [
      'January', 'February', 'March', 'April', 'May', 'June', 'July',
      'August', 'September', 'October', 'November', 'December'
    ];
    final d = DateTime.now();
    return '${m[d.month - 1]} ${d.day.toString().padLeft(2, '0')}, ${d.year}';
  }
}