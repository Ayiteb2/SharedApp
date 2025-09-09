import 'package:flutter/material.dart';
import 'package:my_test_app/CreateAccountScreen.dart';
import 'package:my_test_app/EmailLoginPage.dart';

class WelcomePage extends StatelessWidget {
  const WelcomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 40.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // --- App Title ---
              Text(
                'Welcome to Caller',
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: Colors.blue.shade700,
                    ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),

              // --- Main Tagline ---

              const SizedBox(height: 48),

              const SizedBox(height: 48),

              // --- "Get Started" Button ---
              ElevatedButton(
                onPressed: () {
                  // Navigate to the Create Account page
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => CreateAccountScreen(), // <-- This line has been updated
                    ),
                  );
                },
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  backgroundColor: Colors.blue.shade700,
                ),
                child: const Text(
                  'Get Started',
                  style: TextStyle(fontSize: 18, color: Colors.white),
                ),
              ),
              
              // --- "Already have an account?" text button ---
              TextButton(
                onPressed: () {
                  // Navigate to the Login page for existing users
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => EmailLoginPage(),
                    ),
                  );
                },
                child: const Text(
                  'Already have an account? Log in',
                  style: TextStyle(
                    color: Colors.blue,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFeatureItem(BuildContext context, String text, IconData icon) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 30.0, color: Colors.blue.shade700),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              text,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
        ],
      ),
    );
  }
}