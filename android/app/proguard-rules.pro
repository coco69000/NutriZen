# Flutter
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.embedding.** { *; }
-dontwarn io.flutter.embedding.**

# flutter_local_notifications & Gson (sérialisation des notifications planifiées)
-keep class com.dexterous.** { *; }
-keepclassmembers class * {
    @com.google.gson.annotations.SerializedName <fields>;
}
-keepattributes Signature, *Annotation*

# Firebase & Google Play Integrity (App Check)
-keep class com.google.firebase.** { *; }
-keep class com.google.android.play.core.integrity.** { *; }
-dontwarn com.google.errorprone.annotations.**
-dontwarn javax.annotation.**

# RevenueCat
-keep class com.revenuecat.purchases.** { *; }
-dontwarn com.revenuecat.purchases.**

# Mobile Scanner / ML Kit
-keep class com.google.mlkit.** { *; }
-dontwarn com.google.mlkit.**

# Health Connect
-keep class androidx.health.connect.client.** { *; }

# Home Widget
-keep class es.antonborri.home_widget.** { *; }
