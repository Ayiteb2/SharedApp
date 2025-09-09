import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:my_test_app/CallerHomePage.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:firebase_messaging/firebase_messaging.dart';

class EmailVerificationScreen extends StatefulWidget {
  final String email;
  final String password;
  final String name; // New: Pass name to the verification screen

  const EmailVerificationScreen({
    super.key,
    required this.email,
    required this.password,
    required this.name, // New: Require name
  });

  @override
  _EmailVerificationScreenState createState() => _EmailVerificationScreenState();
}

class _EmailVerificationScreenState extends State<EmailVerificationScreen> {
  final TextEditingController _codeController = TextEditingController();
  bool _isLoading = false;
  String? _errorMessage;

  Future<void> _verifyCode() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final String enteredEmail = widget.email;
    final String enteredCode = _codeController.text.trim();

    if (enteredEmail.isEmpty || enteredCode.isEmpty) {
      setState(() {
        _errorMessage = 'Email or code field is empty in the app.';
        _isLoading = false;
      });
      return;
    }

    try {
      final HttpsCallable callable = FirebaseFunctions.instance.httpsCallable(
        'verifyCode',
      );
      final response = await callable.call({
        'email': enteredEmail,
        'code': enteredCode,
      });

      if (response.data['success'] == true) {
        // Code verified successfully! Now log in the user and create Firestore document.
        final UserCredential userCredential = await FirebaseAuth.instance
            .signInWithEmailAndPassword(
              email: widget.email,
              password: widget.password,
            );
        
        // --- NEW: Create the Firestore user document here, after successful verification ---
        await FirebaseFirestore.instance.collection('users').doc(userCredential.user!.uid).set({
          'name': widget.name,
          'email': widget.email,
          'role': 'caller',
          'uid': userCredential.user!.uid,
          'fcmToken': '', // We'll update this below
          'timestamp': FieldValue.serverTimestamp(),
          'isVerified': true, // User is now verified
        });

        // Update FCM token after successful verification and login
        String? fcmToken = await FirebaseMessaging.instance.getToken();
        if (fcmToken != null && userCredential.user != null) {
          await FirebaseFirestore.instance
              .collection('users')
              .doc(userCredential.user!.uid)
              .update({'fcmToken': fcmToken});
          print("✅ FCM token updated after verification login.");
        }

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Email verified! You are now logged in.')),
        );

        // Navigate to the post-login screen
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => const CallerHomePage(),
          ),
        );
      } else {
        setState(() {
          _errorMessage = response.data['message'] ?? 'Failed to verify code.';
        });
      }
    } on FirebaseFunctionsException catch (e) {
      print('Firebase Functions Error: ${e.code} - ${e.message}');
      setState(() {
        _errorMessage = e.message ?? 'An error occurred during verification.';
      });
    } catch (e) {
      print('General Error: $e');
      setState(() {
        _errorMessage = 'An unexpected error occurred. Please try again.';
      });
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  // Function to resend the verification code
  Future<void> _resendCode() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final HttpsCallable callable = FirebaseFunctions.instance.httpsCallable(
        'sendVerificationCode',
      );
      final response = await callable.call(<String, dynamic>{'email': widget.email});

      if (response.data['success'] == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('New verification code sent to ${widget.email}'),
          ),
        );
      } else {
        setState(() {
          _errorMessage = response.data['message'] ?? 'Failed to resend code.';
        });
      }
    } on FirebaseFunctionsException catch (e) {
      print('Firebase Functions Error: ${e.code} - ${e.message}');
      setState(() {
        _errorMessage = e.message ?? 'An error occurred while resending the code.';
      });
    } catch (e) {
      print('General Error: $e');
      setState(() {
        _errorMessage = 'Error resending code: ${e.toString()}';
      });
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Verify Your Email')),
      body: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'A verification code has been sent to ${widget.email}. Please enter it below:',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16),
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _codeController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Verification Code',
                border: OutlineInputBorder(),
              ),
            ),
            if (_errorMessage != null)
              Padding(
                padding: const EdgeInsets.only(top: 10.0),
                child: Text(
                  _errorMessage!,
                  style: const TextStyle(color: Colors.red),
                  textAlign: TextAlign.center,
                ),
              ),
            const SizedBox(height: 20),
            _isLoading
                ? const CircularProgressIndicator()
                : Column(
                    children: [
                      ElevatedButton(
                        onPressed: _verifyCode,
                        child: const Text('Verify Code'),
                      ),
                      TextButton(
                        onPressed: _resendCode,
                        child: const Text('Resend Code'),
                      ),
                    ],
                  ),
          ],
        ),
      ),
    );
  }
}