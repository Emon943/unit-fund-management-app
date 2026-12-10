import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../services/api_service.dart';

/// Laravel এর "Please complete your Subscription process" পেজের Flutter রূপ
class SubUploadPage extends StatefulWidget {
  final String purchaseNo;
  const SubUploadPage({super.key, required this.purchaseNo});

  @override
  State<SubUploadPage> createState() => _SubUploadPageState();
}

class _SubUploadPageState extends State<SubUploadPage> {
  Map<String, dynamic> _d = {};
  bool _loading = true;
  String? _error;

  PlatformFile? _file;
  bool _uploading = false;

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
      final d = await ApiService.instance.getSubUpload(widget.purchaseNo);
      if (!mounted) return;
      setState(() {
        _d = d;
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

  String _s(String key) => (_d[key] ?? '').toString();

  Future<void> _pickFile() async {
    final res = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['jpg', 'jpeg', 'png', 'pdf'],
      withData: true, // bytes সরাসরি পাওয়া যাবে (web/desktop/mobile সব জায়গায়)
    );
    if (res != null && res.files.isNotEmpty) {
      setState(() => _file = res.files.first);
    }
  }

  void _snack(String msg, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: error ? Colors.red : null,
    ));
  }

  Future<void> _submit() async {
    final f = _file;
    if (f == null || f.bytes == null) {
      _snack('Please select your bank slip', error: true);
      return;
    }

    setState(() => _uploading = true);
    try {
      // Blade এর hidden field গুলো হুবহু একই নামে
      await ApiService.instance.uploadSubSlip(
        fields: {
          'id_no': _s('PURCHASE_PERSON_ID'),
          'PURCHASE_NO': _s('PURCHASE_NO').isEmpty
              ? widget.purchaseNo
              : _s('PURCHASE_NO'),
          'SC_ID': _s('SALESCENTER_ID'),
          'fund': _s('SPONSOR_ID'),
          'MODE_PAY': _s('MODE_PAY'),
          'BCPODDTC_DATE': _s('BCPODDTC_DATE'),
          'BCPODDTC_NO': _s('BCPODDTC_NO'),
          'BANK': _s('BANK'),
          'INVESTOR_TYPE': _s('INVESTOR_TYPE'),
          'date': _s('created_at'),
          'quantity': _s('UNIT'),
          'BUYRATE': _s('RATE'),
          'TOTALAMOUNT': _s('TOTAL_AMOUNT'),
        },
        bytes: f.bytes!,
        filename: f.name,
      );
      if (!mounted) return;
      _snack('Subscription process completed successfully');
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _uploading = false);
      _snack(e.toString(), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(
        title: const Text('Upload Bank Slip'),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(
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
      )
          : _body(),
    );
  }

  Widget _body() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: Card(
            elevation: 3,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Please complete your Subscription process',
                    style:
                    TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                  const SizedBox(height: 16),
                  _readonly('Unit', _s('UNIT')),
                  const SizedBox(height: 12),
                  _readonly('Rate', _s('RATE')),
                  const SizedBox(height: 12),
                  _readonly('Total Amount', _s('TOTAL_AMOUNT')),
                  const SizedBox(height: 20),

                  const Text('Upload Bank Slip',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _uploading ? null : _pickFile,
                    icon: const Icon(Icons.attach_file),
                    label: Text(_file == null
                        ? 'Choose file (jpg, png, pdf)'
                        : _file!.name),
                  ),
                  const SizedBox(height: 24),

                  ElevatedButton(
                    onPressed: _uploading ? null : _submit,
                    child: _uploading
                        ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                        : const Text('Complete Process'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _readonly(String label, String value) => InputDecorator(
    decoration: InputDecoration(
      labelText: label,
      border: const OutlineInputBorder(),
    ),
    child: Text(value.isEmpty ? '-' : value),
  );
}