#!/usr/bin/env bash
# Compile real ML Kit/GMS/Android APIs without invoking the app's audio/NDK build.
set -euo pipefail
root="$(cd "$(dirname "$0")/../.." && pwd)"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/src/main/java/com/in4up/collection" "$work/src/main/java/io/flutter/embedding/engine/plugins" "$work/src/main/java/io/flutter/plugin/common"
cp "$root/android/app/src/main/kotlin/com/in4up/collection/AroundMeVisionPlugin.kt" "$work/src/main/java/com/in4up/collection/"
cat > "$work/settings.gradle.kts" <<'GRADLE'
pluginManagement { repositories { google(); mavenCentral(); gradlePluginPortal() } }
dependencyResolutionManagement { repositories { google(); mavenCentral() } }
rootProject.name = "AroundMeNativeCheck"
GRADLE
cat > "$work/build.gradle.kts" <<'GRADLE'
plugins {
    id("com.android.library") version "8.11.1"
    id("org.jetbrains.kotlin.android") version "2.2.20"
}
android { namespace = "com.in4up.collection.check"; compileSdk = 35
    defaultConfig { minSdk = 23 }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
}
kotlin { jvmToolchain(17) }
dependencies {
    implementation("com.google.android.gms:play-services-mlkit-image-labeling:16.0.8")
    implementation("com.google.android.gms:play-services-base:18.5.0")
}
GRADLE
printf 'android.useAndroidX=true\norg.gradle.jvmargs=-Xmx2g\n' > "$work/gradle.properties"
printf '<manifest />\n' > "$work/src/main/AndroidManifest.xml"
# Only Flutter's stable registration/channel interfaces are stubbed. All model,
# module-download, bitmap, task and threading types compile against real AARs.
cat > "$work/src/main/java/io/flutter/embedding/engine/plugins/FlutterPlugin.kt" <<'KOTLIN'
package io.flutter.embedding.engine.plugins
interface FlutterPlugin {
    class FlutterPluginBinding(val applicationContext: android.content.Context, val binaryMessenger: Any)
    fun onAttachedToEngine(binding: FlutterPluginBinding)
    fun onDetachedFromEngine(binding: FlutterPluginBinding)
}
KOTLIN
cat > "$work/src/main/java/io/flutter/plugin/common/MethodChannel.kt" <<'KOTLIN'
package io.flutter.plugin.common
class MethodCall(val method: String, val arguments: Any?)
class MethodChannel(messenger: Any, name: String) {
    interface Result { fun success(value: Any?); fun error(code: String, message: String?, details: Any?); fun notImplemented() }
    interface MethodCallHandler { fun onMethodCall(call: MethodCall, result: Result) }
    fun setMethodCallHandler(handler: MethodCallHandler?) {}
}
KOTLIN
gradle -p "$work" compileDebugKotlin --no-daemon --console=plain
