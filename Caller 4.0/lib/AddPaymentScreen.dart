import 'package:flutter/material.dart';
import 'package:flutter_stripe/flutter_stripe.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';

class AddPaymentScreen extends StatefulWidget {
  const AddPaymentScreen({super.key});

  @override
  _AddPaymentScreenState createState() => _AddPaymentScreenState();
}

class _AddPaymentScreenState extends State<AddPaymentScreen> {
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    // ⚠️ Use env variable for production
    Stripe.publishableKey = "Redacted";
  }

  Future<void> _addCard() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('You must be signed in to add a payment method.')),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      // Ensure we send a fresh auth token for callable
      await user.getIdToken(true);

      // 1) Ask backend for SetupIntent (no charge)
      final setupIntentData = await _createSetupIntent();

      // 2) Initialize PaymentSheet in SETUP mode
      await Stripe.instance.initPaymentSheet(
        paymentSheetParameters: SetupPaymentSheetParameters(
          setupIntentClientSecret: setupIntentData['clientSecret'] as String,
          merchantDisplayName: 'SpaCall',
          // Enable Apple Pay / Google Pay later if needed
          style: ThemeMode.system,
        ),
      );

      // 3) Show PaymentSheet to user
      await Stripe.instance.presentPaymentSheet();

      // 4) Success message
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Card added successfully.')),
        );
        Navigator.pop(context);
      }
    } on StripeException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Stripe error: ${e.error.localizedMessage}')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Unexpected error: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<Map<String, dynamic>> _createSetupIntent() async {
    try {
      final functions = FirebaseFunctions.instanceFor(region: 'us-central1');
      final callable = functions.httpsCallable('createSetupIntent');
      final result = await callable.call<Map<String, dynamic>>({});
      return result.data!;
    } on FirebaseFunctionsException catch (e) {
      throw Exception('Failed to create SetupIntent: ${e.message}');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Add Payment Method")),
      body: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _isLoading
                  ? const CircularProgressIndicator()
                  : ElevatedButton(
                      onPressed: _addCard,
                      child: const Text("Add Card"),
                    ),
            ],
          ),
        ),
      ),
    );
  }
}
