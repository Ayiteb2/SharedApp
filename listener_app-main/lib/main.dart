import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:listener_app/EmailLoginPage.dart';
import 'package:listener_app/ReadyToAccept.dart';
import 'JoinCallScreen.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
    FlutterLocalNotificationsPlugin();

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
  await _showCallNotification(message);
}

Future<void> _showCallNotification(RemoteMessage message) async {
  final title = message.data['title'];
  final body = message.data['body'];

  // ✅ Skip notification if title or body is null or empty
  if (title == null || title.isEmpty || body == null || body.isEmpty) {
    print("❌ Skipping notification because title/body is empty or null.");
    return;
  }

  const AndroidNotificationChannel callChannel = AndroidNotificationChannel(
    'call_channel',
    'Incoming Calls',
    description: 'Incoming voice call notifications',
    importance: Importance.max,
    sound: RawResourceAndroidNotificationSound('ring'),
    playSound: true,
    enableVibration: true,
    enableLights: true,
  );

  await flutterLocalNotificationsPlugin
      .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
      ?.createNotificationChannel(callChannel);

  flutterLocalNotificationsPlugin.show(
    1000, // unique ID
    message.data['title'] ?? "Incoming Call",
    message.data['body'] ?? "Someone is calling you...",
    NotificationDetails(
      android: AndroidNotificationDetails(
        callChannel.id,
        callChannel.name,
        channelDescription: callChannel.description,
        importance: Importance.max,
        priority: Priority.high,
        fullScreenIntent: true,
        visibility: NotificationVisibility.public,
        category: AndroidNotificationCategory.call,
        icon: '@mipmap/ic_launcher',
        playSound: true,
        sound: RawResourceAndroidNotificationSound('ring'),
        ongoing: true,
        autoCancel: true,
        actions: <AndroidNotificationAction>[
          AndroidNotificationAction(
            'ACCEPT_CALL',
            'Accept',
            showsUserInterface: true,
            cancelNotification: true,
          ),
          AndroidNotificationAction(
            'REJECT_CALL',
            'Reject',
            showsUserInterface: true,
            cancelNotification: true,
          ),
        ],
      ),
      iOS: DarwinNotificationDetails(
        presentAlert: true,
        presentSound: true,
        presentBadge: true,
        interruptionLevel: InterruptionLevel.critical,
        sound: 'ring.mp3',
        categoryIdentifier: 'CALL_CATEGORY',
      ),
    ),
    payload: message.data['channel'],
  );
}


Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();

  FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

  FirebaseMessaging.instance.onTokenRefresh.listen((newToken) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      await FirebaseFirestore.instance.collection('users').doc(user.uid).update({
        'fcmToken': newToken,
      });
      print('FCM token updated in Firestore: $newToken');
    } else {
      print('User not signed in. Cannot update token.');
    }
  });

  // 🔔 Request permissions
  final settings = await FirebaseMessaging.instance.requestPermission(
    alert: true,
    badge: true,
    sound: true,
    announcement: true,
    criticalAlert: true,
    carPlay: false,
    provisional: false,
  );

  print('🔐 Notification permission: ${settings.authorizationStatus}');

  await [Permission.microphone].request();

  // Foreground message
  FirebaseMessaging.onMessage.listen((RemoteMessage message) {
    _showCallNotification(message);
  });

  await FirebaseMessaging.instance.setForegroundNotificationPresentationOptions(
    alert: true, // Required to display a heads up notification
    badge: true,
    sound: true,
  );

  const AndroidInitializationSettings initializationSettingsAndroid =
      AndroidInitializationSettings('@mipmap/ic_launcher');

  // iOS-specific initialization with call category and actions
  final DarwinInitializationSettings initializationSettingsIOS =
      DarwinInitializationSettings(
        requestAlertPermission: true,
        requestBadgePermission: true,
        requestSoundPermission: true,
        notificationCategories: <DarwinNotificationCategory>[
          DarwinNotificationCategory(
            'CALL_CATEGORY',
            actions: <DarwinNotificationAction>[
              DarwinNotificationAction.plain(
                'ACCEPT_CALL',
                'Accept',
                options: {DarwinNotificationActionOption.foreground},
              ),
              DarwinNotificationAction.plain(
                'REJECT_CALL',
                'Reject',
                options: {
                  DarwinNotificationActionOption.destructive,
                  DarwinNotificationActionOption.authenticationRequired,
                },
              ),
            ],
            options: {DarwinNotificationCategoryOption.hiddenPreviewShowTitle},
          ),
        ],
      );

  final InitializationSettings initializationSettings = InitializationSettings(
    android: initializationSettingsAndroid,
    iOS: initializationSettingsIOS,
  );

  // Initialize the plugin
  await flutterLocalNotificationsPlugin.initialize(
    initializationSettings,
    onDidReceiveNotificationResponse: (NotificationResponse response) async {
      final payload = response.payload;
      final actionId = response.actionId;
      final user = FirebaseAuth.instance.currentUser;

      if (user == null) {
        // User not logged in – ignore call or redirect to login
        navigatorKey.currentState?.push(
          MaterialPageRoute(builder: (_) => EmailLoginPage()),
        );
        return;
      }

      if (actionId == 'REJECT_CALL') {
        await flutterLocalNotificationsPlugin.cancel(1000);
        print("📴 Call rejected and notification cancelled.");
      } else if ((actionId == 'ACCEPT_CALL' || actionId!.isEmpty) &&
          payload != null) {
        navigatorKey.currentState?.push(
          MaterialPageRoute(builder: (_) => JoinCallScreen(channel: payload)),
        );
      }
    },
  );

  RemoteMessage? initialMessage =
      await FirebaseMessaging.instance.getInitialMessage();

  if (initialMessage != null && initialMessage.data['channel'] != null) {
    final payload = initialMessage.data['channel'];
    final user = FirebaseAuth.instance.currentUser;

    if (user != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        navigatorKey.currentState?.push(
          MaterialPageRoute(builder: (_) => JoinCallScreen(channel: payload)),
        );
      });
    }
  }

  // Handle cold start notification tap
  final NotificationAppLaunchDetails? notificationAppLaunchDetails =
      await flutterLocalNotificationsPlugin.getNotificationAppLaunchDetails();

  if (notificationAppLaunchDetails?.didNotificationLaunchApp ?? false) {
    final payload = notificationAppLaunchDetails!.notificationResponse?.payload;
    final user = FirebaseAuth.instance.currentUser;

    if (payload != null && user != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        navigatorKey.currentState?.push(
          MaterialPageRoute(builder: (_) => JoinCallScreen(channel: payload)),
        );
      });
    }
  }


  runApp(MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: navigatorKey,
      title: 'Join Call App',
      theme: ThemeData(primarySwatch: Colors.blue),
      home: StreamBuilder<User?>(
        stream: FirebaseAuth.instance.authStateChanges(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return Scaffold(body: Center(child: CircularProgressIndicator()));
          } else if (snapshot.hasData) {
            return ReadyToAccept();
          } else {
            return EmailLoginPage();
          }
        },
      ),
    );
  }
}
