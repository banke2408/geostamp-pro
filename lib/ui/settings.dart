import 'dart:convert';
import 'dart:io';
import 'package:gal/gal.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import '../core/model.dart';
import '../core/state.dart';
import '../services/stamp.dart';
import 'common.dart';
import 'welcome.dart';

class Toggle extends StatelessWidget {
  const Toggle(this.a, this.k, this.label, {this.body, this.check, super.key});
  final AppState a;
  final String k, label;
  final String? body;
  final Future<bool> Function(bool)? check;
  @override
  Widget build(BuildContext context) => SwitchListTile(
    title: Text(label),
    subtitle: body == null ? null : Text(body!),
    value: a.p[k],
    onChanged: (v) async {
      if (check == null || await check!(v)) {
        a.set(k, v);
      }
    },
  );
}

Widget options(
  AppState a,
  String k,
  String title,
  List<String> values, {
  List<int>? keys,
}) => ListTile(
  title: Text(title),
  trailing: DropdownButton<int>(
    value: a.p[k],
    underline: const SizedBox(),
    onChanged: (v) => a.set(k, v),
    items: [
      for (int i = 0; i < values.length; i++)
        DropdownMenuItem(value: keys?[i] ?? i, child: Text(values[i])),
    ],
  ),
);
Widget field(AppState a, String k, String label) => Padding(
  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
  child: TextFormField(
    initialValue: a.p[k],
    maxLength: 45,
    onChanged: (v) => a.set(k, v),
    decoration: InputDecoration(
      border: const OutlineInputBorder(),
      labelText: label,
      counterText: '',
    ),
  ),
);

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = ref.watch(session), t = a.t;
    Widget link(IconData icon, String text, Widget target) => ListTile(
      onTap: () => push(context, target),
      leading: Icon(icon),
      title: Text(text),
      trailing: const Icon(Icons.chevron_right),
    );
    Widget online(String key, String title, String consent) => Toggle(
      a,
      key,
      title,
      check: (v) async =>
          !v ||
          await confirm(context, a, title, consent, t('I agree', 'सहमत हूँ')),
    );
    return Scaffold(
      appBar: AppBar(title: Text(t('Settings', 'सेटिंग'))),
      body: ListView(
        children: [
          link(
            Icons.layers_outlined,
            t('Stamp studio', 'स्टैम्प स्टूडियो'),
            const Templates(),
          ),
          link(
            Icons.shield_outlined,
            t('Privacy & security', 'गोपनीयता और सुरक्षा'),
            const Security(),
          ),
          if (!a.private)
            link(
              Icons.verified_user_outlined,
              t('Permissions', 'अनुमतियाँ'),
              const Welcome(permissions: true),
            ),
          Section(t('Camera', 'कैमरा')),
          if (!a.private)
            field(a, 'project', t('Project folder', 'प्रोजेक्ट फ़ोल्डर')),
          options(
            a,
            'quality',
            t('JPEG quality', 'JPEG गुणवत्ता'),
            ['80%', '90%', '94%', '100%'],
            keys: [80, 90, 94, 100],
          ),
          Toggle(a, 'review', t('Review after capture', 'लेने के बाद देखें')),
          Toggle(
            a,
            'original',
            t('Keep original photo', 'मूल फ़ोटो रखें'),
            body: t(
              'Unedited originals may retain camera metadata.',
              'मूल फ़ोटो में कैमरे की जानकारी रह सकती है।',
            ),
          ),
          if (!a.private) ...[
            Toggle(
              a,
              'photos',
              t('Save to device gallery', 'डिवाइस गैलरी में सहेजें'),
              body: t(
                'Standard captures only. Save permission may be required.',
                'केवल सामान्य फ़ोटो और वीडियो।',
              ),
              check: (v) async {
                if (!v ||
                    await Gal.hasPermission() ||
                    await Gal.requestPermission()) {
                  return true;
                }
                if (context.mounted &&
                    await confirm(
                      context,
                      a,
                      t('Saving denied', 'अनुमति नहीं मिली'),
                      t(
                        'Allow adding photos in Settings.',
                        'सेटिंग में अनुमति दें।',
                      ),
                      t('Settings', 'सेटिंग'),
                    )) {
                  await openAppSettings();
                }
                return false;
              },
            ),
            Toggle(
              a,
              'audio',
              t('Video with audio', 'आवाज़ सहित वीडियो'),
              body: t(
                '30 second clips · GPS fixed at recording start',
                '30 सेकंड · शुरू का GPS स्टैम्प',
              ),
            ),
            Section(t('Optional online services', 'वैकल्पिक ऑनलाइन सेवाएँ')),
            online(
              'address',
              t('Street address', 'पूरा पता'),
              t(
                'Send coordinates to your system geocoder to look up addresses while the camera is open?',
                'कैमरा खुला होने पर पता खोजने के लिए डिवाइस की जियोकोडिंग सेवा को स्थान भेजें?',
              ),
            ),
            online(
              'map',
              t('Map thumbnail', 'नक्शा'),
              t(
                'Fetch visible map tiles from OpenStreetMap? Your IP and map area are shared. Tiles are cached locally.',
                'OpenStreetMap से नक्शा लें? IP और क्षेत्र साझा होंगे। नक्शा डिवाइस में कैश होगा।',
              ),
            ),
            online(
              'weather',
              t('Temperature', 'तापमान'),
              t(
                'Send rounded coordinates to Open-Meteo for current temperature while the camera is open?',
                'तापमान के लिए अनुमानित स्थान Open-Meteo को भेजें?',
              ),
            ),
          ] else
            Padding(
              padding: const EdgeInsets.all(18),
              child: Text(
                t(
                  'Vault capture is offline. Online lookups, public saving and video are disabled.',
                  'वॉल्ट में ऑनलाइन सेवा, सार्वजनिक सेव और वीडियो बंद हैं।',
                ),
              ),
            ),
          Section(t('Preferences', 'पसंद')),
          options(a, 'theme', t('Appearance', 'थीम'), [
            t('System', 'सिस्टम'),
            t('Light', 'लाइट'),
            t('Dark', 'डार्क'),
          ]),
          Toggle(a, 'hi', 'हिन्दी', body: 'English / हिन्दी'),
          link(
            Icons.storage_outlined,
            t('Storage', 'स्टोरेज'),
            const StoragePage(),
          ),
          link(
            Icons.info_outline,
            t('About & privacy policy', 'परिचय और गोपनीयता नीति'),
            const Policy(),
          ),
          const SizedBox(height: 36),
        ],
      ),
    );
  }
}

class Security extends ConsumerWidget {
  const Security({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = ref.watch(session), t = a.t;
    return Scaffold(
      appBar: AppBar(
        title: Text(t('Privacy & security', 'गोपनीयता और सुरक्षा')),
      ),
      body: ListView(
        children: [
          ListTile(
            leading: const Icon(Icons.lock_outline),
            title: Text(t('Private vault', 'निजी वॉल्ट')),
            subtitle: Text(
              t(
                'Use the lock on the camera to switch albums. Device authentication is required. Vault photos are encrypted and lock when you leave the app.',
                'कैमरे पर ताला दबाकर एल्बम बदलें। डिवाइस लॉक ज़रूरी है। ऐप छोड़ते ही एन्क्रिप्टेड वॉल्ट बंद हो जाता है।',
              ),
            ),
          ),
          Toggle(
            a,
            'lock',
            t('Lock entire app', 'पूरा ऐप लॉक करें'),
            body: t(
              'Require biometrics or device lock on return.',
              'लौटने पर बायोमेट्रिक या डिवाइस लॉक आवश्यक है।',
            ),
            check: (v) async {
              if (!await a.authenticate()) {
                if (context.mounted) {
                  notice(
                    context,
                    t('Device authentication required', 'डिवाइस लॉक आवश्यक है'),
                  );
                }
                return false;
              }
              await a.protect(v || a.private);
              return true;
            },
          ),
          Toggle(
            a,
            'metadata',
            t('Include GPS in JPEG EXIF', 'JPEG EXIF में GPS जोड़ें'),
            body: t(
              'Off removes GPS tags from stamped JPEGs. Visible locations and QR codes are still readable.',
              'बंद करने पर स्टैम्प लगी JPEG के GPS टैग हटते हैं। चित्र पर स्थान और QR दिखते रहेंगे।',
            ),
          ),
          Toggle(
            a,
            'sign',
            t('Sign capture records', 'रिकॉर्ड पर डिजिटल हस्ताक्षर'),
            body: t(
              'SHA-256 is always recorded. Add a device Ed25519 signature. Neither verifies the truth of GPS or the clock.',
              'SHA-256 हमेशा दर्ज होता है। डिवाइस हस्ताक्षर जोड़ें। इससे स्थान या समय सत्यापित नहीं होते।',
            ),
          ),
        ],
      ),
    );
  }
}

class Templates extends ConsumerWidget {
  const Templates({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = ref.watch(session), p = a.p, t = a.t;
    final index = p['template'] as int;
    final titles = p['hi']
        ? [
            'क्लासिक GPS',
            'प्रीमियम ब्लैक',
            'मिनिमल व्हाइट',
            'ग्लास',
            'निर्माण स्थल',
            'सरकारी सर्वेक्षण',
            'यात्रा',
            'व्यावसायिक सत्यापन',
          ]
        : templates;
    Widget slider(String k, String label, double min, double max) => ListTile(
      title: Text(label),
      subtitle: Slider(
        value: p[k],
        min: min,
        max: max,
        onChanged: (v) => a.set(k, v),
      ),
    );
    return Scaffold(
      appBar: AppBar(title: Text(t('Stamp studio', 'स्टैम्प स्टूडियो'))),
      body: ListView(
        children: [
          Container(
            height: 202,
            margin: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              gradient: const LinearGradient(
                colors: [Color(0xff6992ae), Color(0xff1e314b)],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
            ),
            child: CustomPaint(
              painter: Stamp(
                Shot('••••••••', DateTime.now(), project: p['project']),
                p,
                logo: a.logo,
              ),
            ),
          ),
          Section(t('Templates', 'टेम्पलेट')),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(
              spacing: 8,
              children: [
                for (int i = 0; i < templates.length; i++)
                  ChoiceChip(
                    label: Text(titles[i]),
                    selected: index == i,
                    onSelected: (_) {
                      a.set('tone', i);
                      a.set('opacity', i == 3 ? 0.52 : 0.86);
                      a.set(
                        'font',
                        i == 5
                            ? 2
                            : i == 6
                            ? 1
                            : 0,
                      );
                      a.set('template', i);
                    },
                  ),
              ],
            ),
          ),
          Section(t('Style', 'शैली')),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(
              children: [
                for (int i = 0; i < accents.length; i++)
                  IconButton(
                    onPressed: () => a.set('tone', i),
                    icon: CircleAvatar(
                      radius: 15,
                      backgroundColor: Color(accents[i]),
                      child: p['tone'] == i
                          ? const Icon(
                              Icons.check,
                              size: 17,
                              color: Colors.black,
                            )
                          : null,
                    ),
                  ),
              ],
            ),
          ),
          options(a, 'font', t('Typeface', 'फ़ॉन्ट'), [
            'Sans',
            'Serif',
            'Mono',
          ]),
          options(a, 'date', t('Date format', 'दिनांक'), dateFormats),
          options(a, 'position', t('Position', 'स्थान'), [
            t('Bottom left', 'नीचे बाएँ'),
            t('Top left', 'ऊपर बाएँ'),
            t('Bottom right', 'नीचे दाएँ'),
          ]),
          slider(
            'opacity',
            t('Background opacity', 'पृष्ठभूमि की अपारदर्शिता'),
            .2,
            1,
          ),
          slider('mapSize', t('Map size', 'नक्शे का आकार'), .2, .35),
          Section(t('Visible fields', 'दिखने वाले विवरण')),
          for (final e in {
            'showMap': t(
              'Map · requires online consent',
              'नक्शा · ऑनलाइन सहमति ज़रूरी',
            ),
            'showAddress': t('Address', 'पता'),
            'showCoords': t('Coordinates', 'निर्देशांक'),
            'showTime': t('Date & time', 'समय और तारीख'),
            'showMetrics': t(
              'Accuracy, altitude, heading, weather',
              'सटीकता, ऊँचाई, दिशा और मौसम',
            ),
            'showId': t('Verification ID', 'सत्यापन ID'),
            'qr': t('Location QR code', 'स्थान का QR कोड'),
          }.entries)
            Toggle(a, e.key, e.value),
          if (!a.private) ...[
            Section(t('Branding', 'ब्रांडिंग')),
            field(
              a,
              'branding',
              t('Name, company or watermark', 'नाम, कंपनी या वॉटरमार्क'),
            ),
            ListTile(
              leading: const Icon(Icons.image_outlined),
              title: Text(t('Choose logo', 'लोगो चुनें')),
              onTap: () async {
                try {
                  final x = await ImagePicker().pickImage(
                    source: ImageSource.gallery,
                    maxWidth: 300,
                    maxHeight: 300,
                    requestFullMetadata: false,
                  );
                  if (x != null) {
                    final bytes = await x.readAsBytes();
                    (await decodeImage(bytes)).dispose();
                    a.set('logo', base64Encode(bytes));
                    await a.loadLogo();
                  }
                } catch (_) {
                  if (context.mounted) {
                    notice(context, t('Unable to load logo', 'लोगो नहीं खुला'));
                  }
                }
              },
              trailing: a.logo == null
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () {
                        a.set('logo', '');
                        a.loadLogo();
                      },
                    ),
            ),
          ],
          const SizedBox(height: 32),
        ],
      ),
    );
  }
}

class StoragePage extends ConsumerWidget {
  const StoragePage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = ref.watch(session), t = a.t;
    return Scaffold(
      appBar: AppBar(title: Text(t('Storage', 'स्टोरेज'))),
      body: ListView(
        children: [
          FutureBuilder(
            future: a.library.list(a.key),
            builder: (c, s) {
              final items = s.data ?? [];
              return ListTile(
                title: Text(t('Current album', 'वर्तमान एल्बम')),
                subtitle: Text(
                  '${items.length} · ${(items.fold<int>(0, (n, e) => n + e.size) / 1048576).toStringAsFixed(1)} MB',
                ),
              );
            },
          ),
          ListTile(
            title: Text(
              t('Clear stamp map cache', 'स्टैम्प नक्शा कैश साफ़ करें'),
            ),
            onTap: () async {
              final d = Directory(
                '${(await getTemporaryDirectory()).path}/mapTiles',
              );
              if (await d.exists()) await d.delete(recursive: true);
              if (context.mounted) {
                notice(context, t('Cache cleared', 'कैश साफ़ हुआ'));
              }
            },
          ),
          ListTile(
            title: Text(
              t(
                'Long press in the gallery to delete multiple items. Deleting local files cannot erase exported copies or guarantee physical erasure on flash storage.',
                'कई फ़ोटो हटाने के लिए गैलरी में देर तक दबाएँ। साझा की गई प्रतियाँ नहीं मिटेंगी। फ़्लैश स्टोरेज पर पूर्ण मिटने की गारंटी नहीं है।',
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class Policy extends ConsumerWidget {
  const Policy({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(session).t;
    return Scaffold(
      appBar: AppBar(title: Text(t('About & privacy', 'परिचय और गोपनीयता'))),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const Center(child: Mark()),
          const SizedBox(height: 18),
          const Center(child: Text('GeoStamp Pro   1.0.0')),
          const SizedBox(height: 24),
          Text(
            t(
              'Photos, timestamps, projects and GPS history are stored on this device. No analytics, advertising or automatic uploads. Standard items can also be saved in Photos, where your system sync settings apply. Delete items from each destination separately. Uninstalling may permanently lose your vault.',
              'फ़ोटो, समय, प्रोजेक्ट और GPS इतिहास डिवाइस पर रहते हैं। विज्ञापन, ट्रैकिंग या स्वतः अपलोड नहीं हैं। सामान्य फ़ोटो डिवाइस गैलरी से सिंक हो सकती हैं। हर जगह से अलग हटाएँ। ऐप हटाने पर वॉल्ट खो सकता है।',
            ),
          ),
          const SizedBox(height: 16),
          Text(
            t(
              'Location is used on the camera screen. Optional address lookup uses the device geocoder. Maps share the viewed area with OpenStreetMap. Temperature uses Open-Meteo. Turn these off in Settings. Sharing, navigation and exports can reveal your location. GPS readings, time and mock-location detection may be inaccurate.',
              'स्थान कैमरा स्क्रीन पर उपयोग होता है। सहमति मिलने पर पता डिवाइस जियोकोडर से, नक्शा OpenStreetMap से और तापमान Open-Meteo से आता है। सेटिंग में बंद करें। साझा करने और नेविगेशन से स्थान उजागर हो सकता है। GPS और समय गलत हो सकते हैं।',
            ),
          ),
          const SizedBox(height: 18),
          const Text(
            '© OpenStreetMap contributors · ODbL\nWeather by Open-Meteo · CC BY 4.0',
          ),
          TextButton(
            onPressed: () => showLicensePage(
              context: context,
              applicationName: 'GeoStamp Pro',
            ),
            child: Text(t('Licenses', 'लाइसेंस')),
          ),
        ],
      ),
    );
  }
}
