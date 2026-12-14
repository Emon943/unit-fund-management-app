import 'package:flutter/material.dart';

import '../services/api_service.dart';
import 'sub_upload_page.dart';

/// Laravel এর "Incomplete Subscription List" এর Flutter রূপ
/// (ড্যাশবোর্ডের ভেতরে বসানোর জন্য, তাই Scaffold নেই)
class IncompleteListView extends StatefulWidget {
  const IncompleteListView({super.key});

  @override
  State<IncompleteListView> createState() => _IncompleteListViewState();
}

class _IncompleteListViewState extends State<IncompleteListView> {
  List<Map<String, dynamic>> _rows = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final rows = await ApiService.instance.getIncompleteList();
      if (!mounted) return;
      setState(() {
        _rows = rows;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  String _s(Map<String, dynamic> m, String k) => (m[k] ?? '').toString();

  // Blade এর groupBy('PRO_REG_ID') এর মতো, ক্রম বজায় রেখে
  Map<String, List<Map<String, dynamic>>> get _grouped {
    final out = <String, List<Map<String, dynamic>>>{};
    for (final r in _rows) {
      out.putIfAbsent(_s(r, 'PRO_REG_ID'), () => []).add(r);
    }
    return out;
  }

  // "2026-12-10 14:30:00" → "10-Dec-2026"
  String _fmtDate(String raw) {
    final d = DateTime.tryParse(raw.replaceFirst(' ', 'T'));
    if (d == null) return raw.isEmpty ? '-' : raw;
    const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug',
      'Sep', 'Oct', 'Nov', 'Dec'];
    return '${d.day.toString().padLeft(2, '0')}-${m[d.month - 1]}-${d.year}';
  }

  Future<void> _openUpload(Map<String, dynamic> r) async {
    final done = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => SubUploadPage(
          purchaseNo: _s(r, 'PURCHASE_NO'),
          info: {
            'UNIT': _s(r, 'UNIT'),
            'RATE': _s(r, 'RATE'),
            'TOTAL_AMOUNT': _s(r, 'TOTAL_AMOUNT'),
          },
        ),
      ),
    );
    // আপলোড সফল হলে তালিকা রিফ্রেশ (ওই row আর থাকবে না)
    if (done == true && mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.all(48),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_error != null) return _errorView();
    return _list();
  }

  Widget _errorView() => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(_error!,
              style: const TextStyle(color: Colors.red),
              textAlign: TextAlign.center),
          const SizedBox(height: 12),
          ElevatedButton.icon(
            onPressed: _load,
            icon: const Icon(Icons.refresh),
            label: const Text('Retry'),
          ),
        ],
      ),
    ),
  );

  Widget _list() {
    if (_rows.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(48),
        child: Center(child: Text('No incomplete subscription found')),
      );
    }

    final groups = _grouped.values.toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(bottom: 8),
          child: Text('Upload Bank slip for Complete Subscription',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
        ),
        for (final g in groups) ...[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Text('Portfolio: ${_s(g.first, 'PORTFOLIO_NAME')}',
                style: const TextStyle(
                    color: Color(0xFF2B8A78),
                    fontWeight: FontWeight.w600,
                    fontSize: 15)),
          ),
          for (final r in g) _card(r),
          const Divider(color: Color(0xFF2B8A78)),
        ],
      ],
    );
  }

  Widget _card(Map<String, dynamic> r) {
    final date = _fmtDate(_s(r, 'created_at'));

    Widget line(String l, String v) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
              width: 130,
              child: Text(l,
                  style: const TextStyle(fontWeight: FontWeight.w600))),
          Expanded(child: Text(v.isEmpty ? '-' : v)),
        ],
      ),
    );

    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                children: [
                  line('Last Upload Time', '$date 4:30 PM'),
                  line('Unit', _s(r, 'UNIT')),
                  line('Rate', _s(r, 'RATE')),
                  line('Total Amount', _s(r, 'TOTAL_AMOUNT')),
                  line('Transaction No',
                      '${_s(r, 'PURCHASE_PERSON_ID')}${_s(r, 'PURCHASE_NO')}'),
                  line('Subscription Date', date),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Upload Bank slip',
              icon: const Icon(Icons.upload_file, color: Colors.blue),
              onPressed: () => _openUpload(r),
            ),
          ],
        ),
      ),
    );
  }
}