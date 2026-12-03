import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dashboard_widget.dart';
import 'services/api_service.dart';

// Login state
final regNoController = TextEditingController(text: '100010000156');
final passwordController = TextEditingController();

final ValueNotifier<bool> isLoading = ValueNotifier(false);
final ValueNotifier<String?> errorMessage = ValueNotifier(null);
final ValueNotifier<Map<String, dynamic>?> loggedInUser = ValueNotifier(null);

class LoginWidget extends StatelessWidget {
  LoginWidget({super.key});

  // Android emulator: use http://10.0.2.2:8000/api
  // Real device: use your computer's LAN IP, e.g. http://192.168.x.x:8000/api
  static const String baseUrl = 'http://localhost:8000/api';

  Future<void> login(BuildContext context) async {
    final regNo = regNoController.text.trim();
    final password = passwordController.text;

    if (regNo.isEmpty || password.isEmpty) {
      errorMessage.value = 'Please enter User ID and password';
      return;
    }

    errorMessage.value = null;
    isLoading.value = true;

    try {
      final response = await http
          .post(
        Uri.parse('$baseUrl/inv-login'),
        headers: {
          'Accept': 'application/json',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'regno': regNo,
          'password': password,
        }),
      )
          .timeout(const Duration(seconds: 20));

      Map<String, dynamic> responseData = {};
      try {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) responseData = decoded;
      } catch (_) {
        // Non-JSON response; handled below.
      }

      final bool success = responseData['success'] == true;

      if (response.statusCode == 200 && success) {
        final data = responseData['data'] as Map<String, dynamic>;
        final String token = data['api_token'].toString();

        // ↓ নতুন যোগ করা অংশ
        ApiService.instance.setSession(
          regNo: data['registration_no'].toString(),
          token: token,
        );

        loggedInUser.value = data;

        // TODO: Save token securely (e.g. flutter_secure_storage).
        debugPrint('Login successful for ${data['name']}');

        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Welcome ${data['name']}')),
          );

          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (_) => DashboardWidget(token: token, user: data),
            ),
          );
        }
      } else {
        errorMessage.value = responseData['message']?.toString() ??
            'Invalid User ID or password (${response.statusCode})';
      }
    } on TimeoutException {
      errorMessage.value = 'Request timed out. Please try again.';
    } catch (e, stackTrace) {
      errorMessage.value = 'Connection error: $e';
      debugPrint('Login error: $e');
      debugPrintStack(stackTrace: stackTrace);
    } finally {
      isLoading.value = false;
    }
  }

  // Optional helper for debugging connectivity.
  Future<void> checkApiConnection() async {
    try {
      final url = Uri.parse(baseUrl);
      debugPrint('API URL: $url (host: ${url.host}, port: ${url.port})');

      final response = await http.get(url);
      debugPrint('Status Code: ${response.statusCode}');
      debugPrint('Response: ${response.body}');
    } catch (e) {
      debugPrint('API Connection Failed: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Card(
              elevation: 4,
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.account_circle,
                      size: 80,
                      color: Colors.blue,
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Login',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 24),
                    TextField(
                      controller: regNoController,
                      keyboardType: TextInputType.number,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'User ID',
                        prefixIcon: Icon(Icons.person),
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: passwordController,
                      obscureText: true,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) {
                        if (!isLoading.value) login(context);
                      },
                      decoration: const InputDecoration(
                        labelText: 'Password',
                        prefixIcon: Icon(Icons.lock),
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 16),
                    ValueListenableBuilder<String?>(
                      valueListenable: errorMessage,
                      builder: (context, error, child) {
                        if (error == null) return const SizedBox.shrink();
                        return Text(
                          error,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.red),
                        );
                      },
                    ),
                    const SizedBox(height: 16),
                    ValueListenableBuilder<bool>(
                      valueListenable: isLoading,
                      builder: (context, loading, child) {
                        return SizedBox(
                          width: double.infinity,
                          height: 50,
                          child: ElevatedButton(
                            onPressed: loading ? null : () => login(context),
                            child: loading
                                ? const SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(
                                strokeWidth: 3,
                              ),
                            )
                                : const Text(
                              'LOGIN',
                              style: TextStyle(fontSize: 18),
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}