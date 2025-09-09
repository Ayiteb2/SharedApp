import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

const String appId = "45ff6595a5ef47ddae16b2b08d428864";

class JoinCallScreen extends StatefulWidget {
  final String channel;

  const JoinCallScreen({super.key, required this.channel});

  @override
  State<JoinCallScreen> createState() => _JoinCallScreenState();
}

class _JoinCallScreenState extends State<JoinCallScreen> {
  late RtcEngine agoraEngine;
  bool inCall = false;
  bool someoneAlreadyJoined = false;
  int remoteUserCount = 0;
  String token = "";
  int localUid = 0;

  @override
  void initState() {
    super.initState();
    initAgora();
  }

  Future<bool> canJoinCall(String channelName, String userId) async {
    final docRef = FirebaseFirestore.instance
        .collection("active_calls")
        .doc(channelName);
    final doc = await docRef.get();

    if (!doc.exists) {
      await docRef.set({
        "activeListener": userId,
        "timestamp": DateTime.now().millisecondsSinceEpoch,
      });
      return true;
    }

    final data = doc.data()!;
    if (data['activeListener'] == userId) {
      return true; // This user is already the active listener
    }

    return false; // Another listener is active
  }

  Future<void> initAgora() async {
    agoraEngine = createAgoraRtcEngine();
    await renewToken();
    await [Permission.microphone].request();

    await agoraEngine.initialize(RtcEngineContext(appId: appId));
    await agoraEngine.enableAudio();
    await agoraEngine.muteLocalAudioStream(false);

    agoraEngine.registerEventHandler(
      RtcEngineEventHandler(
        onJoinChannelSuccess: (RtcConnection conn, int elapsed) async {
          print("✅ Joined channel: ${conn.channelId}");
          print("✅ Joined user: ${conn.localUid}");

          final userId = FirebaseAuth.instance.currentUser?.uid;
          final allowed = await canJoinCall(widget.channel, userId!);

          if (!allowed) {
            print("❌ Someone already active in the call. Leaving...");
            leaveAndShowBusyDialog();
            return;
          }

          if (mounted) setState(() => inCall = true);
          print("✅ Registered as active listener.");
        },

        onUserJoined: (RtcConnection conn, int remoteUid, int elapsed) {
          remoteUserCount++;
          print("👤 Remote user joined: $remoteUid, total: $remoteUserCount");

          if (remoteUserCount > 1) {
            print("❌ Too many users. Leaving...");
            leaveAndShowBusyDialog(); // Kick this user out
          } else {
            monitorCallEnd(conn.channelId);
          }
        },

        onUserOffline: (
          RtcConnection conn,
          int remoteUid,
          UserOfflineReasonType reason,
        ) async {
          print("🚪 Remote user left: $remoteUid");

          final userId = FirebaseAuth.instance.currentUser?.uid;
          final doc =
              await FirebaseFirestore.instance
                  .collection("active_calls")
                  .doc(widget.channel)
                  .get();
          if (doc.exists && doc.data()?['activeListener'] == userId) {
            await FirebaseFirestore.instance
                .collection("active_calls")
                .doc(widget.channel)
                .delete();
            print("🧹 Active listener record cleared.");
          }
        },

        onRemoteAudioStateChanged: (uid, state, reason, _, __) {
          print("🎧 Remote audio $uid state: $state reason: $reason");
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
          if (err == ErrorCodeType.errTokenExpired) {
            renewToken();
          }
        },
      ),
    );

    final userId = FirebaseAuth.instance.currentUser?.uid;
    final allowed = await canJoinCall(widget.channel, userId!);

    if (!allowed) {
      leaveAndShowBusyDialog(); // Inform UI
      return;
    }

    await agoraEngine.joinChannel(
      token: token,
      channelId: widget.channel,
      uid: localUid,
      options: const ChannelMediaOptions(
        autoSubscribeAudio: true,
        publishMicrophoneTrack: true,
        clientRoleType: ClientRoleType.clientRoleBroadcaster,
      ),
    );
  }

  Future<void> renewToken() async {
    try {
      final newToken = await getTokenFromCloudFunction(
        widget.channel,
        localUid,
      );
      token = newToken;
      await agoraEngine.renewToken(newToken);
      print("🔄 Token renewed");
    } catch (e) {
      print("❌ Failed to renew token: $e");
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("Token renewal failed")));
    }
  }

  Future<String> getTokenFromCloudFunction(String channelName, int uid) async {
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

  void monitorCallEnd(String? channelId) {
    FirebaseFirestore.instance
        .collection("active_calls")
        .doc(channelId)
        .snapshots()
        .listen((snapshot) {
          if (!snapshot.exists) {
            print(
              "📴 Listener ended the call (document deleted). Leaving call...",
            );
            endCall(channelId);
          }
        });
  }

  void endCall(String? channel) async {
    agoraEngine.leaveChannel();
    FirebaseFirestore.instance.collection("active_calls").doc(channel).delete();
    if (mounted) Navigator.pop(context);
  }

  void leaveAndShowBusyDialog() async {
    await agoraEngine.leaveChannel();
    if (mounted) {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder:
            (_) => AlertDialog(
              title: Text("Call Busy"),
              content: Text("Another listener is already in the call."),
              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.pop(context); // Close dialog
                    Navigator.pop(context); // Pop call screen
                  },
                  child: Text("OK"),
                ),
              ],
            ),
      );
    }
  }

  @override
  void dispose() {
    agoraEngine.leaveChannel();
    agoraEngine.release();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text("In Call - ${widget.channel}")),
      body: Center(
        child: ElevatedButton(
          onPressed: () async {
            await FirebaseFirestore.instance
                .collection("active_calls")
                .doc(widget.channel)
                .delete();
            if (mounted) Navigator.pop(context);
          },
          child: const Text("End Call"),
        ),
      ),
    );
  }
}
