import 'dart:io';
import 'dart:ui';
import 'package:flutter_test/flutter_test.dart';
import 'package:geostamp_pro/ui/common.dart';
import 'package:image/image.dart' as img;

// Run with flutter test tool/icons.dart after updating the vector mark.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('build native icons from the app mark', () async {
    final recorder = PictureRecorder(), size = const Size.square(1024);
    MarkPainter().paint(Canvas(recorder), size);
    final image = await recorder.endRecording().toImage(1024, 1024);
    final rgba = (await image.toByteData())!;
    final mark = img.Image.fromBytes(
      width: 1024,
      height: 1024,
      bytes: rgba.buffer,
      numChannels: 4,
    );
    final base = img.Image(width: 1024, height: 1024, numChannels: 3);
    img.fill(base, color: img.ColorRgb8(9, 11, 15));
    img.compositeImage(base, mark);
    void save(String path, int width, {bool opaque = false}) {
      final scaled = img.copyResize(
        opaque ? base : mark,
        width: width,
        interpolation: img.Interpolation.average,
      );
      File(path).writeAsBytesSync(img.encodePng(scaled));
    }

    for (final entry in {
      'mdpi': 48,
      'hdpi': 72,
      'xhdpi': 96,
      'xxhdpi': 144,
      'xxxhdpi': 192,
    }.entries) {
      save(
        'android/app/src/main/res/mipmap-${entry.key}/ic_launcher.png',
        entry.value,
      );
    }
    for (final file in Directory(
      'ios/Runner/Assets.xcassets/AppIcon.appiconset',
    ).listSync().where((f) => f.path.endsWith('.png'))) {
      final w = img.decodePng(File(file.path).readAsBytesSync())!.width;
      save(file.path, w, opaque: true);
    }
    for (int i = 1; i <= 3; i++) {
      save(
        'ios/Runner/Assets.xcassets/LaunchImage.imageset/LaunchImage${i == 1 ? '' : '@${i}x'}.png',
        96 * i,
      );
    }
    save('docs/icon.png', 256);
  });
}
