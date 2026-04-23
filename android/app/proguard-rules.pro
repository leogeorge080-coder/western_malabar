# Keep Flutter and Stripe reflection paths stable in release builds.
-keep class io.flutter.** { *; }
-keep class com.google.android.gms.wallet.** { *; }
-keep class com.stripe.android.** { *; }
-dontwarn com.stripe.android.**
-dontwarn kotlin.Unit
-dontwarn kotlinx.coroutines.**
