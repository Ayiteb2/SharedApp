import 'dart:convert';
import 'package:flutter/services.dart' show rootBundle;
import 'package:googleapis_auth/auth_io.dart';

class FCMService {
  static const String _fcmEndpoint =
      'https://fcm.googleapis.com/v1/projects/flutterapp-2865a/messages:send';
  static const List<String> _scopes = [
    'https://www.googleapis.com/auth/firebase.messaging',
  ];

  static Future<AutoRefreshingAuthClient> _getAuthClient() async {
    final jsonStr = await rootBundle.loadString('assets/service-account.json');
    final json = jsonDecode(jsonStr);
    final credentials = ServiceAccountCredentials.fromJson(json);
    return clientViaServiceAccount(credentials, _scopes);
  }

  static Future<void> sendFCMNotification({
    required String userFcmToken,
  }) async {
    final client = await _getAuthClient();

    // final message = {
    //   "message": {
    //     "token": userFcmToken,
    //     "notification": {
    //       "title": "Incoming Call",
    //       "body": "Tap to answer the call"
    //     },
    //     "data": {
    //       "channel": "test",
    //       "click_action": "FLUTTER_NOTIFICATION_CLICK"
    //     },
    //     "android": {
    //       "priority": "high",
    //       "notification": {
    //         "channel_id": "call_channel",
    //         "sound": "ring",
    //         "default_sound": false,
    //         "visibility": "public",
    //         "click_action": "FLUTTER_NOTIFICATION_CLICK"
    //       }
    //     },
    //     "apns": {
    //       "headers": {
    //         "apns-priority": "10",
    //         "apns-push-type": "alert"
    //       },
    //       "payload": {
    //         "aps": {
    //           "sound": "ring.mp3",
    //           "category": "CALL_CATEGORY",
    //           "alert": {
    //             "title": "Incoming Call",
    //             "body": "Tap to answer the call"
    //           }
    //         }
    //       }
    //     }
    //   }
    // };

    final message = {
      "message": {
        "token": userFcmToken,
        "data": {
          "title": "Incoming Call",
          "body": "Tap to answer the call",
          "channel": "test",
          "click_action": "FLUTTER_NOTIFICATION_CLICK",
        },
        "android": {
          "priority": "high",
          "notification": {
            "channel_id": "call_channel",
            "sound": "ring",
            "visibility": "public",
            "click_action": "FLUTTER_NOTIFICATION_CLICK",
            "notification_priority": "PRIORITY_MAX",
            "default_vibrate_timings": true,
            "default_sound": false,
          },
        },
        "apns": {
          "headers": {"apns-priority": "10", "apns-push-type": "alert"},
          "payload": {
            "aps": {
              "sound": "ring.mp3",
              "category": "CALL_CATEGORY",
              "alert": {
                "title": "Incoming Call",
                "body": "Tap to answer the call",
              },
            },
          },
        },
      },
    };

    final response = await client.post(
      Uri.parse(_fcmEndpoint),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(message),
    );

    if (response.statusCode == 200) {
      print("📤 Notification sent to token: $userFcmToken");
      print("✅ FCM sent: ${response.body}");
    } else {
      print("📤 Notification sent to token: $userFcmToken");
      print("❌ Failed to send FCM: ${response.statusCode} ${response.body}");
    }

    client.close();
  }
}
