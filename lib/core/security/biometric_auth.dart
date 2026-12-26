import 'package:local_auth/local_auth.dart';

/// ফিঙ্গারপ্রিন্ট / মুখ শনাক্তকরণ লক (local_auth 3.x, pub.dev-এ
/// যাচাই ২০২৬-১২-২৬)।
///
/// Android-এ লাগবে:
/// - AndroidManifest-এ USE_BIOMETRIC অনুমতি
/// - MainActivity-কে FlutterFragmentActivity হতে হবে
/// দুটোই `tool/patch_android.py` বিল্ডের সময় বসিয়ে দেয়।
///
/// ফিঙ্গারপ্রিন্ট ব্যর্থ হলে অ্যাপের PIN-ই বিকল্প পথ, তাই PIN চালু
/// না থাকলে ফিঙ্গারপ্রিন্ট চালু করা যায় না (আটকে যাওয়া ঠেকাতে)।
abstract final class BiometricAuth {
  static final _auth = LocalAuthentication();

  /// ডিভাইসে ফিঙ্গারপ্রিন্ট/মুখ শনাক্তকরণ আছে ও বসানো আছে কিনা।
  static Future<bool> isAvailable() async {
    try {
      if (!await _auth.canCheckBiometrics) return false;
      final types = await _auth.getAvailableBiometrics();
      return types.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  /// ফিঙ্গারপ্রিন্ট দিয়ে খোলার চেষ্টা। সফল হলে true।
  static Future<bool> authenticate() async {
    try {
      return await _auth.authenticate(
        localizedReason: 'পকেটখাতা খুলতে ফিঙ্গারপ্রিন্ট দিন',
        biometricOnly: true,
        persistAcrossBackgrounding: true,
      );
    } catch (_) {
      // বাতিল, ব্যর্থ বা ডিভাইসে সুবিধা না থাকলে PIN-এর পথ খোলা থাকে।
      return false;
    }
  }
}
