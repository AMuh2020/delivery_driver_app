import 'package:delivery_driver_app/pages/home_page.dart';
import 'package:flutter/material.dart';
import 'package:delivery_driver_app/services/auth_api_service.dart';

class LoginPage extends StatefulWidget {
  final VoidCallback? onTap;
  const LoginPage({
    super.key,
    this.onTap,
  });

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final TextEditingController _phoneNumberController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final _authApiService = AuthApiService();

  void initState() {
    super.initState();
    // You can initialize any data or state here if needed
  }

  void login(String phoneNumber, String password) async {
    try {
      await _authApiService.login(phoneNumber,password);

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => const HomePage(),
        ),
      );
    } catch (e) {
      print('${e}');
    }
    
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Login'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            TextField(
              controller: _phoneNumberController,
              decoration: const InputDecoration(labelText: 'Phone Number'),
              keyboardType: TextInputType.phone,
            ),
            TextField(
              controller: _passwordController,
              decoration: const InputDecoration(labelText: 'Password'),
              obscureText: true,
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: () {
                // Handle login logic here
                print('Phone Number: ${_phoneNumberController.text}');
                print('Password: ${_passwordController.text}');
                login(_phoneNumberController.text,_passwordController.text);
              },
              child: const Text('Login'),
            ),
          ],
        ),
      ),
    );
  }
}