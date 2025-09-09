import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:listener_app/CreateAccountScreen.dart';
import 'package:listener_app/ReadyToAccept.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

class EmailLoginPage extends StatefulWidget {
  @override
  _EmailLoginPageState createState() => _EmailLoginPageState();
}

class _EmailLoginPageState extends State<EmailLoginPage> {
  final _emailController = TextEditingController(text: "");
  final _passwordController = TextEditingController(text: "");
  final FirebaseAuth _auth = FirebaseAuth.instance;
  String? _error;

  Future<void> login() async {
    try {
      final UserCredential userCredential = await _auth
          .signInWithEmailAndPassword(
            email: _emailController.text.trim(),
            password: _passwordController.text.trim(),
          );
      print("✅ Logged in: ${userCredential.user?.email}");
      setState(() => _error = null);
      String? fcmToken = await FirebaseMessaging.instance.getToken();
      print("Token $fcmToken");
      if (fcmToken != null) {
        await _setupTokenRefresh(fcmToken);
      }
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => ReadyToAccept()),
      );
    } on FirebaseAuthException catch (e) {
      print("❌ Login error: ${e.message}");
      setState(() => _error = e.message);
    }
  }

  Future<void> _setupTokenRefresh(String newToken) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      await FirebaseFirestore.instance.collection('users').doc(user.uid).update(
        {'fcmToken': newToken},
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text("Login")),
      body: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          children: [
            TextField(
              controller: _emailController,
              decoration: InputDecoration(labelText: "Email"),
            ),
            TextField(
              controller: _passwordController,
              obscureText: true,
              decoration: InputDecoration(labelText: "Password"),
            ),
            if (_error != null)
              Text(_error!, style: TextStyle(color: Colors.red)),
            SizedBox(height: 20),
            ElevatedButton(onPressed: login, child: Text("Login")),
            GestureDetector(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => CreateAccountScreen(),
                  ),
                );
              },
              child: Text(
                "Register",
                style: TextStyle(
                  color: Colors.blue,
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
