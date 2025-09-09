# Firebase Cloud Messaging
-keep class com.google.firebase.messaging.** { *; }
-keep class com.google.firebase.iid.FirebaseInstanceId { *; }
-keep class com.google.firebase.iid.FirebaseInstanceIdService { *; }
-keep class com.google.firebase.messaging.FirebaseMessagingService { *; }

# Required for reflection used by Firebase SDK
-keepattributes *Annotation*

# Prevent obfuscation of Firebase Analytics event names
-keep class com.google.firebase.** { *; }
