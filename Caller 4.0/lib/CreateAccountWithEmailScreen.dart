import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:my_test_app/EmailVerificationScreen.dart';

class CreateAccountWithEmailScreen extends StatefulWidget {
  const CreateAccountWithEmailScreen({super.key});

  @override
  _CreateAccountWithEmailScreenState createState() => _CreateAccountWithEmailScreenState();
}

class _CreateAccountWithEmailScreenState extends State<CreateAccountWithEmailScreen> {
  final _formKey = GlobalKey<FormState>();
  final _auth = FirebaseAuth.instance;

  String name = '';
  String email = '';
  String password = '';
  bool isLoading = false;

  Future<void> _createAccountAndSendVerification() async {
    if (!_formKey.currentState!.validate()) return;
    _formKey.currentState!.save();
    setState(() => isLoading = true);

    try {
      // Create user in Firebase Auth only
      await _auth.createUserWithEmailAndPassword(email: email, password: password);

      // Call the cloud function to send the verification email
      final HttpsCallable callable = FirebaseFunctions.instance.httpsCallable('sendVerificationCode');
      await callable.call({'email': email});

      // Sign out the user immediately after creation
      await FirebaseAuth.instance.signOut();
      print('User signed out after registration');

      // Navigate to the email verification screen, passing name as well
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => EmailVerificationScreen(email: email, password: password, name: name)),
      );
    } on FirebaseAuthException catch (e) {
      String message;
      if (e.code == 'weak-password') {
        message = 'The password provided is too weak.';
      } else if (e.code == 'email-already-in-use') {
        message = 'The account already exists for that email.';
      } else {
        message = 'Error: ${e.message}';
      }
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: ${e.toString()}')));
    } finally {
      setState(() => isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Create Account with Email')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: isLoading
            ? const Center(child: CircularProgressIndicator())
            : Form(
                key: _formKey,
                child: Column(
                  children: [
                    TextFormField(
                      decoration: const InputDecoration(labelText: 'Name'),
                      onSaved: (val) => name = val ?? '',
                      validator: (val) => val!.isEmpty ? 'Enter your name' : null,
                    ),
                    TextFormField(
                      decoration: const InputDecoration(labelText: 'Email'),
                      onSaved: (val) => email = val ?? '',
                      validator: (val) => val!.isEmpty ? 'Enter your email' : null,
                      keyboardType: TextInputType.emailAddress,
                    ),
                    TextFormField(
                      decoration: const InputDecoration(labelText: 'Password'),
                      obscureText: true,
                      onSaved: (val) => password = val ?? '',
                      validator: (val) => val!.length < 6 ? 'Password too short' : null,
                    ),
                    const SizedBox(height: 20),
                    ElevatedButton(
                      onPressed: _createAccountAndSendVerification,
                      child: const Text('Create Account'),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}