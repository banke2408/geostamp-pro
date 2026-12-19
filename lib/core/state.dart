import 'dart:convert';
import 'dart:ui' as ui;
import 'package:cryptography/cryptography.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/library.dart';
import '../services/stamp.dart';
import 'model.dart';

final session = ChangeNotifierProvider<AppState>(
  (_) => throw StateError('No library'),
);
final navigator = GlobalKey<NavigatorState>();
const platform = MethodChannel('geostamp/privacy');

class AppState extends ChangeNotifier {
  AppState(this.prefs, this.library) {
    p = {
      ...defaultPrefs,
      ...jsonDecode(prefs.getString('config') ?? '{}') as Json,
    };
    locked = p['lock'];
  }
  final SharedPreferences prefs;
  final Library library;
  late Json p;
  bool locked = false, authenticating = false;
  SecretKey? key;
  bool get private => key != null;
  int epoch = 0;
  ui.Image? logo;
  String t(String en, String hi) => p['hi'] ? hi : en;
  Future<void> loadLogo() async {
    final old = logo;
    logo = p['logo'] == ''
        ? null
        : await decodeImage(base64Decode(p['logo']), width: 300);
    old?.dispose();
    notifyListeners();
  }

  void set(String k, dynamic v) {
    p[k] = v;
    prefs.setString('config', jsonEncode(p));
    notifyListeners();
  }

  Future<bool> authenticate() async {
    if (authenticating) return false;
    authenticating = true;
    try {
      return await LocalAuthentication().authenticate(
        localizedReason: t(
          'Unlock GeoStamp Pro with biometrics or your device lock',
          'डिवाइस लॉक या बायोमेट्रिक से खोलें',
        ),
        persistAcrossBackgrounding: false,
      );
    } catch (_) {
      return false;
    } finally {
      authenticating = false;
    }
  }

  Future<void> protect(bool enabled) async {
    try {
      await platform.invokeMethod('protect', enabled);
    } on MissingPluginException {
      /* Desktop tests */
    }
  }

  Future<bool> enter() async {
    final n = epoch;
    if (!await authenticate()) return false;
    await protect(true);
    final k = await library.unlockKey();
    if (epoch != n) return false;
    key = k;
    epoch++;
    notifyListeners();
    return true;
  }

  void leave({bool background = false}) {
    epoch++;
    if (background) locked = true;
    key = null;
    navigator.currentState?.popUntil((route) => route.isFirst);
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();
    if (!locked) protect(p['lock']);
    notifyListeners();
  }

  Future<void> unlock() async {
    if (await authenticate()) {
      locked = false;
      await protect(p['lock']);
      notifyListeners();
    }
  }
}
