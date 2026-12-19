import 'dart:convert';
import 'dart:typed_data';
import 'package:intl/intl.dart';

typedef Json = Map<String, dynamic>;
const templates = [
  'Classic GPS Map',
  'Premium Black',
  'Minimal White',
  'Transparent Glass',
  'Construction Site',
  'Government Survey',
  'Travel Photography',
  'Business Verification',
];
const accents = [
  0xff4597ff,
  0xffe3bb75,
  0xff1254bf,
  0xff70efff,
  0xffffb931,
  0xff77daca,
  0xffffaa8e,
  0xffbca6ff,
];
const dateFormats = ['dd MMM yyyy', 'yyyy-MM-dd', 'dd/MM/yyyy', 'MM/dd/yyyy'];
const fonts = ['sans-serif', 'serif', 'monospace'];
const tiles = String.fromEnvironment(
  'TILE_URL',
  defaultValue: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
);
const packageId = 'app.geostamp.geostamp_pro';
const defaultPrefs = <String, dynamic>{
  'theme': 0,
  'hi': false,
  'onboard': false,
  'template': 0,
  'font': 0,
  'tone': 0,
  'opacity': 0.82,
  'mapSize': 0.27,
  'date': 0,
  'position': 0,
  'quality': 94,
  'ratio': 0,
  'map': false,
  'address': false,
  'weather': false,
  'qr': false,
  'branding': '',
  'project': '',
  'logo': '',
  'grid': false,
  'timer': 0,
  'original': false,
  'photos': true,
  'metadata': false,
  'lock': false,
  'sign': false,
  'audio': false,
  'review': true,
  'showAddress': true,
  'showCoords': true,
  'showTime': true,
  'showMetrics': true,
  'showMap': true,
  'showId': false,
};

class Fix {
  const Fix(
    this.lat,
    this.lon,
    this.accuracy,
    this.altitude,
    this.at, {
    this.mock = false,
    this.approximate = false,
  });
  final double lat, lon, accuracy;
  final double? altitude;
  final DateTime at;
  final bool mock, approximate;
  bool usable(DateTime now) {
    final seconds = now.difference(at).inMilliseconds;
    return seconds >= -2000 &&
        seconds <= 30000 &&
        lat.abs() <= 90 &&
        lon.abs() <= 180 &&
        accuracy.isFinite &&
        accuracy >= 0;
  }

  String get coords => '${lat.toStringAsFixed(6)}, ${lon.toStringAsFixed(6)}';
  String get maps =>
      'https://www.google.com/maps/search/?api=1&query=$lat,$lon';
  Json toJson() => {
    'lat': lat,
    'lon': lon,
    'accuracy': accuracy,
    'altitude': altitude,
    'fixTime': at.toUtc().toIso8601String(),
    'mock': mock,
    'approximate': approximate,
  };
  factory Fix.fromJson(Json j) => Fix(
    j['lat'],
    j['lon'],
    j['accuracy'],
    j['altitude'],
    DateTime.parse(j['fixTime']),
    mock: j['mock'],
    approximate: j['approximate'],
  );
}

class Shot {
  Shot(
    this.id,
    this.time, {
    this.fix,
    this.address = '',
    this.weather = '',
    this.heading,
    this.project = '',
    this.video = false,
    String? zone,
  }) : zone = zone ?? timeZone(time);
  final String id, address, weather, project, zone;
  final DateTime time;
  final Fix? fix;
  final double? heading;
  final bool video;
  static String timeZone(DateTime t) {
    final m = t.timeZoneOffset.inMinutes;
    return 'UTC${m < 0 ? '-' : '+'}${(m.abs() ~/ 60).toString().padLeft(2, '0')}:${(m.abs() % 60).toString().padLeft(2, '0')}';
  }

  String when(int index) =>
      '${DateFormat(dateFormats[index], 'en').format(time)}  ·  ${DateFormat('HH:mm:ss', 'en').format(time)}  $zone';
  String get place => address.isNotEmpty ? address : fix?.coords ?? '';
  String get shortId => id.substring(0, 8).toUpperCase();
  String get metrics => [
    if (fix != null) '±${fix!.accuracy.ceil()} m',
    if (fix?.altitude != null) '${fix!.altitude!.round()} m alt',
    if (heading != null)
      '${heading!.round() % 360}° ${['N', 'NE', 'E', 'SE', 'S', 'SW', 'W', 'NW'][(heading! / 45).round() % 8]}',
    if (weather.isNotEmpty) weather,
  ].join('  ·  ');
  // Store wall time separately so a later time-zone change cannot relabel a capture.
  Json toJson() => {
    'id': id,
    'time': time.toIso8601String().replaceAll('Z', ''),
    'zone': zone,
    'fix': fix?.toJson(),
    'address': address,
    'weather': weather,
    'heading': heading,
    'project': project,
    'video': video,
  };
  factory Shot.fromJson(Json j) => Shot(
    j['id'],
    DateTime.parse("${j['time']}Z"),
    zone: j['zone'],
    fix: j['fix'] == null ? null : Fix.fromJson(j['fix']),
    address: j['address'],
    weather: j['weather'],
    project: j['project'],
    heading: j['heading'],
    video: j['video'],
  );
}

class Entry {
  Entry(
    this.shot,
    this.hash, {
    this.favorite = false,
    this.signature = '',
    this.publicKey = '',
    this.size = 0,
  });
  final Shot shot;
  final String hash, signature, publicKey;
  final int size;
  bool favorite;
  List<int> get signedBytes => utf8.encode(jsonEncode([shot.toJson(), hash]));
  Json toJson() => {
    'shot': shot.toJson(),
    'hash': hash,
    'favorite': favorite,
    'signature': signature,
    'publicKey': publicKey,
    'size': size,
  };
  factory Entry.fromJson(Json j) => Entry(
    Shot.fromJson(j['shot']),
    j['hash'],
    favorite: j['favorite'],
    signature: j['signature'],
    publicKey: j['publicKey'],
    size: j['size'],
  );
}

class Media {
  const Media(this.bytes, this.thumb);
  final Uint8List bytes, thumb;
}
