# Agora RTC Integration Guide

`deepar_flutter_plus` supports streaming processed AR video frames from DeepAR to external video pipelines such as `agora_rtc_engine` using `startFrameCapture()`, `frameStream`, and `stopFrameCapture()`.

## 1. Enable External Video Source in Agora

Configure Agora's `MediaEngine` to accept custom external video frames before joining the channel:

```dart
import 'dart:async';
import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:deepar_flutter_plus/deepar_flutter_plus.dart';

class DeepArAgoraBridge {
  final DeepArControllerPlus deepArController;
  final RtcEngine rtcEngine;
  StreamSubscription<DeepArVideoFrame>? _frameSub;

  DeepArAgoraBridge({
    required this.deepArController,
    required this.rtcEngine,
  });

  Future<void> start() async {
    final mediaEngine = rtcEngine.getMediaEngine();
    await mediaEngine.setExternalVideoSource(
      enabled: true,
      useTexture: false,
      sourceType: ExternalVideoSourceType.videoFrame,
    );

    await deepArController.startFrameCapture(width: 720, height: 1280);

    _frameSub = deepArController.frameStream.listen((frame) async {
      final format = frame.format == 'bgra'
          ? VideoPixelFormat.videoPixelBgra
          : VideoPixelFormat.videoPixelRgba;

      await mediaEngine.pushVideoFrame(
        frame: ExternalVideoFrame(
          type: ExternalVideoFrameType.videoBufferRawData,
          format: format,
          buffer: frame.bytes,
          stride: frame.width,
          height: frame.height,
          rotation: frame.rotation,
          timestamp: frame.timestampMs,
        ),
      );
    });
  }

  Future<void> stop() async {
    await _frameSub?.cancel();
    _frameSub = null;
    await deepArController.stopFrameCapture();
  }
}
```

## 2. Notes

- **Android** emits `rgba` frames (`VideoPixelFormat.videoPixelRgba`).
- **iOS** emits `bgra` frames (`VideoPixelFormat.videoPixelBgra`).
- Call `bridge.stop()` before calling `deepArController.destroy()` or leaving the Agora channel.
- Use `deepArController.pause()` / `deepArController.resume()` when the app moves to the background or camera access is temporarily yielded.
