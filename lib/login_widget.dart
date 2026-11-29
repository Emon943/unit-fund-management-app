
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '--dashboard_widget.dart';




// Login state
final emailController =
TextEditingController(text: 'motiur@capmbd.com');

final passwordController =
TextEditingController();

final ValueNotifier<bool> isLoading = ValueNotifier(false);

final ValueNotifier<String?> errorMessage = ValueNotifier(null);

final ValueNotifier<Map<String, dynamic>?> loggedInUser =
ValueNotifier(null);

class LoginWidget extends StatelessWidget {
  LoginWidget({super.key});

  static const String baseUrl =
      'http://localhost:8000/api';

  Future<void> login(BuildContext context) async {
    errorMessage.value = null;
    isLoading.value = true;

    try {
      final response = await http.post(
        Uri.parse('$baseUrl/login'),
        headers: {
          'Accept': 'application/json',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'email': emailController.text.trim(),
          'password': passwordController.text,
        }),
      );

      final responseData = jsonDecode(response.body);

      if (response.statusCode == 200) {
        final String token = responseData['token'];

        final Map<String, dynamic> user =
        responseData['user'];

        loggedInUser.value = user;

        // TODO: Save token securely.
        debugPrint('Login successful');
        debugPrint('Token: $token');
        debugPrint('User: ${user['name']}');

        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Welcome ${user['name']}')),
          );

          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (_) => DashboardWidget(token: token, user: user),
            ),
          );
        }
      } else {
        errorMessage.value =
            responseData['message'] ??
                'Invalid email or password';
      }
    } catch (e, stackTrace) {
      errorMessage.value = 'Connection error: $e';

      debugPrint('Login error: $e');
      debugPrintStack(stackTrace: stackTrace);
    } finally {
      isLoading.value = false;
    }


    Future<void> checkApiConnection() async {
      try {
        final url = Uri.parse(baseUrl);

        debugPrint('API URL: $url');
        debugPrint('Host: ${url.host}');
        debugPrint('Port: ${url.port}');

        final response = await http.get(url);

        debugPrint('Status Code: ${response.statusCode}');
        debugPrint('Response: ${response.body}');

      } catch (e) {
        debugPrint('API Connection Failed: $e');
      }
    }

  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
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
                    controller: emailController,
                    keyboardType:
                    TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Email',
                      prefixIcon: Icon(Icons.email),
                      border: OutlineInputBorder(),
                    ),
                  ),

                  const SizedBox(height: 16),

                  TextField(
                    controller: passwordController,
                    obscureText: true,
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
                      if (error == null) {
                        return const SizedBox.shrink();
                      }

                      return Text(
                        error,
                        style: const TextStyle(
                          color: Colors.red,
                        ),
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
                          onPressed: loading
                              ? null
                              : () => login(context),
                          child: loading
                              ? const CircularProgressIndicator()
                              : const Text(
                            'LOGIN',
                            style: TextStyle(
                              fontSize: 18,
                            ),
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
    );
  }
}
