import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:image/image.dart' as img;
import 'package:qr_flutter/qr_flutter.dart';
import '../core/model.dart';
import 'location.dart';

Future<ui.Image> decodeImage(Uint8List bytes, {int? width}) async {
  final codec = await ui.instantiateImageCodec(
    bytes,
    targetWidth: width,
    allowUpscaling: false,
  );
  try {
    return (await codec.getNextFrame()).image;
  } finally {
    codec.dispose();
  }
}

double frameRatio(int mode, bool landscape) {
  final ratio = [4 / 3, 1.0, 16 / 9][mode];
  return landscape ? ratio : 1 / ratio;
}

class Stamp extends CustomPainter {
  Stamp(this.shot, this.p, {this.data, this.logo});
  final Shot shot;
  final Json p;
  final ContextData? data;
  final ui.Image? logo;
  @override
  bool shouldRepaint(Stamp old) => true;
  @override
  void paint(Canvas c, Size size) {
    final fix = shot.fix;
    final map =
        p['showMap'] && p['map'] && fix != null && data?.nearby(fix) == true
        ? data?.map
        : null;
    final qr = fix != null && p['qr'];
    final i = p['template'] as int;
    final hi = p['hi'] as bool;
    final light = i == 2;
    final ink = light ? const Color(0xff111929) : Colors.white;
    final accent = Color(accents[p['tone']]);
    final side = map == null ? 0.0 : 360 * (p['mapSize'] as double);
    final left = side == 0 ? 14.0 : side + 20;
    final width = 360 - left - (qr ? 86 : 14);
    final lines = <TextPainter>[];
    double h = 0;
    void line(String value, double fs, {bool bold = false, bool tint = false}) {
      if (value.isEmpty) return;
      final t = TextPainter(
        text: TextSpan(
          text: value,
          style: TextStyle(
            color: tint ? accent : ink.withValues(alpha: bold ? 1 : 0.91),
            fontFamily: fonts[p['font']],
            fontFamilyFallback: const ['Devanagari'],
            fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
            fontSize: fs,
            height: 1.25,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: width);
      h += t.height + 3;
      lines.add(t);
    }

    if (p['branding'] != '') line(p['branding'], 13, bold: true, tint: true);
    if (i == 4 || i == 7) line(shot.project, 13, bold: true, tint: true);
    if (fix == null) {
      line(hi ? 'स्थान उपलब्ध नहीं' : 'No location', 14, bold: true);
    }
    if (fix?.mock == true) {
      line(
        hi ? 'नकली स्थान संकेत' : 'MOCK LOCATION',
        12,
        bold: true,
        tint: true,
      );
    }
    if (fix?.approximate == true) {
      line(hi ? 'अनुमानित स्थान' : 'Approximate location', 11, bold: true);
    }
    final address = p['showAddress'] ? shot.address : '';
    if (address.isNotEmpty) {
      final parts = address.split(', ');
      line(parts.take(2).join(', '), i == 6 ? 17 : 14, bold: true);
      line(parts.skip(2).join(', '), 11);
    }
    if (p['showCoords'] && fix != null) {
      line(fix.coords, address.isEmpty ? 15 : 12, bold: true, tint: !light);
    }
    if (p['showTime']) line(shot.when(p['date']), 11, bold: true);
    if (p['showMetrics']) line(shot.metrics, 10.5);
    if (p['showId'] || i == 5 || i == 7) {
      line('#${shot.shortId}', 10, tint: true, bold: true);
    }
    if (lines.isEmpty && map == null && !qr) {
      line(shot.when(p['date']), 12, bold: true);
    }
    final height = math.max(h + 18, math.max(side + 16, qr ? 90.0 : 0.0));
    final scale = math.min(
      size.width * (size.width > size.height ? .66 : .94) / 360,
      size.height * .78 / height,
    );
    final x = p['position'] == 2
        ? size.width - 360 * scale - size.width * .03
        : size.width * .03;
    final top = p['position'] == 1;
    c.save();
    c.translate(
      x,
      top ? size.height * .03 : size.height * .97 - height * scale,
    );
    c.scale(scale);
    final r = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, 0, 360, height),
      Radius.circular([14.0, 5.0, 9.0, 21.0, 0.0, 3.0, 16.0, 7.0][i]),
    );
    final bg = [
      0xff101b2a,
      0xff000000,
      0xffffffff,
      0xff23394c,
      0xff141516,
      0xff082f38,
      0xff302123,
      0xff151631,
    ][i];
    c.drawRRect(r, Paint()..color = Color(bg).withValues(alpha: p['opacity']));
    c.save();
    c.clipRRect(r);
    if ([0, 1, 4, 5, 7].contains(i)) {
      c.drawRect(
        i == 4 || i == 7
            ? const Rect.fromLTWH(0, 0, 360, 4)
            : Rect.fromLTWH(0, 0, 3.5, height),
        Paint()..color = accent,
      );
    }
    if (i == 3 || i == 6) {
      c.drawRRect(
        r,
        Paint()
          ..color = Colors.white54
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8,
      );
    }
    if (map != null) {
      final dest = Rect.fromLTWH(10, (height - side) / 2, side, side);
      c.save();
      c.clipRRect(RRect.fromRectAndRadius(dest, const Radius.circular(8)));
      c.drawImageRect(
        map,
        const Rect.fromLTWH(0, 0, 256, 256),
        dest,
        Paint()..filterQuality = FilterQuality.high,
      );
      final pt = dest.center + (world(fix!) - world(data!.fix)) * (side / 256);
      c.drawShadow(
        Path()..addOval(Rect.fromCircle(center: pt, radius: 7)),
        Colors.black,
        3,
        true,
      );
      c.drawCircle(pt, 8, Paint()..color = Colors.white);
      c.drawCircle(pt, 6, Paint()..color = const Color(0xff1473ff));
      c.drawCircle(pt, 2.2, Paint()..color = Colors.white);
      final label = TextPainter(
        text: const TextSpan(
          text: '© OpenStreetMap contributors',
          style: TextStyle(
            fontSize: 7,
            backgroundColor: Colors.white,
            color: Colors.black,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: side);
      label.paint(c, dest.bottomLeft - Offset(0, label.height));
      label.dispose();
      c.restore();
    }
    var y = (height - h) / 2;
    for (final t in lines) {
      t.paint(c, Offset(left, y));
      y += t.height + 3;
      t.dispose();
    }
    if (qr) {
      c.translate(282, (height - 70) / 2);
      c.drawRect(
        const Rect.fromLTWH(0, 0, 70, 70),
        Paint()..color = Colors.white,
      );
      c.translate(6, 6);
      QrPainter(
        data: fix.maps,
        version: QrVersions.auto,
        gapless: true,
      ).paint(c, const Size.square(58));
    }
    c.restore();
    if (logo != null) {
      paintImage(
        canvas: c,
        rect: Rect.fromLTWH(304, top ? height + 6 : -62, 56, 56),
        image: logo!,
        fit: BoxFit.contain,
      );
    }
    c.restore();
  }
}

img.IfdValueRational _degrees(double v) {
  final n = (v.abs() * 36000000).round();
  return img.IfdValueRational.list([
    img.IfdValueRational(n ~/ 36000000, 1).value.first,
    img.IfdValueRational((n ~/ 600000) % 60, 1).value.first,
    img.IfdValueRational(n % 600000, 10000).value.first,
  ]);
}

Media _jpeg((Uint8List, int, int, int, Fix?) args) {
  final (rgba, w, h, quality, fix) = args;
  final photo = img.Image.fromBytes(
    width: w,
    height: h,
    bytes: rgba.buffer,
    bytesOffset: rgba.offsetInBytes,
    numChannels: 4,
  );
  final thumb = img.encodeJpg(img.copyResize(photo, width: 320), quality: 80);
  if (fix != null) {
    final gps = photo.exif.gpsIfd;
    gps.gpsLatitudeRef = fix.lat < 0 ? 'S' : 'N';
    gps.gpsLongitudeRef = fix.lon < 0 ? 'W' : 'E';
    gps[2] = _degrees(fix.lat);
    gps[4] = _degrees(fix.lon);
  }
  return Media(img.encodeJpg(photo, quality: quality), thumb);
}

Future<Media> stampPhoto(Uint8List raw, Stamp stamp) async {
  final src = await decodeImage(raw);
  final ratio = frameRatio(stamp.p['ratio'], src.width > src.height);
  final w = math.min(src.width, (src.height * ratio).round()),
      h = math.min(src.height, (src.width / ratio).round());
  final recorder = ui.PictureRecorder();
  final c = Canvas(recorder);
  c.drawImage(
    src,
    Offset(
      ((w - src.width) ~/ 2).toDouble(),
      ((h - src.height) ~/ 2).toDouble(),
    ),
    Paint(),
  );
  stamp.paint(c, Size(w.toDouble(), h.toDouble()));
  final picture = recorder.endRecording();
  src.dispose();
  final rendered = await picture.toImage(w, h);
  picture.dispose();
  final pixels = await rendered.toByteData(format: ui.ImageByteFormat.rawRgba);
  rendered.dispose();
  return compute(_jpeg, (
    pixels!.buffer.asUint8List(),
    w,
    h,
    stamp.p['quality'] as int,
    stamp.p['metadata'] ? stamp.shot.fix : null,
  ));
}
