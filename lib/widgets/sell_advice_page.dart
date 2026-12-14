import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import '../services/api_service.dart';

/// Laravel এর sell_print_inv (Surrender Acknowledgement) এর Flutter রূপ
class SellAdvicePage extends StatelessWidget {
  final Map<String, dynamic> response; // Laravel JSON (success, data: {...})
  final Map<String, dynamic> fallback; // SellPage থেকে পাঠানো নিজস্ব মান

  const SellAdvicePage({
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

    final qr = _pick([_root['qr_code_name']]);
    final hasQr = qr != '-';
    final qrB64 = _pick([_root['qr_base64']]);
    final hasQrB64 = qrB64 != '-';
    final saleNo = _pick([_root['sale_no'], data['SALE_NO']]);

    final fundName = _pick([fund['PORTFOLIO_NAME'], fallback['fund_name']]);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Surrender Acknowledgement'),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
        automaticallyImplyLeading: false,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                  border: Border.all(color: Colors.red.shade400)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Center(
                    child: Text(
                      'Surrender Acknowledgement\nOf\nCAPM Managed Unit Funds',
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
                  Text('Receipt No: ${hasQr ? qr : saleNo}',
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  Text('Trade Date: ${_today()}',
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),

                  _row('Fund', fundName),
                  _row('Investor ID',
                      _pick([data['REGISTRATION_NO'], fallback['reg_no']])),
                  _row('Investor Name',
                      _pick([inv['apl_name'], fallback['apl_name']])),
                  _row('Bank Name',
                      _pick([inv['appl_bank'], fallback['appl_bank']])),
                  _row("Client's Bank A/C No",
                      _pick([inv['appl_ac'], fallback['appl_ac']])),
                  const SizedBox(height: 12),

                  _row('Requested Sell (No. of Units)',
                      _pick([data['UNIT'], fallback['unit']])),
                  _row('Rate Per Unit (Tk)',
                      _pick([data['RATE'], fallback['rate']])),
                  _row('Total Amount (Tk)',
                      _pick([data['TOTAL_AMOUNT'], fallback['total']])),
                  _row('Existing Unit', _pick([_root['existing_unit']])),
                  _row('Pending Unit',
                      _pick([existing['SELL_PADDING_UNIT']])),
                  _row('Total Unit', _pick([_root['totalunit']])),
                  const SizedBox(height: 16),

                  Text(
                    'Important Note: This Confirmation is a confidential and a '
                        'legal document of surrendering $fundName. The CAPM Managed '
                        'Unit Fund (Open-End) is a non-exchange trade fund registered '
                        'with Bangladesh Securities and Exchange Commission (BSEC), '
                        'under Bangladesh Securities and Exchange Commission (Mutual '
                        'Fund) Rules, 2001. Unauthorised use, disclosure or copying '
                        'of this document is strictly prohibited and may be unlawful.',
                    style: const TextStyle(fontSize: 11),
                    textAlign: TextAlign.justify,
                  ),
                  const SizedBox(height: 12),

                  if (hasQrB64)
                    Center(
                      child: Image.memory(
                        base64Decode(qrB64),
                        width: 150,
                        errorBuilder: (_, __, ___) =>
                        const Text('QR not available'),
                      ),
                    )
                  else if (hasQr)
                    Center(
                      child: Image.network(
                        '${ApiService.serverUrl}/qr_code/sell/$qr.png',
                        width: 150,
                        errorBuilder: (_, err, __) {
                          debugPrint('QR load error: $err');
                          return const Text('QR not available');
                        },
                      ),
                    ),
                  const SizedBox(height: 16),

                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      // শুধু এই পেজ বন্ধ; SellPage এরপর নিজে pop(true) করবে
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('OK'),
                    ),
                  ),
                ],
              ),
            ),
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