import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:my_test_app/CallerHomePage.dart';

class SmsVerificationScreen extends StatefulWidget {
  final String phoneNumber;
  final String name;
  final String verificationId; // New: Pass the verificationId here

  const SmsVerificationScreen({
    super.key,
    required this.phoneNumber,
    required this.name,
    required this.verificationId,
  });

  @override
  _SmsVerificationScreenState createState() => _SmsVerificationScreenState();
}

class _SmsVerificationScreenState extends State<SmsVerificationScreen> {
  final TextEditingController _codeController = TextEditingController();
  final FirebaseAuth _auth = FirebaseAuth.instance;
  bool _isLoading = false;
  String? _errorMessage;

  Future<void> _verifySmsCode() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      // 1. Create a PhoneAuthCredential with the verification ID and the SMS code
      final PhoneAuthCredential credential = PhoneAuthProvider.credential(
        verificationId: widget.verificationId,
        smsCode: _codeController.text.trim(),
      );

      // 2. Sign the user in with the credential. This handles both verification and sign-in.
      final UserCredential userCredential = await _auth.signInWithCredential(credential);

      // 3. Create or update the user document in Firestore after successful sign-in
      if (userCredential.user != null) {
        final userDocRef = FirebaseFirestore.instance.collection('users').doc(userCredential.user!.uid);
        final userDoc = await userDocRef.get();

        if (!userDoc.exists) {
          // If the user document doesn't exist, create it
          await userDocRef.set({
            'name': widget.name,
            'phoneNumber': widget.phoneNumber,
            'role': 'caller',
            'uid': userCredential.user!.uid,
            'fcmToken': '',
            'timestamp': FieldValue.serverTimestamp(),
            'isVerified': true,
          });
          print("✅ New user document created in Firestore.");
        }

        // Update FCM token
        String? fcmToken = await FirebaseMessaging.instance.getToken();
        if (fcmToken != null) {
          await userDocRef.update({'fcmToken': fcmToken});
          print("✅ FCM token updated after verification login.");
        }
      }

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Phone number verified! You are now logged in.')),
      );

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => const CallerHomePage(),
        ),
      );
    } on FirebaseAuthException catch (e) {
      print('Firebase Auth Error: ${e.code} - ${e.message}');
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

  // NOTE: This function is no longer needed with the correct approach.
  // The resend functionality is handled by Firebase Phone Auth itself.
  // Future<void> _resendSmsCode() async { ... }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Verify Your Phone Number')),
      body: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'A verification code has been sent to ${widget.phoneNumber}. Please enter it below:',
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
                        onPressed: _verifySmsCode,
                        child: const Text('Verify Code'),
                      ),
                      TextButton(
                        // The resend code logic would need to be updated to
                        // re-trigger the phone authentication flow.
                        onPressed: () {},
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