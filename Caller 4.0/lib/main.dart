import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:permission_handler/permission_handler.dart';

// Your app's custom pages
import 'package:my_test_app/CallerHomePage.dart';
import 'package:my_test_app/welcome_page.dart'; // <--- We will use this page for non-logged-in users
import 'package:flutter_foreground_task/flutter_foreground_task.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Firebase
  await Firebase.initializeApp();

  // Request microphone permission
  await [Permission.microphone].request();

  runApp(WithForegroundTask(child: const CallerApp()));
}

class CallerApp extends StatelessWidget {
  const CallerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SparkCall',
      theme: ThemeData(primarySwatch: Colors.blue),

      // Use a StreamBuilder to listen for authentication state changes
      home: StreamBuilder<User?>(
        stream: FirebaseAuth.instance.authStateChanges(),
        builder: (context, snapshot) {
          // Show a loading indicator while we check auth status
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          }

          // If the user is logged in, show the home page
          if (snapshot.hasData) {
            print(
              'StreamBuilder: User is logged in, routing to CallerHomePage',
            ); // <-- Is this line here?
            return const CallerHomePage();
          }

          // If the user is not logged in, show the welcome page
          return const WelcomePage();
        },
      ),
    );
  }
}
