import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart'; // Import Firebase Auth
import 'package:my_test_app/SmsVerificationScreen.dart';
import 'package:my_test_app/CreateAccountWithEmailScreen.dart';

class CreateAccountScreen extends StatefulWidget {
  const CreateAccountScreen({super.key});

  @override
  _CreateAccountScreenState createState() => _CreateAccountScreenState();
}

class _CreateAccountScreenState extends State<CreateAccountScreen> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _phoneNumberController = TextEditingController();
  final TextEditingController _nameController = TextEditingController();
  final FirebaseAuth _auth = FirebaseAuth.instance; // Add a Firebase Auth instance
  bool isLoading = false;

  Future<void> _createAccountWithSmsVerification() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => isLoading = true);

    try {
      final String phoneNumber = _phoneNumberController.text.trim();
      final String name = _nameController.text.trim();

      // Use Firebase's native phone authentication method
      await _auth.verifyPhoneNumber(
        phoneNumber: '+1$phoneNumber', // Add the country code prefix
        verificationCompleted: (PhoneAuthCredential credential) async {
          // This part is for automatic verification on Android, but we'll focus on the manual flow for now
        },
        verificationFailed: (FirebaseAuthException e) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: ${e.message}')));
          setState(() => isLoading = false);
        },
        codeSent: (String verificationId, int? resendToken) {
          // Navigate to the SMS verification screen and pass the verificationId
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => SmsVerificationScreen(
                phoneNumber: '+1$phoneNumber',
                name: name,
                verificationId: verificationId, // Pass the verificationId here
              ),
            ),
          );
          setState(() => isLoading = false);
        },
        codeAutoRetrievalTimeout: (String verificationId) {
          // Handle timeout if necessary
        },
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: ${e.toString()}')));
    } finally {
      // Don't set isLoading to false here, as it's handled inside the callbacks
      // The `codeSent` and `verificationFailed` callbacks handle the state change.
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Create Account')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: isLoading
            ? const Center(child: CircularProgressIndicator())
            : Form(
                key: _formKey,
                child: Column(
                  children: [
                    TextFormField(
                      controller: _nameController,
                      decoration: const InputDecoration(labelText: 'Name'),
                      validator: (val) => val!.isEmpty ? 'Enter your name' : null,
                    ),
                    TextFormField(
                      controller: _phoneNumberController,
                      decoration: const InputDecoration(labelText: 'Phone Number (e.g., 555-123-4567)'),
                      keyboardType: TextInputType.phone,
                      validator: (val) => val!.isEmpty ? 'Enter your phone number' : null,
                    ),
                    const SizedBox(height: 20),
                    ElevatedButton(
                      onPressed: _createAccountWithSmsVerification,
                      child: const Text('Get Verification Code'),
                    ),
                    const SizedBox(height: 10),
                    TextButton(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const CreateAccountWithEmailScreen()),
                        );
                      },
                      child: const Text('Use email instead'),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}