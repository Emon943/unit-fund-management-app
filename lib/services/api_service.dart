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
        if (auth && token != null) 'Authorization': 'Bearer $token', // ← যোগ করুন
      },
      body: jsonEncode(body),
    )
        .timeout(const Duration(seconds: 20));

    Map<String, dynamic> json = {};
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) json = decoded;
    } catch (_) {}

    // 'success' বা 'status', যেটাই আসুক গ্রহণ করবে
    final ok = json['success'] == true || json['status'] == true;

    if (response.statusCode != 200 || !ok) {
      throw ApiException(
          json['message']?.toString() ?? 'Request failed (${response.statusCode})');
    }
    return json;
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


}