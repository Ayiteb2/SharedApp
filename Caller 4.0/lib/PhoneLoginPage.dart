import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:my_test_app/CallerHomePage.dart';
import 'package:flutter/foundation.dart' show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'package:firebase_core/firebase_core.dart';

class PhoneLoginPage extends StatefulWidget {
  const PhoneLoginPage({super.key});

  @override
  State<PhoneLoginPage> createState() => _PhoneLoginPageState();
}

class _PhoneLoginPageState extends State<PhoneLoginPage> {
  final _auth = FirebaseAuth.instance;
  final _phoneController = TextEditingController();
  final _codeController = TextEditingController();

  String? _verificationId;
  bool _codeSent = false;
  bool _isLoading = false;
  String? _error;

  String _normalizeUsPhone(String raw) {
    final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.startsWith('1') && digits.length == 11) return '+$digits';
    if (digits.length == 10) return '+1$digits';
    // Fallback: let Firebase validate (still add + if user typed leading +)
    return raw.startsWith('+') ? raw : '+$raw';
  }

  Future<void> _updateFcmToken(User user) async {
    final fcmToken = await FirebaseMessaging.instance.getToken();
    if (fcmToken != null) {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .set({'fcmToken': fcmToken}, SetOptions(merge: true));
    }
  }

  void _debugAuthEnv() {
    final app = Firebase.app();
    final opts = app.options;
    debugPrint('kIsWeb: $kIsWeb');
    debugPrint('Platform: $defaultTargetPlatform'); // e.g., TargetPlatform.android
    debugPrint('Firebase projectId: ${opts.projectId}');
    debugPrint('Firebase appId: ${opts.appId}');
    debugPrint('Android packageName (if any): ${opts.androidClientId}');
    }


  Future<void> _sendCode() async {
    _debugAuthEnv(); 
    setState(() {
      _isLoading = true;
      _error = null;
    });
    final phone = _normalizeUsPhone(_phoneController.text.trim());

    await _auth.verifyPhoneNumber(
      phoneNumber: phone,
      timeout: const Duration(seconds: 60),
      verificationCompleted: (PhoneAuthCredential credential) async {
        // On some Android devices this can auto-complete.
        try {
          final cred = await _auth.signInWithCredential(credential);
          final user = cred.user;
          if (user != null) {
            await _updateFcmToken(user);
            if (mounted) {
              Navigator.pushAndRemoveUntil(
                context,
                MaterialPageRoute(builder: (_) => const CallerHomePage()),
                (_) => false,
              );
            }
          }
        } catch (e) {
          setState(() => _error = 'Auto-verification failed. Try manual code.');
        }
      },
      verificationFailed: (FirebaseAuthException e) {
        setState(() => _error = e.message ?? 'Verification failed.');
      },
      codeSent: (String verificationId, int? resendToken) {
        setState(() {
          _verificationId = verificationId;
          _codeSent = true;
        });
      },
      codeAutoRetrievalTimeout: (String verificationId) {
        // Keep the verificationId so the user can still enter the code.
        _verificationId = verificationId;
      },
    );

    if (mounted) setState(() => _isLoading = false);
  }

  Future<void> _confirmCode() async {
    if (_verificationId == null) {
      setState(() => _error = 'Request a code first.');
      return;
    }
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final credential = PhoneAuthProvider.credential(
        verificationId: _verificationId!,
        smsCode: _codeController.text.trim(),
      );
      final cred = await _auth.signInWithCredential(credential);
      final user = cred.user;

      if (user != null) {
        // Phone auth == verified identity; no email verification needed.
        // Ensure Firestore doc exists (merge keeps existing data).
        await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .set({
          'uid': user.uid,
          'phoneNumber': user.phoneNumber,
          'isVerified': true, // for consistency with your email path
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));

        await _updateFcmToken(user);

        if (mounted) {
          Navigator.pushAndRemoveUntil(
            context,
            MaterialPageRoute(builder: (_) => const CallerHomePage()),
            (_) => false,
          );
        }
      } else {
        setState(() => _error = 'Login failed. Try again.');
      }
    } on FirebaseAuthException catch (e) {
      setState(() => _error = e.message ?? 'Invalid code.');
    } catch (_) {
      setState(() => _error = 'Unexpected error. Please try again.');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Login with Phone')),
      body: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          children: [
            TextField(
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Phone Number (e.g., 555-123-4567)',
              ),
              enabled: !_codeSent,
            ),
            if (_codeSent) ...[
              const SizedBox(height: 12),
              TextField(
                controller: _codeController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'SMS Code'),
              ),
            ],
            const SizedBox(height: 20),
            if (_error != null)
              Text(_error!, style: const TextStyle(color: Colors.red)),
            const SizedBox(height: 10),
            _isLoading
                ? const CircularProgressIndicator()
                : ElevatedButton(
                    onPressed: _codeSent ? _confirmCode : _sendCode,
                    child: Text(_codeSent ? 'Confirm Code' : 'Send Code'),
                  ),
          ],
        ),
      ),
    );
  }
}
