import 'dart:async';
import 'dart:io';
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;

// takePicture writes a temporary file. Vault captures instead consume one
// sensor stream frame and never create an unencrypted file on disk.
Future<Uint8List> privateCapture(CameraController camera) async {
  final ready = Completer<CameraImage>();
  final rotation = const {
    DeviceOrientation.portraitUp: 0,
    DeviceOrientation.landscapeLeft: 90,
    DeviceOrientation.portraitDown: 180,
    DeviceOrientation.landscapeRight: 270,
  }[camera.value.deviceOrientation]!;
  final front = camera.description.lensDirection == CameraLensDirection.front;
  final angle = Platform.isIOS
      ? 0
      : (camera.description.sensorOrientation +
                (front ? rotation : -rotation)) %
            360;
  await camera.startImageStream((frame) {
    if (!ready.isCompleted) ready.complete(frame);
  });
  late CameraImage frame;
  try {
    frame = await ready.future.timeout(const Duration(seconds: 6));
  } finally {
    if (camera.value.isStreamingImages) await camera.stopImageStream();
  }
  return compute(_convert, (frame, angle));
}

Uint8List _convert((CameraImage, int) args) {
  final (frame, angle) = args;
  final planes = frame.planes, w = frame.width, h = frame.height;
  late img.Image output;
  if (frame.format.group == ImageFormatGroup.bgra8888) {
    final p = planes.first;
    output = img.Image.fromBytes(
      width: w,
      height: h,
      bytes: p.bytes.buffer,
      bytesOffset: p.bytes.offsetInBytes,
      rowStride: p.bytesPerRow,
      order: img.ChannelOrder.bgra,
      numChannels: 4,
    );
  } else if (frame.format.group == ImageFormatGroup.yuv420 &&
      planes.length == 3) {
    output = img.Image(width: w, height: h);
    int sample(Plane p, int x, int y) =>
        p.bytes[y * p.bytesPerRow + x * (p.bytesPerPixel ?? 1)];
    for (int y = 0; y < h; y++) {
      for (int x = 0; x < w; x++) {
        final l = sample(planes[0], x, y),
            u = sample(planes[1], x ~/ 2, y ~/ 2) - 128,
            v = sample(planes[2], x ~/ 2, y ~/ 2) - 128;
        output.setPixelRgb(
          x,
          y,
          (l + 1.402 * v).round().clamp(0, 255),
          (l - .344136 * u - .714136 * v).round().clamp(0, 255),
          (l + 1.772 * u).round().clamp(0, 255),
        );
      }
    }
  } else {
    throw UnsupportedError('Unsupported secure camera frame');
  }
  if (angle != 0) output = img.copyRotate(output, angle: angle);
  return img.encodeJpg(output, quality: 98);
}
