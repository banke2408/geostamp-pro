import 'dart:typed_data';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gal/gal.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';
import '../core/model.dart';
import '../core/state.dart';
import '../services/reports.dart';
import 'common.dart';

Future<bool> erase(BuildContext context, AppState a, List<Entry> items) async {
  final t = a.t;
  if (!await confirm(
    context,
    a,
    t('Delete ${items.length} item(s)?', '${items.length} आइटम हटाएँ?'),
    t(
      'Permanently remove these from the app, including originals. Copies saved to Photos or shared elsewhere remain.',
      'ऐप से मूल सहित हटाएँ। गैलरी और साझा की हुई प्रतियाँ रहेंगी।',
    ),
    t('Delete', 'हटाएँ'),
  )) {
    return false;
  }
  try {
    for (final e in items) {
      await a.library.remove(e);
    }
    return true;
  } catch (_) {
    if (context.mounted) {
      notice(context, t('Deletion failed', 'हटाया नहीं जा सका'));
    }
    return false;
  }
}

Future<void> showMap(
  BuildContext context,
  AppState a,
  List<Entry> items,
) async {
  final points = items.where((e) => e.shot.fix != null).toList();
  if (points.isEmpty) {
    notice(
      context,
      a.t('No locations in this selection', 'स्थान उपलब्ध नहीं है'),
    );
    return;
  }
  if (!await confirm(
    context,
    a,
    a.t('Show online map?', 'ऑनलाइन नक्शा दिखाएँ?'),
    a.t(
      'The visible area and IP will be sent to OpenStreetMap. Tiles may be cached on this device.',
      'दिखने वाला क्षेत्र और IP OpenStreetMap को भेजे जाएँगे। नक्शा कैश हो सकता है।',
    ),
    a.t('View map', 'नक्शा देखें'),
  )) {
    return;
  }
  if (!context.mounted) return;
  LatLng position(Entry e) => LatLng(e.shot.fix!.lat, e.shot.fix!.lon);
  final coords = points.map(position).toSet().toList();
  await push(
    context,
    Scaffold(
      appBar: AppBar(title: Text(a.t('Photo map', 'फ़ोटो नक्शा'))),
      body: FlutterMap(
        options: MapOptions(
          initialCenter: coords.first,
          initialZoom: 16,
          initialCameraFit: coords.length == 1
              ? null
              : CameraFit.coordinates(
                  coordinates: coords,
                  padding: const EdgeInsets.all(48),
                  maxZoom: 16,
                ),
        ),
        children: [
          TileLayer(
            urlTemplate: tiles,
            userAgentPackageName: packageId,
            maxNativeZoom: 19,
          ),
          MarkerLayer(
            markers: [
              for (final e in points)
                Marker(
                  point: position(e),
                  width: 46,
                  height: 46,
                  child: Builder(
                    builder: (ctx) => IconButton.filled(
                      onPressed: () => push(ctx, Viewer(e, fromMap: true)),
                      icon: const Icon(Icons.location_on),
                    ),
                  ),
                ),
            ],
          ),
          const Align(
            alignment: Alignment.bottomRight,
            child: ColoredBox(
              color: Colors.white,
              child: Text(
                '© OpenStreetMap contributors',
                style: TextStyle(fontSize: 12, color: Colors.black),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class Gallery extends ConsumerStatefulWidget {
  const Gallery({super.key});
  @override
  ConsumerState<Gallery> createState() => _GalleryState();
}

class _GalleryState extends ConsumerState<Gallery> {
  late final AppState a = ref.read(session);
  List<Entry> entries = [];
  bool favorites = false, loading = true;
  int group = 0;
  String search = '';
  final selected = <Entry>{};
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      entries = await a.library.list(a.key);
    } catch (_) {
      if (mounted) notice(context, a.t('Cannot read album', 'एल्बम नहीं खुला'));
    }
    if (mounted) {
      setState(() {
        loading = false;
        selected.clear();
      });
    }
  }

  void select(Entry e) => setState(() {
    if (!selected.remove(e)) selected.add(e);
  });
  @override
  Widget build(BuildContext context) {
    final t = a.t;
    final visible = entries
        .where(
          (e) =>
              (!favorites || e.favorite) &&
              '${e.shot.place} ${e.shot.project} ${e.shot.id} ${e.shot.fix?.coords}'
                  .toLowerCase()
                  .contains(search.toLowerCase()),
        )
        .toList();
    final items = selected.isEmpty ? visible : selected.toList();
    final groups = <String, List<Entry>>{};
    for (final e in visible) {
      final s = e.shot;
      final title = [
        DateFormat.yMMMd(a.p['hi'] ? 'hi' : 'en').format(s.time),
        s.place.isEmpty ? t('No location', 'स्थान नहीं') : s.place,
        s.project.isEmpty ? t('Unfiled', 'अन्य') : s.project,
      ][group];
      groups.putIfAbsent(title, () => []).add(e);
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(
          selected.isEmpty
              ? (a.private ? t('Vault', 'वॉल्ट') : t('Gallery', 'गैलरी'))
              : '${selected.length}',
        ),
        actions: [
          if (selected.isNotEmpty) ...[
            IconButton(
              onPressed: () => setState(selected.clear),
              icon: const Icon(Icons.close),
            ),
            IconButton(
              onPressed: () async {
                if (await erase(context, a, items)) await load();
              },
              icon: const Icon(Icons.delete_outline),
            ),
          ] else
            IconButton(
              onPressed: () => setState(() => favorites = !favorites),
              icon: Icon(favorites ? Icons.favorite : Icons.favorite_border),
            ),
          if (!a.private)
            IconButton(
              onPressed: () async {
                await showMap(context, a, items);
                await load();
              },
              icon: const Icon(Icons.map_outlined),
            ),
          PopupMenuButton<String>(
            enabled: items.isNotEmpty,
            onSelected: (v) => share(context, a, items, v),
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'media',
                child: Text(t('Share media', 'मीडिया भेजें')),
              ),
              PopupMenuItem(
                value: 'pdf',
                child: Text(t('PDF report', 'PDF रिपोर्ट')),
              ),
              PopupMenuItem(
                value: 'csv',
                child: Text(t('CSV history', 'CSV इतिहास')),
              ),
            ],
          ),
        ],
      ),
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  children: [
                    TextField(
                      onChanged: (s) => setState(() => search = s),
                      decoration: InputDecoration(
                        hintText: t(
                          'Search place, project or ID',
                          'स्थान, प्रोजेक्ट या ID खोजें',
                        ),
                        prefixIcon: const Icon(Icons.search),
                        filled: true,
                        border: OutlineInputBorder(
                          borderSide: BorderSide.none,
                          borderRadius: BorderRadius.circular(18),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    SegmentedButton<int>(
                      showSelectedIcon: false,
                      segments: [
                        ButtonSegment(
                          value: 0,
                          label: Text(t('Date', 'दिनांक')),
                        ),
                        ButtonSegment(
                          value: 1,
                          label: Text(t('Place', 'स्थान')),
                        ),
                        ButtonSegment(
                          value: 2,
                          label: Text(t('Project', 'प्रोजेक्ट')),
                        ),
                      ],
                      selected: {group},
                      onSelectionChanged: (v) =>
                          setState(() => group = v.first),
                    ),
                  ],
                ),
              ),
            ),
            if (visible.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: loading
                      ? const CircularProgressIndicator()
                      : Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              a.private
                                  ? Icons.lock_outline
                                  : Icons.photo_library_outlined,
                              size: 54,
                              color: sky,
                            ),
                            const SizedBox(height: 14),
                            Text(
                              t('No matching captures', 'कोई फ़ोटो नहीं मिली'),
                            ),
                            if (a.private)
                              Text(
                                t(
                                  'Take a photo with the blue lock on.',
                                  'नीले ताले के साथ फ़ोटो लें।',
                                ),
                              ),
                          ],
                        ),
                ),
              ),
            for (final g in groups.entries) ...[
              SliverToBoxAdapter(child: Section(g.key)),
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                sliver: SliverGrid.builder(
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 155,
                    mainAxisSpacing: 5,
                    crossAxisSpacing: 5,
                  ),
                  itemCount: g.value.length,
                  itemBuilder: (c, i) {
                    final e = g.value[i];
                    return GestureDetector(
                      onLongPress: () => select(e),
                      onTap: () async {
                        if (selected.isNotEmpty) {
                          select(e);
                          return;
                        }
                        await push(context, Viewer(e));
                        await load();
                      },
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            Thumb(e, key: ValueKey(e.shot.id)),
                            if (e.favorite)
                              const Positioned(
                                right: 6,
                                top: 6,
                                child: Icon(
                                  Icons.favorite,
                                  color: Colors.redAccent,
                                  size: 20,
                                ),
                              ),
                            if (e.shot.video)
                              const Center(
                                child: Icon(
                                  Icons.play_circle_fill,
                                  color: Colors.white,
                                ),
                              ),
                            if (selected.contains(e))
                              const ColoredBox(
                                color: Color(0x992578ff),
                                child: Icon(
                                  Icons.check_circle,
                                  color: Colors.white,
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class Thumb extends ConsumerStatefulWidget {
  const Thumb(this.entry, {super.key});
  final Entry entry;
  @override
  ConsumerState<Thumb> createState() => _ThumbState();
}

class _ThumbState extends ConsumerState<Thumb> {
  late final future = ref
      .read(session)
      .library
      .read(widget.entry, ref.read(session).key, 'thumb');
  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: future,
    builder: (_, s) => s.hasData
        ? Image.memory(s.data!, fit: BoxFit.cover)
        : s.hasError
        ? const Icon(Icons.broken_image_outlined)
        : const ColoredBox(color: Color(0x22336699)),
  );
}

class Viewer extends ConsumerStatefulWidget {
  const Viewer(this.entry, {super.key, this.fromMap = false});
  final Entry entry;
  final bool fromMap;
  @override
  ConsumerState<Viewer> createState() => _ViewerState();
}

class _ViewerState extends ConsumerState<Viewer> {
  late final AppState a = ref.read(session);
  late final Entry e = widget.entry;
  late final Shot s = e.shot;
  Uint8List? bytes;
  VideoPlayerController? player;
  bool failed = false, original = false, full = false;
  @override
  void initState() {
    super.initState();
    read();
  }

  Future<void> read() async {
    try {
      if (s.video) {
        player = VideoPlayerController.file(a.library.file(s.id, 'mp4'));
        await player!.initialize();
        player!.addListener(update);
      } else {
        bytes = await a.library.read(e, a.key);
        original = await a.library.file(s.id, 'original').exists();
      }
    } catch (_) {
      failed = true;
    }
    update();
  }

  void update() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    player?.removeListener(update);
    player?.dispose();
    super.dispose();
  }

  Future<void> export() async {
    final t = a.t;
    if (!await confirm(
      context,
      a,
      t('Save to device gallery?', 'डिवाइस गैलरी में सहेजें?'),
      t(
        'This creates a public copy with visible stamp details. Allow Photos access if prompted.',
        'दिखने वाले स्टैम्प सहित सार्वजनिक प्रति बनेगी। फ़ोटो अनुमति दें।',
      ),
      t('Save', 'सहेजें'),
    )) {
      return;
    }
    if (!mounted) return;
    try {
      if (s.video) {
        await Gal.putVideo(a.library.file(s.id, 'mp4').path);
      } else {
        await Gal.putImageBytes(bytes!, name: 'GeoStamp-${s.id}');
      }
      if (mounted) notice(context, t('Exported', 'निर्यात हो गया'));
    } catch (_) {
      if (mounted) {
        notice(
          context,
          t('Export failed. Check Photos permission.', 'फ़ोटो अनुमति जाँचें।'),
        );
      }
    }
  }

  Future<void> details() async {
    final t = a.t;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (c) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              t('Capture details', 'फ़ोटो विवरण'),
              style: Theme.of(c).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            for (final line in [
              s.project,
              s.when(0),
              s.address,
              s.fix?.coords ?? t('No GPS', 'बिना GPS'),
              s.metrics,
              if (s.fix?.mock == true) t('Mock location', 'नकली स्थान'),
              if (s.fix?.approximate == true) t('Approximate', 'अनुमानित'),
              if (s.fix != null) 'GPS · ${s.fix!.at.toUtc().toIso8601String()}',
              'ID · ${s.id}',
              'SHA-256 · ${e.hash}',
              if (e.signature != '') 'Ed25519 · ${e.signature}',
            ])
              if (line.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: SelectableText(line),
                ),
            FilledButton.icon(
              onPressed: () async {
                bool ok = false;
                try {
                  ok = await a.library.verify(e, a.key);
                } catch (_) {}
                if (c.mounted) Navigator.pop(c);
                if (mounted) {
                  notice(
                    context,
                    ok
                        ? t(
                            'Local integrity checks passed. GPS is not authenticated.',
                            'फ़ाइल सत्यापित है। GPS प्रमाणित नहीं है।',
                          )
                        : t('Verification failed', 'सत्यापन विफल'),
                  );
                }
              },
              icon: const Icon(Icons.verified_outlined),
              label: Text(t('Verify integrity', 'सत्यापन करें')),
            ),
            if (s.fix != null && !a.private) ...[
              if (!widget.fromMap)
                TextButton(
                  onPressed: () => showMap(c, a, [e]),
                  child: Text(t('View on map', 'नक्शा देखें')),
                ),
              TextButton(
                onPressed: () async {
                  if (await confirm(
                    c,
                    a,
                    t('Open Google Maps?', 'Google Maps खोलें?'),
                    t(
                      'Send these coordinates to Google Maps.',
                      'यह स्थान Google Maps को भेजें।',
                    ),
                    t('Open', 'खोलें'),
                  )) {
                    await launchUrl(
                      Uri.parse(s.fix!.maps),
                      mode: LaunchMode.externalApplication,
                    );
                  }
                },
                child: Text(
                  t('Google Maps directions', 'Google Maps पर रास्ता'),
                ),
              ),
            ],
            if (original)
              TextButton(
                onPressed: () => share(c, a, [e], 'original'),
                child: Text(
                  t(
                    'Export original with metadata',
                    'मेटाडेटा सहित मूल निर्यात करें',
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = a.t;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: full
          ? null
          : AppBar(
              backgroundColor: night,
              foregroundColor: Colors.white,
              title: Text('#${s.shortId}'),
              actions: [
                IconButton(
                  onPressed: () async {
                    await a.library.favorite(e, a.key);
                    update();
                  },
                  icon: Icon(
                    e.favorite ? Icons.favorite : Icons.favorite_border,
                  ),
                ),
                IconButton(
                  onPressed: details,
                  icon: const Icon(Icons.info_outline),
                ),
              ],
            ),
      body: SafeArea(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => setState(() => full = !full),
          child: Center(
            child: failed
                ? const Icon(Icons.broken_image, color: Colors.white)
                : bytes != null
                ? InteractiveViewer(
                    maxScale: 8,
                    child: Image.memory(bytes!, gaplessPlayback: true),
                  )
                : player?.value.isInitialized == true
                ? AspectRatio(
                    aspectRatio: player!.value.aspectRatio,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        VideoPlayer(player!),
                        IconButton.filled(
                          onPressed: () => player!.value.isPlaying
                              ? player!.pause()
                              : player!.play(),
                          icon: Icon(
                            player!.value.isPlaying
                                ? Icons.pause
                                : Icons.play_arrow,
                          ),
                        ),
                      ],
                    ),
                  )
                : const CircularProgressIndicator(),
          ),
        ),
      ),
      bottomNavigationBar: full
          ? null
          : SafeArea(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  IconButton(
                    color: Colors.white,
                    tooltip: t('Share', 'साझा करें'),
                    onPressed: () => share(context, a, [e], 'media'),
                    icon: const Icon(Icons.ios_share),
                  ),
                  IconButton(
                    color: Colors.white,
                    tooltip: t('Save to Photos', 'फ़ोटो में सहेजें'),
                    onPressed: export,
                    icon: const Icon(Icons.download_outlined),
                  ),
                  if (!widget.fromMap)
                    IconButton(
                      color: Colors.redAccent,
                      tooltip: t('Delete', 'हटाएँ'),
                      onPressed: () async {
                        if (await erase(context, a, [e]) && context.mounted) {
                          Navigator.pop(context);
                        }
                      },
                      icon: const Icon(Icons.delete_outline),
                    ),
                ],
              ),
            ),
    );
  }
}
