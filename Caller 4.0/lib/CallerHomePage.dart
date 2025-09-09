import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'EmailLoginPage.dart';
import 'FCMService.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'AddPaymentScreen.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'foreground_task_handler.dart';

const String appId = "45ff6595a5ef47ddae16b2b08d428864";

class CallerHomePage extends StatefulWidget {
  const CallerHomePage({super.key});

  @override
  _CallerHomePageState createState() => _CallerHomePageState();
}

class _CallerHomePageState extends State<CallerHomePage> {
  final TextEditingController _channelController = TextEditingController(
    text: "test",
  );
  late RtcEngine agoraEngine;
  bool inCall = false;
  String? listenerFcmToken;
  String token = "";
  int localUid = 0;

  @override
  void initState() {
    super.initState();
    setupAgora();
    _initForegroundTask();
  }

  Future<void> setupAgora() async {
    await [Permission.microphone].request();
    agoraEngine = createAgoraRtcEngine();
    await agoraEngine.initialize(
      const RtcEngineContext(appId: "3029090950fe4664a9aa77afa1adab48"),
    );
    await agoraEngine.setChannelProfile(
      ChannelProfileType.channelProfileCommunication,
    );

    // optional but safe
    await agoraEngine.enableAudio();
    await agoraEngine.setDefaultAudioRouteToSpeakerphone(true);
    await agoraEngine.muteLocalAudioStream(false);
    await agoraEngine.muteAllRemoteAudioStreams(false);
    agoraEngine.registerEventHandler(
      RtcEngineEventHandler(
        onJoinChannelSuccess: (RtcConnection connection, int elapsed) {
          print("✅ Joined channel ${connection.channelId}");
          setState(() => inCall = true);
          _startForeground();
        },
        onUserJoined: (RtcConnection connection, int remoteUid, int elapsed) {
          print("👤 Remote user joined: $remoteUid");
        },
        onUserOffline: (
          RtcConnection connection,
          int remoteUid,
          UserOfflineReasonType reason,
        ) {
          print("🚪 Remote user left: $remoteUid");
          endCall();
        },
        onTokenPrivilegeWillExpire: (
          RtcConnection connection,
          String token,
        ) async {
          print("⚠️ Token expiring soon... Renewing");
          await renewToken();
        },
        onError: (ErrorCodeType err, String msg) {
          print("❌ Agora error: $err - $msg");
        },
      ),
    );
  }

  Future<void> _initForegroundTask() async {
    FlutterForegroundTask.init(
      androidNotificationOptions: AndroidNotificationOptions(
        channelId: 'spacall_call_channel',
        channelName: 'SpaCall Call',
        channelDescription: 'Keeps your call running in the background',
        channelImportance: NotificationChannelImportance.HIGH,
        priority: NotificationPriority.HIGH,
        iconData: const NotificationIconData(
          resType: ResourceType.mipmap,
          resPrefix: ResourcePrefix.ic,
          name: 'launcher', // uses mipmap/ic_launcher by default
        ),
        buttons: [
          // optional button to hang up
          const NotificationButton(id: 'end', text: 'End Call'),
        ],
        // show a timer-like ongoing notification
        isSticky: true,
      ),
      iosNotificationOptions: const IOSNotificationOptions(
        showNotification: true,
      ),
      foregroundTaskOptions: const ForegroundTaskOptions(
        interval: 5000, // ms
        autoRunOnBoot: false,
        allowWakeLock: true,
        allowWifiLock: true,
      ),
    );
  }

  Future<void> joinChannel() async {
    try {
      await _startForeground();

      token = await getTokenFromCloudFunction(
        _channelController.text.trim(),
        localUid,
      );
      await agoraEngine.joinChannel(
        token: token,
        channelId: _channelController.text.trim(),
        uid: localUid,
        options: const ChannelMediaOptions(
          autoSubscribeAudio: true,
          publishMicrophoneTrack: true,
          clientRoleType: ClientRoleType.clientRoleBroadcaster,
        ),
      );
      fetchAndNotifyAllListeners();
    } catch (e) {
      print("❌ Failed to join: $e");
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("Failed to join call: $e")));
    }
  }

  Future<void> renewToken() async {
    try {
      final newToken = await getTokenFromCloudFunction(
        _channelController.text.trim(),
        localUid,
      );
      await agoraEngine.renewToken(newToken);
      print("🔄 Token renewed");
    } catch (e) {
      print("❌ Failed to renew token: $e");
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("Token renewal failed")));
    }
  }

  void _logout(BuildContext context) async {
    endCall();
    await FirebaseAuth.instance.signOut();
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => EmailLoginPage()),
      (route) => false,
    );
  }

  Future<String> getTokenFromCloudFunction(String channelName, int uid) async {
    showLoadingDialog(context);

    final url = Uri.parse(
      'https://us-central1-flutterapp-2865a.cloudfunctions.net/generateAgoraToken',
    );

    final response = await http.post(
      url,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'channelName': channelName, 'uid': uid}),
    );

    if (response.statusCode == 200) {
      final data = json.decode(response.body);
      print(data);
      return data['token'];
    } else {
      throw Exception('Failed to get token: ${response.body}');
    }
  }

  Future<void> fetchAndNotifyAllListeners() async {
    try {
      final querySnapshot =
          await FirebaseFirestore.instance.collection("users").get();

      final tokens =
          querySnapshot.docs
              .map((doc) => doc.data()['fcmToken'])
              .whereType<String>()
              .toList();

      Navigator.pop(context);

      if (tokens.isEmpty) {
        print("❌ No listener tokens found.");
        return;
      }

      for (String token in tokens) {
        await FCMService.sendFCMNotification(userFcmToken: token);
      }
    } catch (e) {
      print("❌ Error fetching listener tokens: $e");
      Navigator.pop(context);
    }
  }

  void showLoadingDialog(
    BuildContext context, {
    String message = "Connecting...",
  }) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder:
          (_) => AlertDialog(
            content: Row(
              children: [
                const CircularProgressIndicator(),
                const SizedBox(width: 20),
                Expanded(child: Text(message)),
              ],
            ),
          ),
    );
  }

  Future<void> _startForeground() async {
    // Android 13+ needs notification permission
    if (await Permission.notification.isDenied) {
      await Permission.notification.request();
    }

    // This ensures init was called at least once (safe to call multiple times)
    FlutterForegroundTask.init(
      androidNotificationOptions: AndroidNotificationOptions(
        channelId: 'spacall_call_channel',
        channelName: 'SpaCall Call',
        channelDescription: 'Keeps your call running in the background',
        channelImportance: NotificationChannelImportance.HIGH,
        priority: NotificationPriority.HIGH,
        isSticky: true,
      ),
      iosNotificationOptions: const IOSNotificationOptions(
        showNotification: true,
      ),
      foregroundTaskOptions: const ForegroundTaskOptions(
        interval: 5000,
        allowWakeLock: true,
        allowWifiLock: true,
      ),
    );

    final started = await FlutterForegroundTask.startService(
      notificationTitle: 'SpaCall is active',
      notificationText: 'Your call is in progress',
      callback: startCallback, // <-- REQUIRED
    );
    debugPrint('🟢 Foreground service started: $started');
  }

  // Top-level function required by the plugin
  @pragma('vm:entry-point')
  void startCallback() {
    FlutterForegroundTask.setTaskHandler(SpaCallTaskHandler());
  }

  Future<void> _stopForeground() async {
    await FlutterForegroundTask.stopService();
  }

  void endCall() async {
    await FirebaseFirestore.instance
        .collection("active_calls")
        .doc(_channelController.text.trim())
        .delete();
    setState(() => inCall = false);
    await agoraEngine.leaveChannel();
    await _stopForeground();
  }

  @override
  void dispose() {
    _stopForeground();
    _channelController.dispose();
    agoraEngine.release();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    print('--- BUILDING: CallerHomePage ---');
    return Scaffold(
      appBar: AppBar(title: Text("Call Someone")),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Visibility(
              visible: false,
              child: TextField(
                controller: _channelController,
                decoration: InputDecoration(
                  labelText: "Channel Name",
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed:
                  inCall
                      ? endCall
                      : () {
                        final channel = _channelController.text.trim();
                        if (channel.isNotEmpty) {
                          joinChannel();
                        }
                      },
              child: Text(inCall ? "End Call" : "Start Call"),
            ),
            // --- NEW BUTTON FOR PAYMENT ---
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const AddPaymentScreen(),
                  ),
                );
              },
              child: const Text("Add Payment Method"),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: ElevatedButton(
          onPressed: () => _logout(context),
          child: Text("Log Out"),
        ),
      ),
    );
  }
}
