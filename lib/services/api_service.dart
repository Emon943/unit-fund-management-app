import 'dart:async';
import 'dart:convert';
import '../investor_login_widget.dart';

import 'package:http/http.dart' as http;

class ApiException implements Exception {
  final String message;
  ApiException(this.message);
  @override
  String toString() => message;
}

class ApiService {
  ApiService._();
  static final ApiService instance = ApiService._();

  // Android emulator: http://10.0.2.2:8000/api
  // Real device: http://192.168.x.x:8000/api
  static const String baseUrl = 'http://localhost:8000/api';
  // 'http://localhost:8000/api' → 'http://localhost:8000'
  static String get serverUrl => baseUrl.replaceFirst(RegExp(r'/api/?$'), '');

  String? regNo;
  String? token;

  bool get isLoggedIn => regNo != null && token != null;

  /// লগইনের পর একবার কল করুন
  void setSession({required String regNo, required String token}) {
    this.regNo = regNo;
    this.token = token;
  }

  void clearSession() {
    regNo = null;
    token = null;
  }

  /// regno + api_token নিজে থেকেই body-তে যোগ হয়ে যাবে
  Future<Map<String, dynamic>> post(
      String endpoint, {
        Map<String, dynamic> extra = const {},
        bool auth = true,
      }) async {
    final body = <String, dynamic>{
      if (auth) 'regno': regNo,
      if (auth) 'api_token': token,
      ...extra,
    };

    final response = await http
        .post(
      Uri.parse('$baseUrl/$endpoint'),

      headers: {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
        if (auth && regNo != null) 'REGISTRATION_NO': regNo!,
        if (auth && token != null) 'api_token': token!,
        if (auth && token != null) 'Authorization': 'Bearer $token',
      },

      body: jsonEncode(body),
    )
        .timeout(const Duration(seconds: 20));

    Map<String, dynamic> result = {};
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) result = decoded;
    } catch (_) {}

    // 'success' বা 'status', যেটাই আসুক গ্রহণ করবে
    bool truthy(dynamic v) =>
        v == true ||
            v == 1 ||
            v == '1' ||
            v == 'true' ||
            v == 'success' ||
            v == 'ok';

    final ok = truthy(result['success']) || truthy(result['status']);
    final httpOk = response.statusCode >= 200 && response.statusCode < 300;

    if (!httpOk || !ok) {
      String msg = result['message']?.toString() ??
          'Request failed (${response.statusCode})';

      // Laravel validation এর ফিল্ডভিত্তিক error থাকলে দেখাও
      final errors = result['errors'];
      if (errors is Map && errors.isNotEmpty) {
        final details = errors.entries.map((e) {
          final v = e.value;
          return '${e.key}: ${v is List ? v.join(', ') : v}';
        }).join('\n');
        msg = '$msg\n$details';
      }
      throw ApiException(msg);
    }
    return result;
    }



  // inv-dashboard একবারই call হবে; rates ও portfolios দুটোই এখান থেকে আসে
  Future<Map<String, dynamic>>? _dashFuture;

  Future<Map<String, dynamic>> _getInvDashboard() async {
    _dashFuture ??= post('inv-dashboard');
    try {
      return await _dashFuture!;
    } catch (_) {
      _dashFuture = null; // error হলে Retry তে আবার call হবে
      rethrow;
    }
  }

  Future<List<Map<String, dynamic>>> getFundRates() async {
    final json = await _getInvDashboard();
    final data = json['data'];
    if (data is! Map || data['rates'] == null) return [];
    return _asList(data['rates']);
  }

  Future<List<Map<String, dynamic>>> getPortfolios() async {
    final json = await _getInvDashboard();
    final data = json['data'];
    if (data is! Map || data['portfolios'] == null) return [];
    return _asList(data['portfolios']);
  }


// Subscription Report API
  Future<Map<String, List<Map<String, dynamic>>>>
  getSubscriptionReport() async {

    final json = await post('sub_rpt');

    final data = (json['data'] is Map<String, dynamic>)
        ? json['data'] as Map<String, dynamic>
        : <String, dynamic>{};

    return {
      'approve': _asList(data['approve']),
      'disapprove': _asList(data['disapprove']),
      'pending': _asList(data['pending']),
    };

  }


  /// Surrender report: {approve: [...], disapprove: [...], pending: [...]}
  Future<Map<String, List<Map<String, dynamic>>>> getSurrenderReport() async {
    final json = await post('sur_rpt');
    final data = (json['data'] is Map<String, dynamic>)
        ? json['data'] as Map<String, dynamic>
        : <String, dynamic>{};

    return {
      'approve': _asList(data['approve']),
      'disapprove': _asList(data['disapprove']),
      'pending': _asList(data['pending']),
    };
  }

  List<Map<String, dynamic>> _asList(dynamic data) {
    if (data is List) return data.whereType<Map<String, dynamic>>().toList();
    if (data is Map<String, dynamic>) return [data];
    return [];
  }


  /// GET /api/buy_sell_rate/{fundId}/{regId}?regno=..&api_token=..
  Future<List<Map<String, dynamic>>> getBuySellRate(int fundId) async {
    final uri = Uri.parse('$baseUrl/buy_sell_rate/$fundId/$regNo').replace(
      queryParameters: {
        'regno': regNo ?? '',
        'api_token': token ?? '',
      },
    );

    final response = await http.get(
      uri,
      headers: {
        'Accept': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      },
    ).timeout(const Duration(seconds: 20));

    dynamic decoded;
    try {
      decoded = jsonDecode(response.body);
    } catch (_) {}

    if (response.statusCode != 200) {
      // সার্ভারের message থাকলে সেটাই দেখাবে, ডিবাগে সুবিধা
      final msg = (decoded is Map ? decoded['message'] : null)?.toString();
      throw ApiException(
          msg ?? 'Request failed (${response.statusCode})');
    }

    // সরাসরি array, অথবা {data: [...]}
    if (decoded is Map<String, dynamic> && decoded.containsKey('data')) {
      decoded = decoded['data'];
    }
    return _asList(decoded);
  }




  /// GET /api/buy_rate/{fundId}  →  [{BUY_RATE: ..}]
  Future<List<Map<String, dynamic>>> getBuyRate(int fundId) async {
    final uri = Uri.parse('$baseUrl/buy_rate/$fundId').replace(
      queryParameters: {'regno': regNo ?? '', 'api_token': token ?? ''},
    );

    final response = await http.get(
      uri,
      headers: {
        'Accept': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      },
    ).timeout(const Duration(seconds: 20));

    dynamic decoded;
    try {
      decoded = jsonDecode(response.body);
    } catch (_) {}

    if (response.statusCode != 200) {
      final msg = (decoded is Map ? decoded['message'] : null)?.toString();
      throw ApiException(msg ?? 'Request failed (${response.statusCode})');
    }
    if (decoded is Map<String, dynamic> && decoded.containsKey('data')) {
      decoded = decoded['data'];
    }
    return _asList(decoded);
  }


  /// GET /api/sell_rate/{fundId}  →  [{SELL_RATE: ..}]
  Future<List<Map<String, dynamic>>> getSellRate(int fundId) async {
    final decoded = await _getJson('sell_rate/$fundId');
    return _asList(decoded is Map<String, dynamic> && decoded.containsKey('data')
        ? decoded['data']
        : decoded);
  }

  /// GET /api/sell/{regNo}/{fundId}  →  {total_immature_unit: .., rem: ..}
  /// (Laravel এর invSell রুট; Immature ও Remaining units এখান থেকে আসে)
  Future<Map<String, dynamic>> getSellInfo(int fundId) async {
    final decoded = await _getJson('sell/$regNo/$fundId');
    final data = (decoded is Map<String, dynamic> && decoded['data'] is Map)
        ? decoded['data']
        : decoded;
    return data is Map<String, dynamic> ? data : <String, dynamic>{};
  }

  /// সাধারণ GET helper (regno + api_token query-তে যায়)
  Future<dynamic> _getJson(String path) async {
    final uri = Uri.parse('$baseUrl/$path').replace(
      queryParameters: {'regno': regNo ?? '', 'api_token': token ?? ''},
    );

    final response = await http.get(
      uri,
      headers: {
        'Accept': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      },
    ).timeout(const Duration(seconds: 20));

    dynamic decoded;
    try {
      decoded = jsonDecode(response.body);
    } catch (_) {}

    if (response.statusCode != 200) {
      final msg = (decoded is Map ? decoded['message'] : null)?.toString();
      throw ApiException(msg ?? 'Request failed (${response.statusCode})');
    }
    return decoded;
  }





  /// GET /api/sub-upload/{purchaseNo}  →  unit_purchase row
  Future<Map<String, dynamic>> getSubUpload(String purchaseNo) async {
    final uri = Uri.parse('$baseUrl/sub-upload/$purchaseNo').replace(
      queryParameters: {'regno': regNo ?? '', 'api_token': token ?? ''},
    );

    final response = await http.get(
      uri,
      headers: {
        'Accept': 'application/json',
        if (regNo != null) 'regno': regNo!,
        if (token != null) 'Authorization': 'Bearer $token',
      },
    ).timeout(const Duration(seconds: 20));

    dynamic decoded;
    try {
      decoded = jsonDecode(response.body);
    } catch (_) {}

    if (response.statusCode != 200) {
      final msg = (decoded is Map ? decoded['message'] : null)?.toString();
      throw ApiException(msg ?? 'Request failed (${response.statusCode})');
    }
    if (decoded is Map<String, dynamic> && decoded['data'] is Map) {
      decoded = decoded['data'];
    }
    return decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};
  }

  /// POST (multipart) /api/subcription-slip/upload
  Future<Map<String, dynamic>> uploadSubSlip({
    required Map<String, String> fields,
    required List<int> bytes,
    required String filename,
  }) async {
    final req = http.MultipartRequest(
      'POST',
      Uri.parse('$baseUrl/subcription-slip/upload'),
    );
    req.headers.addAll({
      'Accept': 'application/json',
      if (regNo != null) 'regno': regNo!,
      if (token != null) 'Authorization': 'Bearer $token',
    });
    req.fields.addAll({
      'regno': regNo ?? '',
      'api_token': token ?? '',
      ...fields,
    });
    req.files.add(http.MultipartFile.fromBytes(
      'bank_slip',
      bytes,
      filename: filename,
    ));

    final streamed = await req.send().timeout(const Duration(seconds: 60));
    final response = await http.Response.fromStream(streamed);

    Map<String, dynamic> result = {};
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) result = decoded;
    } catch (_) {}

    bool truthy(dynamic v) =>
        v == true || v == 1 || v == '1' || v == 'true' || v == 'success';
    final ok = truthy(result['success']) || truthy(result['status']);
    final httpOk = response.statusCode >= 200 && response.statusCode < 300;

    if (!httpOk || !ok) {
      String msg = result['message']?.toString() ??
          'Upload failed (${response.statusCode})';
      final errors = result['errors'];
      if (errors is Map && errors.isNotEmpty) {
        msg = '$msg\n${errors.entries.map((e) {
          final v = e.value;
          return '${e.key}: ${v is List ? v.join(', ') : v}';
        }).join('\n')}';
      }
      throw ApiException(msg);
    }
    return result;
  }


  /// GET /api/incomplete-list  →  [{UNIT, RATE, TOTAL_AMOUNT, PURCHASE_NO, ...}]
  Future<List<Map<String, dynamic>>> getIncompleteList() async {
    final uri = Uri.parse('$baseUrl/incomplete-list').replace(
      queryParameters: {'regno': regNo ?? '', 'api_token': token ?? ''},
    );

    final response = await http.get(
      uri,
      headers: {
        'Accept': 'application/json',
        if (regNo != null) 'regno': regNo!,
        if (token != null) 'Authorization': 'Bearer $token',
      },
    ).timeout(const Duration(seconds: 20));

    dynamic decoded;
    try {
      decoded = jsonDecode(response.body);
    } catch (_) {}

    if (response.statusCode != 200) {
      final msg = (decoded is Map ? decoded['message'] : null)?.toString();
      throw ApiException(msg ?? 'Request failed (${response.statusCode})');
    }
    if (decoded is Map<String, dynamic> && decoded.containsKey('data')) {
      decoded = decoded['data'];
    }
    return _asList(decoded);
  }



  /// POST /api/holding-download/{fundId}/{regNo}/{clientName}
  /// সার্ভার ফাইল বানিয়ে {success:true, data:{download_url:..}} ফেরত দেবে
  Future<String> getHoldingDownloadUrl(int fundId, String clientName) async {
    final uri = Uri.parse(
      '$baseUrl/holding-download/$fundId/$regNo/${Uri.encodeComponent(clientName)}',
    );

    final response = await http
        .post(
      uri,
      headers: {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
        if (regNo != null) 'regno': regNo!,
        if (regNo != null) 'REGISTRATION_NO': regNo!,
        if (token != null) 'Authorization': 'Bearer $token',
      },
      body: jsonEncode({'regno': regNo, 'api_token': token}),
    )
        .timeout(const Duration(seconds: 60));

    Map<String, dynamic> result = {};
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) result = decoded;
    } catch (_) {
      throw ApiException(
          'Server did not return JSON. getDown must return a download_url.');
    }

    final httpOk = response.statusCode >= 200 && response.statusCode < 300;
    if (!httpOk || result['success'] != true) {
      throw ApiException(
          result['message']?.toString() ?? 'Download failed (${response.statusCode})');
    }

    final data = result['data'];
    final url = (data is Map ? data['download_url'] : null) ??
        result['download_url'] ??
        result['url'];
    if (url == null || url.toString().isEmpty) {
      throw ApiException('Download link not found in response');
    }
    return url.toString();
  }


}