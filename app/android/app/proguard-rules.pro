# ML Kit code scanner: its components are created by reflection; R8 strips them
# and GmsBarcodeScanning.getClient() fails with an NPE in release builds.
-keep class com.google.mlkit.** { *; }
-keep class com.google.android.gms.internal.mlkit_code_scanner.** { *; }
