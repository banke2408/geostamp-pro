import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import '../core/model.dart';

class ContextData {
  ContextData(this.fix);
  final Fix fix;
  String address = '', weather = '';
  ui.Image? map;
  Offset pin = Offset.zero;
  bool nearby(Fix f) =>
      Geolocator.distanceBetween(f.lat, f.lon, fix.lat, fix.lon) < 20;
  void dispose() => map?.dispose();
}

Future<String> reverse(Fix f) async {
  final p = (await placemarkFromCoordinates(f.lat, f.lon)).first;
  return [
        p.name,
        p.street,
        p.subLocality,
        p.locality,
        p.subAdministrativeArea,
        p.administrativeArea,
        p.postalCode,
        p.country,
      ]
      .whereType<String>()
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toSet()
      .join(', ');
}

Future<String> weatherAt(Fix f) async {
  final u = Uri.https('api.open-meteo.com', '/v1/forecast', {
    'latitude': f.lat.toStringAsFixed(3),
    'longitude': f.lon.toStringAsFixed(3),
    'current': 'temperature_2m',
  });
  final r = await http.get(u).timeout(const Duration(seconds: 7));
  final temp = jsonDecode(r.body)['current']['temperature_2m'] as num;
  return '${temp.toStringAsFixed(1)} °C · Open-Meteo';
}

Offset world(Fix f) {
  const s = 256.0 * 65536;
  final lat = f.lat.clamp(-85.0511, 85.0511) * math.pi / 180;
  return Offset(
    (f.lon + 180) / 360 * s,
    (1 - math.log(math.tan(lat) + 1 / math.cos(lat)) / math.pi) / 2 * s,
  );
}

Future<ui.Image> tile(int x, int y) async {
  final url = tiles
      .replaceAll('{z}', '16')
      .replaceAll('{x}', '${x % 65536}')
      .replaceAll('{y}', '$y');
  final cache = Directory('${(await getTemporaryDirectory()).path}/mapTiles');
  await cache.create(recursive: true);
  final file = File('${cache.path}/16-$x-$y.png');
  if (!await file.exists() ||
      DateTime.now().difference(await file.lastModified()).inDays >= 7) {
    try {
      final response = await http
          .get(
            Uri.parse(url),
            headers: {'User-Agent': 'GeoStampPro/1.0 ($packageId)'},
          )
          .timeout(const Duration(seconds: 7));
      if (response.statusCode == 200) {
        await file.writeAsBytes(response.bodyBytes);
      }
    } catch (_) {
      if (!await file.exists()) rethrow;
    }
  }
  final codec = await ui.instantiateImageCodec(await file.readAsBytes());
  try {
    return (await codec.getNextFrame()).image;
  } finally {
    codec.dispose();
  }
}

// Only fetch tiles intersecting the visible thumbnail. Pin follows newer fixes.
Future<void> loadMap(ContextData data) async {
  final topLeft = world(data.fix) - const Offset(128, 128);
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  final images = <ui.Image>[];
  try {
    final x = (topLeft.dx / 256).floor(), y = (topLeft.dy / 256).floor();
    for (int i = x; i <= x + 1; i++) {
      for (int j = y; j <= y + 1; j++) {
        if (j < 0 || j >= 65536) continue;
        final img = await tile(i, j);
        images.add(img);
        canvas.drawImage(img, Offset(i * 256.0, j * 256.0) - topLeft, Paint());
      }
    }
    final picture = recorder.endRecording();
    try {
      data.map = await picture.toImage(256, 256);
    } finally {
      picture.dispose();
    }
  } finally {
    for (final image in images) {
      image.dispose();
    }
  }
}
