#!/usr/bin/env python3
"""flutter create-এর পর android/ ফোল্ডারে পকেটখাতার প্রয়োজনীয় সেটিং বসায়।

ক্লাউড বিল্ডে (GitHub Actions) android/ ফোল্ডার তৈরি হওয়ার পর চালানো হয়।
বারবার চালালেও একই ফল (idempotent)। কোনো গোপন তথ্য এখানে নেই।

যা বসানো হয়:
- AndroidManifest: POST_NOTIFICATIONS, RECEIVE_BOOT_COMPLETED,
  USE_BIOMETRIC অনুমতি; নোটিফিকেশনের receiver দুটি
- MainActivity: FlutterActivity -> FlutterFragmentActivity (local_auth)
- build.gradle(.kts): compileSdk 37, core library desugaring
  (flutter_local_notifications 23.x-এর শর্ত)
"""
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
ANDROID = ROOT / "android"

PERMISSIONS = [
    "android.permission.POST_NOTIFICATIONS",
    "android.permission.RECEIVE_BOOT_COMPLETED",
    "android.permission.USE_BIOMETRIC",
]

RECEIVERS = """
        <receiver android:exported="false"
            android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver" />
        <receiver android:exported="false"
            android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver">
            <intent-filter>
                <action android:name="android.intent.action.BOOT_COMPLETED"/>
                <action android:name="android.intent.action.MY_PACKAGE_REPLACED"/>
                <action android:name="android.intent.action.QUICKBOOT_POWERON" />
                <action android:name="com.htc.intent.action.QUICKBOOT_POWERON"/>
            </intent-filter>
        </receiver>
"""


def patch_manifest() -> None:
    path = ANDROID / "app/src/main/AndroidManifest.xml"
    text = path.read_text(encoding="utf-8")
    for perm in PERMISSIONS:
        if perm not in text:
            line = f'    <uses-permission android:name="{perm}"/>\n'
            text = text.replace("<application", line + "    <application", 1)
    if "ScheduledNotificationReceiver" not in text:
        text = text.replace("</application>", RECEIVERS + "    </application>", 1)
    path.write_text(text, encoding="utf-8")
    print("AndroidManifest patched")


def patch_main_activity() -> None:
    candidates = list(ANDROID.glob("app/src/main/kotlin/**/MainActivity.kt"))
    if not candidates:
        print("MainActivity.kt পাওয়া যায়নি, বাদ দেওয়া হলো")
        return
    path = candidates[0]
    text = path.read_text(encoding="utf-8")
    text = text.replace(
        "import io.flutter.embedding.android.FlutterActivity",
        "import io.flutter.embedding.android.FlutterFragmentActivity",
    )
    text = re.sub(r":\s*FlutterActivity\(\)", ": FlutterFragmentActivity()", text)
    path.write_text(text, encoding="utf-8")
    print(f"MainActivity patched: {path.relative_to(ROOT)}")


def patch_gradle() -> None:
    kts = ANDROID / "app/build.gradle.kts"
    groovy = ANDROID / "app/build.gradle"
    path = kts if kts.exists() else groovy
    if not path.exists():
        print("build.gradle পাওয়া যায়নি, বাদ দেওয়া হলো")
        return
    text = path.read_text(encoding="utf-8")
    is_kts = path.suffix == ".kts"

    # compileSdk 37 (flutter_local_notifications 23.x-এর শর্ত)
    text = re.sub(r"compileSdk\s*=?\s*(flutter\.compileSdkVersion|\d+)",
                  "compileSdk = 37" if is_kts else "compileSdk 37", text)

    # core library desugaring
    if "isCoreLibraryDesugaringEnabled" not in text:
        if is_kts:
            text = text.replace(
                "compileOptions {",
                "compileOptions {\n        isCoreLibraryDesugaringEnabled = true",
                1,
            )
        else:
            text = text.replace(
                "compileOptions {",
                "compileOptions {\n        coreLibraryDesugaringEnabled true",
                1,
            )
    if "desugar_jdk_libs" not in text:
        dep = ('    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")\n'
               if is_kts else
               "    coreLibraryDesugaring 'com.android.tools:desugar_jdk_libs:2.1.4'\n")
        if "dependencies {" in text:
            text = text.replace("dependencies {", "dependencies {\n" + dep, 1)
        else:
            text += "\ndependencies {\n" + dep + "}\n"
    path.write_text(text, encoding="utf-8")
    print(f"Gradle patched: {path.relative_to(ROOT)}")


def main() -> int:
    if not ANDROID.exists():
        print("android/ ফোল্ডার নেই — আগে flutter create চালাতে হবে")
        return 1
    patch_manifest()
    patch_main_activity()
    patch_gradle()
    return 0


if __name__ == "__main__":
    sys.exit(main())
