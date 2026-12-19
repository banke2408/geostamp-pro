import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'package:camera/camera.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gal/gal.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:uuid/uuid.dart';
import '../core/model.dart';
import '../core/state.dart';
import '../services/location.dart';
import '../services/stamp.dart';
import '../services/video.dart';
import '../services/private_capture.dart';
import 'common.dart';
import 'gallery.dart';
import 'settings.dart';
import 'welcome.dart';

class CameraScreen extends ConsumerStatefulWidget {
  const CameraScreen({super.key});
  @override
  ConsumerState<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends ConsumerState<CameraScreen>
    with WidgetsBindingObserver {
  late final AppState a = ref.read(session);
  Json get p => a.p;
  String t(String en, String hi) => a.t(en, hi);
  CameraController? camera;
  List<CameraDescription> cameras = [];
  int lens = 0, flash = 0, countdown = 0, seconds = 0, generation = 0;
  bool video = false,
      processing = false,
      away = false,
      booting = true,
      gpsOff = false,
      denied = false,
      approx = false,
      fetching = false;
  double zoom = 1, startZoom = 1, minZoom = 1, maxZoom = 1;
  double? heading;
  Offset? focus;
  Fix? fix;
  Fix? get fresh => fix?.usable(DateTime.now()) == true ? fix : null;
  ContextData? data;
  StreamSubscription<Position>? positions;
  StreamSubscription<CompassEvent>? compass;
  Timer? clock, focusTimer;
  Shot? recording;
  Stamp? videoStamp;
  DateTime? attempted;
  Uint8List? thumb;
  static const modes = [FlashMode.off, FlashMode.auto, FlashMode.always];
  static const flashes = [
    Icons.flash_off_rounded,
    Icons.flash_auto_rounded,
    Icons.flash_on_rounded,
  ];
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(open());
  }

  void repaint() {
    if (mounted) setState(() {});
  }

  void info(String msg) {
    if (mounted) notice(context, msg);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (away) return;
    if (state == AppLifecycleState.paused) {
      release();
    }
    if (state == AppLifecycleState.resumed && !processing && camera == null) {
      open();
    }
  }

  Future<void> release() async {
    generation++;
    clock?.cancel();
    positions?.cancel();
    compass?.cancel();
    final old = camera;
    camera = null;
    if (recording != null) {
      recording = null;
      videoStamp = null;
      try {
        final clip = await old!.stopVideoRecording();
        await File(clip.path).delete();
      } catch (_) {}
    }
    try {
      await old?.dispose();
    } catch (_) {}
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    focusTimer?.cancel();
    release();
    data?.dispose();
    super.dispose();
  }

  Future<void> open() async {
    if (!mounted || away) return;
    final n = ++generation;
    booting = true;
    repaint();
    clock?.cancel();
    clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (recording != null) {
        seconds++;
        if (seconds >= 30 && !processing) capture();
      }
      if (fresh != null) enrich(fresh!);
      repaint();
    });
    unawaited(gps(n));
    unawaited(latest(n));
    CameraController? next;
    try {
      if (!await Permission.camera.isGranted) return;
      cameras = await availableCameras();
      if (cameras.isEmpty || n != generation) return;
      lens = lens % cameras.length;
      next = CameraController(
        cameras[lens],
        video ? ResolutionPreset.high : ResolutionPreset.max,
        enableAudio: video && p['audio'],
        imageFormatGroup: a.private
            ? (Platform.isIOS
                  ? ImageFormatGroup.bgra8888
                  : ImageFormatGroup.yuv420)
            : null,
      );
      await next.initialize();
      minZoom = await next.getMinZoomLevel();
      maxZoom = await next.getMaxZoomLevel();
      zoom = 1.0.clamp(minZoom, maxZoom);
      flash = 0;
      try {
        await next.setFlashMode(FlashMode.off);
      } catch (_) {}
      if (n != generation) {
        await next.dispose();
        return;
      }
      camera = next;
    } catch (_) {
      await next?.dispose();
      info(
        t(
          'Camera unavailable. Check access or try again.',
          'कैमरा उपलब्ध नहीं है। अनुमति जाँचें।',
        ),
      );
    } finally {
      if (n == generation) {
        booting = false;
        repaint();
      }
    }
  }

  Future<void> latest(int n) async {
    final key = a.key;
    try {
      final list = await a.library.list(key);
      final b = list.isEmpty
          ? null
          : await a.library.read(list.first, key, 'thumb');
      if (n == generation) {
        thumb = b;
        repaint();
      }
    } catch (_) {
      if (n == generation) {
        info(t('Cannot read the library', 'लाइब्रेरी नहीं खुली'));
      }
    }
  }

  Future<void> gps(int n) async {
    fix = null;
    heading = null;
    denied = false;
    gpsOff = false;
    try {
      gpsOff = !await Geolocator.isLocationServiceEnabled();
      final perm = await Geolocator.checkPermission();
      denied =
          perm != LocationPermission.always &&
          perm != LocationPermission.whileInUse;
      if (gpsOff || denied || n != generation) return;
      approx =
          await Geolocator.getLocationAccuracy() ==
          LocationAccuracyStatus.reduced;
      if (n != generation) return;
      positions =
          Geolocator.getPositionStream(
            locationSettings: const LocationSettings(
              accuracy: LocationAccuracy.high,
            ),
          ).listen(
            (v) {
              if (n != generation) return;
              fix = Fix(
                v.latitude,
                v.longitude,
                v.accuracy,
                v.altitudeAccuracy > 0 ? v.altitude : null,
                v.timestamp,
                mock: v.isMocked,
                approximate: approx,
              );
              if (fresh != null) enrich(fresh!);
              repaint();
            },
            onError: (_) {
              fix = null;
              repaint();
            },
          );
      compass = FlutterCompass.events?.listen(
        (e) {
          heading = e.heading;
        },
        onError: (_) {
          heading = null;
        },
      );
    } catch (_) {
      denied = true;
    } finally {
      repaint();
    }
  }

  Future<void> enrich(Fix f) async {
    if (fetching ||
        recording != null ||
        processing ||
        away ||
        a.private ||
        !(p['map'] || p['address'] || p['weather'])) {
      return;
    }
    final age = DateTime.now()
        .difference(attempted ?? DateTime(2000))
        .inSeconds;
    if (age < 10 || (data?.nearby(f) == true && age < 120)) return;
    attempted = DateTime.now();
    fetching = true;
    final n = generation, d = ContextData(f);
    Future<void> attempt(Future<void> Function() get) async {
      try {
        await get();
      } catch (_) {
        /* Offline: retain the sensor reading only. */
      }
    }

    await Future.wait([
      if (p['address'])
        attempt(() async {
          d.address = await reverse(f);
        }),
      if (p['weather'])
        attempt(() async {
          d.weather = await weatherAt(f);
        }),
      if (p['map'] && p['showMap']) attempt(() => loadMap(d)),
    ]);
    fetching = false;
    if (!mounted || n != generation || recording != null || processing) {
      d.dispose();
      return;
    }
    data?.dispose();
    data = d;
    repaint();
  }

  Shot shot(Fix? f, {String id = '••••••••'}) {
    final d = f != null && data?.nearby(f) == true ? data : null;
    return Shot(
      id,
      DateTime.now(),
      fix: f,
      address: d?.address ?? '',
      weather: d?.weather ?? '',
      heading: heading,
      project: p['project'],
      video: video,
    );
  }

  Future<void> visit(Widget screen) async {
    if (recording != null || processing) return;
    away = true;
    await release();
    if (mounted) await push(context, screen);
    if (video && p['audio'] && !await Permission.microphone.isGranted) {
      video = false;
    }
    if (!mounted) return;
    data?.dispose();
    data = null;
    attempted = null;
    away = false;
    await open();
  }

  Future<void> restart() async {
    await release();
    if (mounted) await open();
  }

  Future<void> mode(bool movie) async {
    if (movie == video || processing || recording != null || booting) return;
    if (movie && p['audio'] && !await Permission.microphone.isGranted) {
      if (!mounted ||
          !await confirm(
            context,
            a,
            t('Record sound?', 'आवाज़ रिकॉर्ड करें?'),
            t(
              'Microphone access is used only for video with audio.',
              'माइक्रोफ़ोन सिर्फ़ आवाज़ वाले वीडियो के लिए है।',
            ),
            t('Allow', 'अनुमति दें'),
          ) ||
          !await Permission.microphone.request().isGranted) {
        a.set('audio', false);
        info(t('Silent video selected', 'बिना आवाज़ का वीडियो'));
      }
    }
    video = movie;
    await restart();
  }

  Future<void> capture() async {
    final cam = camera;
    if (cam == null || processing || !cam.value.isInitialized) return;
    final n = generation, key = a.key;
    processing = true;
    repaint();
    bool withoutLocation = false;
    Entry? saved;
    File? file;
    try {
      if (recording == null) {
        for (countdown = p['timer']; countdown > 0; countdown--) {
          repaint();
          await Future<void>.delayed(const Duration(seconds: 1));
          if (!mounted || n != generation) return;
        }
        if (fresh == null) {
          withoutLocation = true;
          if (!mounted ||
              !await confirm(
                context,
                a,
                t('No current GPS fix', 'ताज़ा GPS नहीं मिला'),
                t(
                  'Location is missing or older than 30 seconds. Wait for a fix or save with no location.',
                  'स्थान उपलब्ध नहीं या 30 सेकंड से पुराना है। प्रतीक्षा करें या बिना स्थान सहेजें।',
                ),
                t('Without location', 'बिना स्थान'),
                no: t('Wait', 'प्रतीक्षा करें'),
              )) {
            return;
          }
        } else if (fresh!.mock) {
          if (!mounted ||
              !await confirm(
                context,
                a,
                t('Mock location detected', 'नकली स्थान का संकेत'),
                t(
                  'The device flagged this position as simulated. It will be marked on the stamp.',
                  'डिवाइस ने इस स्थान को नकली बताया है। स्टैम्प पर चेतावनी दिखेगी।',
                ),
                t('Continue', 'जारी रखें'),
              )) {
            return;
          }
        }
      }
      if (!mounted || n != generation) return;
      final s =
          recording ??
          shot(withoutLocation ? null : fresh, id: const Uuid().v4());
      final stamp =
          videoStamp ?? Stamp(s, Json.of(p), data: data, logo: a.logo);
      if (video && recording == null) {
        await cam.startVideoRecording();
        recording = s;
        videoStamp = stamp;
        seconds = 0;
        return;
      }
      Uint8List? original;
      if (key != null) {
        original = await privateCapture(cam);
      } else {
        final raw = video
            ? await cam.stopVideoRecording()
            : await cam.takePicture();
        file = File(raw.path);
        if (!video) {
          original = await file.readAsBytes();
          await file.delete();
          file = null;
        }
      }
      recording = null;
      videoStamp = null;
      repaint();
      final output = video
          ? await stampVideo(file!, stamp)
          : await stampPhoto(original!, stamp);
      saved = await a.library.save(
        s,
        output,
        key,
        original: p['original'] ? original : null,
        sign: p['sign'],
      );
      if (key == null && p['photos']) {
        try {
          if (video) {
            await Gal.putVideo(a.library.file(s.id, 'mp4').path);
          } else {
            await Gal.putImageBytes(output.bytes, name: 'GeoStamp-${s.id}');
          }
        } catch (_) {
          info(
            t(
              'Saved in app only. Check Photos access.',
              'ऐप में सहेजा गया। फ़ोटो की अनुमति जाँचें।',
            ),
          );
        }
      }
      if (n == generation) {
        thumb = output.thumb;
        HapticFeedback.lightImpact();
        if (!p['review']) info(t('Saved', 'सहेजा गया'));
      }
    } catch (e) {
      debugPrint('Capture failed: ${e.runtimeType}');
      recording = null;
      videoStamp = null;
      info(
        t(
          'Capture failed. Check free space and camera access.',
          'सहेजा नहीं गया। स्टोरेज और अनुमति जाँचें।',
        ),
      );
    } finally {
      if (file != null && await file.exists()) await file.delete();
      processing = false;
      countdown = 0;
      repaint();
    }
    if (saved != null && mounted && n == generation && p['review']) {
      await visit(Viewer(saved));
    }
  }

  Future<void> vault() async {
    if (a.private) {
      a.leave();
      return;
    }
    try {
      if (!await a.enter()) {
        info(
          t(
            'Set up a device lock and authenticate to enter.',
            'डिवाइस लॉक लगाएँ और पहचान सत्यापित करें।',
          ),
        );
      }
    } catch (_) {
      info(t('Vault key unavailable.', 'वॉल्ट कुंजी उपलब्ध नहीं है।'));
    }
  }

  Future<void> changeFlash() async {
    final next = video || a.private ? (flash == 0 ? 2 : 0) : (flash + 1) % 3;
    try {
      await camera?.setFlashMode(
        (video || a.private) && next == 2 ? FlashMode.torch : modes[next],
      );
      flash = next;
      repaint();
    } catch (_) {
      info(t('Flash unavailable', 'फ़्लैश उपलब्ध नहीं है'));
    }
  }

  Future<void> status() async {
    final f = fresh;
    final details = f != null
        ? '${f.coords}\n${shot(f).metrics}\n${DateTime.now().difference(f.at).inSeconds} s · ${f.mock
              ? t('Mock', 'नकली')
              : f.approximate
              ? t('Approximate', 'अनुमानित')
              : t('Precise access', 'सटीक अनुमति')}'
        : gpsOff
        ? t('Location services are off.', 'स्थान सेवा बंद है।')
        : denied
        ? t('Location access is off.', 'स्थान अनुमति बंद है।')
        : t(
            'Waiting for a reading less than 30 seconds old.',
            '30 सेकंड से कम पुराने स्थान की प्रतीक्षा है।',
          );
    if (await confirm(
      context,
      a,
      t('Location status', 'स्थान की स्थिति'),
      details,
      t('Settings', 'सेटिंग'),
      no: t('Close', 'बंद करें'),
    )) {
      if (gpsOff) {
        await Geolocator.openLocationSettings();
      } else if (denied) {
        await visit(const Welcome(permissions: true));
      } else {
        await visit(const SettingsPage());
      }
    }
  }

  Widget icon(
    IconData icon,
    String tip,
    VoidCallback action, {
    bool active = false,
  }) => IconButton(
    tooltip: tip,
    onPressed: processing || recording != null ? null : action,
    icon: Icon(icon, color: active ? sky : Colors.white, size: 23),
  );
  Widget finder() {
    final cam = camera;
    if (cam == null) {
      return Center(
        child: booting
            ? const CircularProgressIndicator()
            : SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Mark(),
                    const SizedBox(height: 14),
                    Text(
                      t('Camera access needed', 'कैमरा अनुमति आवश्यक है'),
                      style: const TextStyle(color: Colors.white, fontSize: 17),
                    ),
                    const SizedBox(height: 14),
                    FilledButton(
                      onPressed: () => visit(const Welcome(permissions: true)),
                      child: Text(t('Review permissions', 'अनुमति देखें')),
                    ),
                    TextButton(
                      onPressed: restart,
                      child: Text(
                        t('Try again', 'फिर प्रयास करें'),
                        style: const TextStyle(color: sky),
                      ),
                    ),
                  ],
                ),
              ),
      );
    }
    final f = fresh;
    final good = f != null && !f.mock && !f.approximate && f.accuracy <= 25;
    return LayoutBuilder(
      builder: (ctx, b) {
        final size = b.biggest;
        final wide = size.width > size.height;
        final ratio = wide ? cam.value.aspectRatio : 1 / cam.value.aspectRatio;
        final w = math.max(size.width, size.height * ratio), h = w / ratio;
        return GestureDetector(
          onTapUp: (e) async {
            focus = e.localPosition;
            repaint();
            focusTimer?.cancel();
            focusTimer = Timer(const Duration(seconds: 2), () {
              focus = null;
              repaint();
            });
            final point = Offset(
              (e.localPosition.dx + (w - size.width) / 2) / w,
              (e.localPosition.dy + (h - size.height) / 2) / h,
            );
            try {
              await cam.setFocusPoint(point);
              await cam.setExposurePoint(point);
            } catch (_) {
              info(t('Focus unavailable', 'फ़ोकस उपलब्ध नहीं है'));
            }
          },
          onScaleStart: (_) => startZoom = zoom,
          onScaleUpdate: (d) async {
            if (d.pointerCount < 2) return;
            try {
              final z = (startZoom * d.scale).clamp(minZoom, maxZoom);
              await cam.setZoomLevel(z);
              zoom = z;
              repaint();
            } catch (_) {}
          },
          child: Stack(
            fit: StackFit.expand,
            clipBehavior: Clip.hardEdge,
            children: [
              Positioned(
                left: (size.width - w) / 2,
                top: (size.height - h) / 2,
                width: w,
                height: h,
                child: CameraPreview(cam),
              ),
              if (p['grid']) CustomPaint(painter: _Grid()),
              IgnorePointer(
                child: CustomPaint(
                  painter:
                      videoStamp ?? Stamp(shot(f), p, data: data, logo: a.logo),
                ),
              ),
              Align(
                alignment: p['position'] == 1
                    ? Alignment.bottomCenter
                    : Alignment.topCenter,
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Wrap(
                    spacing: 8,
                    alignment: WrapAlignment.center,
                    children: [
                      ActionChip(
                        backgroundColor: Colors.black.withValues(alpha: .68),
                        side: BorderSide.none,
                        avatar: Icon(
                          Icons.gps_fixed,
                          color: good ? const Color(0xff69efb7) : Colors.amber,
                          size: 15,
                        ),
                        label: Text(
                          f == null
                              ? (gpsOff
                                    ? 'GPS OFF'
                                    : denied
                                    ? 'GPS —'
                                    : t('Finding GPS', 'GPS खोज'))
                              : '${f.mock
                                    ? 'MOCK'
                                    : f.approximate
                                    ? '≈ GPS'
                                    : 'GPS'} ±${f.accuracy.ceil()} m',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        onPressed: recording == null ? status : null,
                      ),
                      if (recording != null)
                        Chip(
                          backgroundColor: Colors.red,
                          side: BorderSide.none,
                          label: Text(
                            '● 00:${seconds.toString().padLeft(2, '0')}',
                            style: const TextStyle(color: Colors.white),
                          ),
                        ),
                      if (a.private)
                        Chip(
                          backgroundColor: blue,
                          side: BorderSide.none,
                          label: Text(
                            t('Vault', 'वॉल्ट'),
                            style: const TextStyle(color: Colors.white),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              if (focus != null)
                Positioned(
                  left: focus!.dx - 30,
                  top: focus!.dy - 30,
                  child: Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: sky, width: 2),
                    ),
                  ),
                ),
              if (processing)
                ColoredBox(
                  color: Colors.black38,
                  child: Center(
                    child: countdown > 0
                        ? Text(
                            '$countdown',
                            style: const TextStyle(
                              fontSize: 68,
                              color: Colors.white,
                            ),
                          )
                        : const CircularProgressIndicator(color: Colors.white),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(session);
    final wide = MediaQuery.orientationOf(context) == Orientation.landscape;
    final ratio = frameRatio(video ? 2 : p['ratio'], wide);
    Widget bar(List<Widget> children) => Flex(
      direction: wide ? Axis.vertical : Axis.horizontal,
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: children,
    );
    final tools = bar([
      icon(
        flashes[flash],
        t('Flash', 'फ़्लैश'),
        changeFlash,
        active: flash != 0,
      ),
      icon(
        p['timer'] == 0
            ? Icons.timer_off_outlined
            : p['timer'] == 3
            ? Icons.timer_3_outlined
            : Icons.timer_10_outlined,
        t('Timer', 'टाइमर'),
        () => a.set('timer', {0: 3, 3: 10, 10: 0}[p['timer']]),
        active: p['timer'] != 0,
      ),
      if (!video)
        TextButton(
          onPressed: processing
              ? null
              : () => a.set('ratio', (p['ratio'] + 1) % 3),
          child: Text(
            ['4:3', '1:1', '16:9'][p['ratio']],
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      icon(
        Icons.grid_3x3,
        t('Grid', 'ग्रिड'),
        () => a.set('grid', !p['grid']),
        active: p['grid'],
      ),
      icon(
        a.private ? Icons.lock : Icons.lock_open_rounded,
        t('Secure mode', 'सुरक्षित मोड'),
        vault,
        active: a.private,
      ),
      icon(
        Icons.tune_rounded,
        t('Settings', 'सेटिंग'),
        () => visit(const SettingsPage()),
      ),
    ]);
    final shutter = bar([
      IconButton(
        tooltip: t('Gallery', 'गैलरी'),
        onPressed: processing || recording != null
            ? null
            : () => visit(const Gallery()),
        icon: Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            color: const Color(0xff1b202a),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white30),
            image: thumb == null
                ? null
                : DecorationImage(
                    image: MemoryImage(thumb!),
                    fit: BoxFit.cover,
                  ),
          ),
          child: thumb == null
              ? const Icon(Icons.photo_library_outlined, color: Colors.white)
              : null,
        ),
      ),
      Semantics(
        button: true,
        label: recording == null
            ? t('Capture', 'फ़ोटो लें')
            : t('Stop', 'रोकें'),
        child: GestureDetector(
          onTap: capture,
          child: Container(
            width: 76,
            height: 76,
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: video ? Colors.white : sky, width: 3),
            ),
            child: Center(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                height: recording == null ? 60 : 31,
                width: recording == null ? 60 : 31,
                decoration: BoxDecoration(
                  color: video ? Colors.redAccent : Colors.white,
                  borderRadius: BorderRadius.circular(
                    recording == null ? 32 : 8,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      IconButton.filledTonal(
        style: IconButton.styleFrom(
          backgroundColor: const Color(0xff1b202a),
          fixedSize: const Size.square(50),
        ),
        tooltip: t('Flip camera', 'कैमरा बदलें'),
        onPressed: processing || recording != null || cameras.length < 2
            ? null
            : () {
                final front =
                    cameras[lens].lensDirection == CameraLensDirection.front;
                final next = cameras.indexWhere(
                  (c) =>
                      c.lensDirection ==
                      (front
                          ? CameraLensDirection.back
                          : CameraLensDirection.front),
                );
                lens = next < 0 ? (lens + 1) % cameras.length : next;
                restart();
              },
        icon: const Icon(Icons.cameraswitch_outlined, color: Colors.white),
      ),
    ]);
    final choices = bar([
      icon(
        Icons.layers_outlined,
        t('Stamps', 'स्टैम्प'),
        () => visit(const Templates()),
        active: true,
      ),
      TextButton(
        onPressed: () => mode(false),
        child: Text(
          t('PHOTO', 'फ़ोटो'),
          style: TextStyle(
            color: video ? Colors.white54 : sky,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      if (!a.private)
        TextButton(
          onPressed: () => mode(true),
          child: Text(
            t('VIDEO', 'वीडियो'),
            style: TextStyle(
              color: video ? sky : Colors.white54,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      TextButton(
        onPressed: () async {
          if (camera == null) return;
          final v = (zoom >= 1.9 ? 1.0 : 2.0).clamp(minZoom, maxZoom);
          try {
            await camera!.setZoomLevel(v);
            zoom = v;
            repaint();
          } catch (_) {}
        },
        child: Text(
          '${zoom.toStringAsFixed(1)}×',
          style: const TextStyle(color: Colors.white),
        ),
      ),
    ]);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: night,
        body: SafeArea(
          child: Flex(
            direction: wide ? Axis.horizontal : Axis.vertical,
            children: [
              SizedBox(
                height: wide ? null : 52,
                width: wide ? 62 : null,
                child: tools,
              ),
              Expanded(
                child: Center(
                  child: AspectRatio(
                    aspectRatio: ratio,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(18),
                      child: ColoredBox(
                        color: const Color(0xff141820),
                        child: finder(),
                      ),
                    ),
                  ),
                ),
              ),
              SizedBox(
                height: wide ? null : 52,
                width: wide ? 78 : null,
                child: choices,
              ),
              SizedBox(
                height: wide ? null : 96,
                width: wide ? 94 : null,
                child: shutter,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Grid extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final paint = Paint()..color = Colors.white38;
    for (final f in [1 / 3, 2 / 3]) {
      c.drawLine(Offset(s.width * f, 0), Offset(s.width * f, s.height), paint);
      c.drawLine(Offset(0, s.height * f), Offset(s.width, s.height * f), paint);
    }
  }

  @override
  bool shouldRepaint(_Grid old) => false;
}
