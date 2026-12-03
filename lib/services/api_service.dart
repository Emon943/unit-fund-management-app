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

  // ---------- এখানে প্রতিটা API-র জন্য একটা মেথড API Service----------

  Future<List<Map<String, dynamic>>> getFundRates() async {
    final json = await post('capm-fund-rate');
    return _asList(json['data']);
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
}