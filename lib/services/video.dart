import 'dart:io';
import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pro_video_editor/pro_video_editor.dart';
import '../core/model.dart';
import 'stamp.dart';

Future<Media> stampVideo(File file, Stamp stamp) async {
  final editor = ProVideoEditor.instance;
  final src = EditorVideo.file(file);
  final size = (await editor.getMetadata(src)).resolution;
  final picture = ui.PictureRecorder();
  stamp.paint(Canvas(picture), size);
  final layer = picture.endRecording();
  final image = await layer.toImage(size.width.round(), size.height.round());
  layer.dispose();
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  final request = VideoRenderData(
    videoSegments: [VideoSegment(video: src)],
    enableAudio: stamp.p['audio'],
    imageLayers: [
      ImageLayer(
        image: EditorLayerImage.memory(bytes!.buffer.asUint8List()),
        offset: Offset.zero,
        size: size,
      ),
    ],
  );
  final output = File(
    '${(await getTemporaryDirectory()).path}/${stamp.shot.id}.mp4',
  );
  try {
    await editor.renderVideoToFile(output.path, request);
    final thumbs = await editor.getThumbnails(
      ThumbnailConfigs(
        video: EditorVideo.file(output),
        outputFormat: ThumbnailFormat.jpeg,
        timestamps: const [Duration.zero],
        outputSize: const Size.square(320),
        boxFit: ThumbnailBoxFit.cover,
      ),
    );
    return Media(await output.readAsBytes(), thumbs.first);
  } finally {
    if (await output.exists()) await output.delete();
  }
}
