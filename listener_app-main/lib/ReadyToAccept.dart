import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'EmailLoginPage.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class ReadyToAccept extends StatefulWidget {
  const ReadyToAccept({super.key});

  @override
  State<ReadyToAccept> createState() => _ReadyToAcceptState();
}

class _ReadyToAcceptState extends State<ReadyToAccept> {
  final _firestore = FirebaseFirestore.instance;

  @override
  void initState() {
    super.initState();

    _setupTokenRefresh();
  }

  void _setupTokenRefresh() {
    FirebaseMessaging.instance.onTokenRefresh.listen((newToken) async {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        await _firestore.collection('users').doc(user.uid).update({
          'fcmToken': newToken,
        });
      }
    });
  }

  void _logout(BuildContext context) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      try {
        // ✅ Sign out from Firebase
        FirebaseMessaging.instance.deleteToken();
        await FirebaseAuth.instance.signOut();
      } catch (e) {
        print("❌ Error during sign out: $e");
      }
    }

    // ✅ Navigate to login page
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => EmailLoginPage()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(title: const Text("Call Status"), centerTitle: true),
      body: const Center(
        child: Text(
          '📞 Ready to accept call',
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: Colors.green,
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: ElevatedButton(
          onPressed: () => _logout(context),
          child: Text("Log Out"),
        ),
      ),
    );
  }
}
