import 'package:intl/date_symbol_data_local.dart';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:cryptography/cryptography.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geostamp_pro/core/model.dart';
import 'package:geostamp_pro/core/state.dart';
import 'package:geostamp_pro/main.dart';
import 'package:geostamp_pro/services/library.dart';
import 'package:geostamp_pro/services/location.dart';
import 'package:geostamp_pro/services/reports.dart';
import 'package:geostamp_pro/services/stamp.dart';
import 'package:geostamp_pro/ui/settings.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final now = DateTime.utc(2026, 1, 1, 12);
  final f = Fix(10.25, -30.25, 9, 20, now, mock: true);
  final s = Shot(
    'abcdefgh-1234',
    now,
    fix: f,
    address: 'Test fixture',
    zone: 'UTC+05:30',
  );
  test('reject stale, invalid and future readings', () {
    expect(f.usable(now), isTrue);
    expect(f.usable(now.add(const Duration(seconds: 30))), isTrue);
    expect(f.usable(now.add(const Duration(seconds: 31))), isFalse);
    expect(f.usable(now.subtract(const Duration(seconds: 3))), isFalse);
    expect(Fix(91, 0, 0, null, now).usable(now), isFalse);
    expect(Fix(0, 0, -1, null, now).usable(now), isFalse);
  });
  test('wall time, offset and mock warning survive storage', () {
    final reloaded = Shot.fromJson(jsonDecode(jsonEncode(s.toJson())));
    expect(reloaded.when(0), s.when(0));
    expect(reloaded.fix!.mock, isTrue);
    expect(Shot('abcdefgh', now).fix, isNull);
  });
  test('CSV quoting and spreadsheet formulas', () {
    expect(csvCell('=SUM(1,2)'), contains("'=SUM"));
    expect(csvCell('a"b'), '"a""b"');
    expect(csvCell(-3.5), '"-3.5"');
    expect(csv([Entry(s, 'hash')]), contains('Test fixture'));
  });
  test(
    'offline photo is stamped permanently at original dimensions without GPS EXIF',
    () async {
      final raw = img.encodeJpg(img.Image(width: 600, height: 800));
      final stamped = await stampPhoto(
        raw,
        Stamp(Shot('abcdefgh', now), Json.of(defaultPrefs)),
      );
      final decoded = img.decodeJpg(stamped.bytes)!;
      expect([decoded.width, decoded.height], [600, 800]);
      expect(decoded.exif.gpsIfd.hasGPSLatitude, isFalse);
      expect(decoded.getPixel(40, 750).b, greaterThan(0));
      expect(img.decodeJpg(stamped.thumb)!.width, 320);
    },
  );
  test('eight stamps, QR, crop and optional EXIF', () async {
    final raw = img.encodeJpg(img.Image(width: 320, height: 240));
    final results = <String>{};
    for (int i = 0; i < 8; i++) {
      final p = {
        ...defaultPrefs,
        'template': i,
        'ratio': 1,
        'qr': true,
        'metadata': true,
        'tone': i,
      };
      final bytes = (await stampPhoto(raw, Stamp(s, p))).bytes;
      final decoded = img.decodeJpg(bytes)!;
      expect([decoded.width, decoded.height], [240, 240]);
      expect(decoded.exif.gpsIfd.gpsLongitudeRef, 'W');
      results.add(base64Encode(bytes));
    }
    expect(results.length, 8);
  });
  test('AES-GCM uses unique nonces and rejects tampering and swaps', () async {
    final vault = Envelope(),
        key = await AesGcm.with256bits().newSecretKey(),
        bytes = utf8.encode('secret');
    final first = await vault.seal(bytes, key, 'a');
    expect(first, isNot(equals(await vault.seal(bytes, key, 'a'))));
    expect(await vault.open(first, key, 'a'), bytes);
    await expectLater(
      vault.open(first, key, 'b'),
      throwsA(isA<SecretBoxAuthenticationError>()),
    );
    first.last ^= 1;
    await expectLater(
      vault.open(first, key, 'a'),
      throwsA(isA<SecretBoxAuthenticationError>()),
    );
  });
  late Library lib;
  late Directory root;
  setUpAll(() async {
    await initializeDateFormatting();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    root = await Directory.systemTemp.createTemp('geo-tests-');
    lib = await Library.open(root: root);
  });
  tearDownAll(() async {
    await lib.db.close();
    await root.delete(recursive: true);
  });
  test(
    'encrypted records, originals and thumbnails persist and verify',
    () async {
      FlutterSecureStorage.setMockInitialValues({});
      final key = await lib.unlockKey();
      final raw = Uint8List.fromList(List.generate(128, (i) => i));
      final e = await lib.save(
        s,
        Media(raw, raw),
        key,
        original: raw,
        sign: true,
      );
      expect(await lib.list(null), isEmpty);
      expect(
        await lib.verify((await lib.list(await lib.unlockKey())).single, key),
        isTrue,
      );
      for (final part in ['media', 'thumb', 'original']) {
        expect(await lib.file(s.id, part).readAsBytes(), isNot(equals(raw)));
        expect(await lib.read(e, key, part), raw);
      }
      final row = (await lib.db.query('media')).single;
      expect(
        latin1.decode(row['record'] as Uint8List),
        isNot(contains(s.address)),
      );
      await expectLater(
        lib.list(await lib.vault.cipher.newSecretKey()),
        throwsA(isA<SecretBoxAuthenticationError>()),
      );
      await lib.favorite(e, key);
      expect((await lib.list(key)).single.favorite, isTrue);
      await lib.remove(e);
      expect(await lib.list(key), isEmpty);
      expect(lib.file(s.id, 'original').existsSync(), isFalse);
    },
  );
  test('public capture detects edited media', () async {
    final raw = utf8.encode('photo');
    final e = await lib.save(s, Media(raw, raw), null);
    await lib.file(s.id, 'media').writeAsString('edited');
    expect(await lib.verify(e, null), isFalse);
    await lib.remove(e);
  });
  for (final size in [
    const Size(320, 568),
    const Size(844, 390),
    const Size(768, 1024),
  ]) {
    testWidgets('onboarding and permission explanation at $size', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      final a = AppState(await SharedPreferences.getInstance(), lib);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [session.overrideWith((_) => a)],
          child: const App(),
        ),
      );
      expect(find.text('GeoStamp Pro'), findsOneWidget);
      await tester.ensureVisible(find.text('Get started'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Get started'));
      await tester.pumpAndSettle();
      expect(find.text('Request permissions'), findsOneWidget);
      a.set('hi', true);
      await tester.pumpAndSettle();
      expect(find.text('अनुमति माँगें'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets('template interaction persists selection', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final a = AppState(await SharedPreferences.getInstance(), lib);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [session.overrideWith((_) => a)],
        child: const MaterialApp(home: Templates()),
      ),
    );
    await tester.tap(find.text('Premium Black'));
    await tester.pumpAndSettle();
    expect(a.p['template'], 1);
  });

  test('thumbnail and pin change exported pixels with consent only', () async {
    final photo = img.Image(width: 480, height: 640);
    final raw = img.encodeJpg(photo);
    final tile = img.Image(width: 256, height: 256);
    img.fill(tile, color: img.ColorRgb8(33, 210, 55));
    final data = ContextData(f)..map = await decodeImage(img.encodePng(tile));
    addTearDown(data.dispose);
    Future<Uint8List> render(bool enabled) async => (await stampPhoto(
      raw,
      Stamp(s, {...defaultPrefs, 'map': enabled}, data: data),
    )).bytes;
    final withMap = img.decodeJpg(await render(true))!;
    final without = img.decodeJpg(await render(false))!;
    int green(img.Image image) => image
        .where((pixel) => pixel.g > 150 && pixel.r < 60 && pixel.b < 100)
        .length;
    expect(green(withMap), greaterThan(2000));
    expect(green(without), 0);
  });
  testWidgets('vault exit clears key and disables album access', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final a = AppState(await SharedPreferences.getInstance(), lib);
    a.key = SecretKey(List.filled(32, 1));
    a.leave(background: true);
    expect(a.key, isNull);
    expect(a.locked, isTrue);
    expect(a.epoch, 1);
  });
  test('changing record fields invalidates the device signature', () async {
    FlutterSecureStorage.setMockInitialValues({});
    final bytes = utf8.encode('signed-photo');
    final entry = await lib.save(s, Media(bytes, bytes), null, sign: true);
    final altered = entry.toJson();
    altered['shot']['address'] = 'edited';
    expect(await lib.verify(Entry.fromJson(altered), null), isFalse);
    await lib.remove(entry);
  });
}
