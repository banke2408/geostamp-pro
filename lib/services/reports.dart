import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';
import '../core/model.dart';
import '../core/state.dart';
import '../ui/common.dart';

String csvCell(Object? v) {
  var s = v?.toString() ?? '';
  if (v is String && RegExp(r'^\s*[=+@\-\t\r]').hasMatch(s)) s = "'$s";
  return '"${s.replaceAll('"', '""')}"';
}

String csv(List<Entry> items) => [
  'ID,Date,Zone,Project,Address,Latitude,Longitude,Altitude,Accuracy,Fix UTC,Mock,Approximate,Heading,Weather,SHA256,Signature,Public key',
  for (final e in items)
    [
      e.shot.id,
      e.shot.time.toIso8601String().replaceAll('Z', ''),
      e.shot.zone,
      e.shot.project,
      e.shot.address,
      e.shot.fix?.lat,
      e.shot.fix?.lon,
      e.shot.fix?.altitude,
      e.shot.fix?.accuracy,
      e.shot.fix?.at.toUtc().toIso8601String(),
      e.shot.fix?.mock,
      e.shot.fix?.approximate,
      e.shot.heading,
      e.shot.weather,
      e.hash,
      e.signature,
      e.publicKey,
    ].map(csvCell).join(','),
].join('\r\n');

Future<void> share(
  BuildContext context,
  AppState a,
  List<Entry> entries,
  String type,
) async {
  if (entries.isEmpty) return;
  final key = a.key, epoch = a.epoch;
  if (!await confirm(
    context,
    a,
    a.t(
      'Export ${entries.length} item(s)?',
      '${entries.length} आइटम निर्यात करें?',
    ),
    a.t(
      'Shared files can include location and time. Copies outside the app are no longer protected by the vault.',
      'साझा फ़ाइलों में स्थान और समय हो सकते हैं। ऐप के बाहर वॉल्ट की सुरक्षा नहीं रहेगी।',
    ),
    a.t('Export', 'निर्यात करें'),
  )) {
    return;
  }
  if (!context.mounted || epoch != a.epoch) return;
  final box = context.findRenderObject() as RenderBox;
  final origin = box.localToGlobal(Offset.zero) & box.size;
  final files = <XFile>[], names = <String>[];
  void add(Uint8List bytes, String name, String mime) {
    files.add(XFile.fromData(bytes, mimeType: mime, name: name));
    names.add(name);
  }

  try {
    if (type == 'csv') {
      add(utf8.encode('\ufeff${csv(entries)}'), 'GeoStamp.csv', 'text/csv');
    } else if (type == 'pdf') {
      final font = pw.Font.ttf(await rootBundle.load('assets/Devanagari.ttf'));
      final doc = pw.Document();
      for (final e in entries) {
        if (epoch != a.epoch) return;
        final s = e.shot;
        final image = pw.MemoryImage(await a.library.read(e, key, 'thumb'));
        doc.addPage(
          pw.Page(
            build: (_) => pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'GeoStamp Pro   /   Field report',
                  style: pw.TextStyle(fontSize: 22),
                ),
                pw.Divider(),
                pw.SizedBox(height: 14),
                pw.Center(
                  child: pw.Image(image, height: 300, fit: pw.BoxFit.contain),
                ),
                pw.SizedBox(height: 18),
                for (final line in [
                  s.project,
                  s.when(1),
                  s.address,
                  s.fix?.coords ?? 'No location',
                  s.metrics,
                  if (s.fix?.mock == true) 'Mock location detected',
                  s.id,
                  'SHA-256: ${e.hash}',
                ])
                  pw.Padding(
                    padding: const pw.EdgeInsets.only(bottom: 6),
                    child: pw.Text(
                      line,
                      style: pw.TextStyle(fontFallback: [font], fontSize: 11),
                    ),
                  ),
              ],
            ),
          ),
        );
      }
      add(await doc.save(), 'GeoStamp.pdf', 'application/pdf');
    } else {
      for (final e in entries) {
        if (epoch != a.epoch) return;
        final v = e.shot.video;
        add(
          await a.library.read(
            e,
            key,
            type == 'original' ? 'original' : 'media',
          ),
          'GeoStamp-${e.shot.shortId}.${v ? 'mp4' : 'jpg'}',
          v ? 'video/mp4' : 'image/jpeg',
        );
      }
    }
    if (epoch == a.epoch && context.mounted) {
      await SharePlus.instance.share(
        ShareParams(
          files: files,
          fileNameOverrides: names,
          sharePositionOrigin: origin,
        ),
      );
    }
  } catch (_) {
    if (context.mounted) {
      notice(
        context,
        a.t(
          'Could not export. Try fewer items.',
          'निर्यात नहीं हुआ। कम आइटम चुनें।',
        ),
      );
    }
  }
}
