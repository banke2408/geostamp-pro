import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gal/gal.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';
import '../core/state.dart';
import 'common.dart';

class Welcome extends ConsumerStatefulWidget {
  const Welcome({super.key, this.permissions = false});
  final bool permissions;
  @override
  ConsumerState<Welcome> createState() => _WelcomeState();
}

class _WelcomeState extends ConsumerState<Welcome> {
  bool second = false, requesting = false;
  Future<void> request(AppState a) async {
    setState(() => requesting = true);
    try {
      await Permission.camera.request();
      if (await Geolocator.checkPermission() == LocationPermission.denied) {
        await Geolocator.requestPermission();
      }
      if (a.p['photos'] && !await Gal.hasPermission()) {
        await Gal.requestPermission();
      }
    } catch (_) {
      if (mounted) {
        notice(
          context,
          a.t('Check access in Settings', 'सेटिंग में अनुमति जाँचें'),
        );
      }
    }
    if (!mounted) return;
    if (widget.permissions) {
      Navigator.pop(context);
    } else {
      a.set('onboard', true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = ref.watch(session), t = a.t;
    final permissions = second || widget.permissions;
    Widget row(IconData icon, String title, String body) => ListTile(
      contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(
        backgroundColor: const Color(0xff152640),
        foregroundColor: sky,
        child: Icon(icon),
      ),
      title: Text(
        title,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w600,
        ),
      ),
      subtitle: Text(
        body,
        style: const TextStyle(color: Color(0xffadb9cb), height: 1.45),
      ),
    );
    return Scaffold(
      backgroundColor: night,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (ctx, b) => SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 12),
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: 540,
                  minHeight: (b.maxHeight - 24).clamp(0, double.infinity),
                ),
                child: Padding(
                  padding: EdgeInsets.zero,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          if (permissions)
                            BackButton(
                              color: Colors.white,
                              onPressed: () => widget.permissions
                                  ? Navigator.pop(context)
                                  : setState(() => second = false),
                            ),
                          const Spacer(),
                          TextButton.icon(
                            onPressed: () => a.set('hi', !a.p['hi']),
                            icon: const Icon(Icons.translate, color: sky),
                            label: Text(
                              t('हिन्दी', 'English'),
                              style: const TextStyle(color: sky),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      const Mark(size: 74),
                      const SizedBox(height: 22),
                      Text(
                        permissions
                            ? t('Choose your access', 'अनुमति चुनें')
                            : 'GeoStamp Pro',
                        style: const TextStyle(
                          fontSize: 33,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -1,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        permissions
                            ? t(
                                'You can skip permissions and change them later.',
                                'आप बाद में भी अनुमति बदल सकते हैं।',
                              )
                            : t(
                                'Capture the place, time and details of every field visit.',
                                'हर दौरे का स्थान, समय और विवरण तस्वीर में सहेजें।',
                              ),
                        style: const TextStyle(
                          color: Color(0xffc7d3e6),
                          height: 1.45,
                          fontSize: 18,
                        ),
                      ),
                      const SizedBox(height: 24),
                      if (!permissions) ...[
                        row(
                          Icons.pin_drop_outlined,
                          t('A location you can check', 'स्थान की जाँच'),
                          t(
                            'See GPS accuracy and freshness before you shoot.',
                            'फ़ोटो से पहले GPS की सटीकता और समय देखें।',
                          ),
                        ),
                        row(
                          Icons.layers_outlined,
                          t('Your stamp, your style', 'अपनी पसंद का स्टैम्प'),
                          t(
                            'Choose a layout, add your logo and preview it live.',
                            'लेआउट चुनें, लोगो जोड़ें और लाइव देखें।',
                          ),
                        ),
                        row(
                          Icons.lock_outline,
                          t('Private by default', 'गोपनीयता पहले'),
                          t(
                            'Online maps, addresses and weather stay off until you opt in.',
                            'आपकी सहमति तक ऑनलाइन नक्शे, पता और मौसम बंद रहेंगे।',
                          ),
                        ),
                      ] else ...[
                        row(
                          Icons.photo_camera_outlined,
                          t('Camera', 'कैमरा'),
                          t(
                            'Preview and capture only while the camera is open.',
                            'कैमरा खुला होने पर तस्वीर या वीडियो लें।',
                          ),
                        ),
                        row(
                          Icons.my_location,
                          t('Location while in use', 'ऐप उपयोग के दौरान स्थान'),
                          t(
                            'Precise access gives more accurate stamps. You can shoot without GPS.',
                            'सटीक स्टैम्प के लिए सही स्थान चुनें। बिना GPS भी फ़ोटो ले सकते हैं।',
                          ),
                        ),
                        row(
                          Icons.photo_library_outlined,
                          t('Save to Photos', 'फ़ोटो में सहेजें'),
                          t(
                            'Also save standard captures to the device gallery. Vault photos stay private.',
                            'सामान्य फ़ोटो डिवाइस में भी सहेजें। वॉल्ट की फ़ोटो निजी रहेंगी।',
                          ),
                        ),
                        Switch.adaptive(
                          value: a.p['photos'],
                          onChanged: (v) => a.set('photos', v),
                        ),
                      ],
                      const SizedBox(height: 22),
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: requesting
                              ? null
                              : () => permissions
                                    ? request(a)
                                    : setState(() => second = true),
                          iconAlignment: IconAlignment.end,
                          icon: const Icon(Icons.arrow_forward),
                          label: Text(
                            permissions
                                ? t('Request permissions', 'अनुमति माँगें')
                                : t('Get started', 'शुरू करें'),
                          ),
                        ),
                      ),
                      if (permissions)
                        Center(
                          child: TextButton(
                            onPressed: requesting
                                ? null
                                : () => widget.permissions
                                      ? openAppSettings()
                                      : a.set('onboard', true),
                            child: Text(
                              widget.permissions
                                  ? t('Open Settings', 'सेटिंग खोलें')
                                  : t('Skip for now', 'अभी छोड़ें'),
                              style: const TextStyle(color: sky),
                            ),
                          ),
                        ),
                      const SizedBox(height: 14),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
