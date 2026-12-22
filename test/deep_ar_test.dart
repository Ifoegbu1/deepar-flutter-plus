import 'package:deepar_flutter_plus/deepar_flutter_plus.dart';
import 'package:deepar_flutter_plus/src/deep_ar_platform_handler.dart';
import 'package:deepar_flutter_plus/src/platform_strings.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const MethodChannel generalChannel = MethodChannel(PlatformStrings.generalChannel);
  const MethodChannel cameraXChannel = MethodChannel(PlatformStrings.cameraXChannel);
  const MethodChannel iosViewChannel = MethodChannel('${PlatformStrings.avCameraChannel}/1');

  TestWidgetsFlutterBinding.ensureInitialized();

  final List<MethodCall> recordedCalls = <MethodCall>[];

  setUp(() {
    recordedCalls.clear();
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

    messenger.setMockMethodCallHandler(generalChannel, (MethodCall call) async {
      recordedCalls.add(call);
      switch (call.method) {
        case PlatformStrings.startFrameCapture:
        case PlatformStrings.stopFrameCapture:
          return true;
        default:
          return 'ok';
      }
    });

    messenger.setMockMethodCallHandler(cameraXChannel, (MethodCall call) async {
      recordedCalls.add(call);
      switch (call.method) {
        case PlatformStrings.pauseCamera:
        case PlatformStrings.resumeCamera:
          return true;
        default:
          return null;
      }
    });

    messenger.setMockMethodCallHandler(iosViewChannel, (MethodCall call) async {
      recordedCalls.add(call);
      switch (call.method) {
        case PlatformStrings.pauseCamera:
        case PlatformStrings.resumeCamera:
        case PlatformStrings.startFrameCapture:
        case PlatformStrings.stopFrameCapture:
          return true;
        default:
          return 'ok';
      }
    });
  });

  tearDown(() {
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(generalChannel, null);
    messenger.setMockMethodCallHandler(cameraXChannel, null);
    messenger.setMockMethodCallHandler(iosViewChannel, null);
  });

  test('switchEffect, switchFilter, switchFaceMask, switchEffectWithSlot pass null to clear', () async {
    final handler = DeepArPlatformHandler();

    await handler.switchEffectAndroid(null);
    await handler.switchFilterAndroid(null);
    await handler.switchFaceMaskAndroid(null);
    await handler.switchEffectWithSlot(slot: 'effect', path: null);

    await handler.switchCameraIos(null, 1);
    await handler.switchFilterIos(null, 1);
    await handler.switchFaceMaskIos(null, 1);
    await handler.switchEffectWithSlotIos(1, slot: 'filters', path: null);

    expect(recordedCalls.length, 8);
    expect(recordedCalls[0].method, PlatformStrings.switchEffect);
    expect(recordedCalls[0].arguments['effect'], isNull);
    expect(recordedCalls[1].method, 'switch_filter');
    expect(recordedCalls[1].arguments['effect'], isNull);
    expect(recordedCalls[2].method, 'switch_face_mask');
    expect(recordedCalls[2].arguments['effect'], isNull);
    expect(recordedCalls[3].method, 'switchEffectWithSlot');
    expect(recordedCalls[3].arguments['path'], isNull);
    expect(recordedCalls[7].method, 'switchEffectWithSlot');
    expect(recordedCalls[7].arguments['path'], isNull);
  });

  test('pause and resume invoke platform channels on Android and iOS', () async {
    final handler = DeepArPlatformHandler();

    expect(await handler.pauseAndroid(), isTrue);
    expect(await handler.resumeAndroid(), isTrue);
    expect(await handler.pauseIos(1), isTrue);
    expect(await handler.resumeIos(1), isTrue);

    expect(
      recordedCalls.map((c) => c.method).toList(),
      [
        PlatformStrings.pauseCamera,
        PlatformStrings.resumeCamera,
        PlatformStrings.pauseCamera,
        PlatformStrings.resumeCamera,
      ],
    );
  });

  test('startFrameCapture and stopFrameCapture invoke platform channels', () async {
    final handler = DeepArPlatformHandler();

    expect(await handler.startFrameCaptureAndroid(width: 720, height: 1280), isTrue);
    expect(await handler.stopFrameCaptureAndroid(), isTrue);
    expect(await handler.startFrameCaptureIos(1, width: 720, height: 1280), isTrue);
    expect(await handler.stopFrameCaptureIos(1), isTrue);

    expect(recordedCalls[0].arguments, {'width': 720, 'height': 1280});
    expect(recordedCalls[2].arguments, {'width': 720, 'height': 1280});
  });

  test('DeepArVideoFrame.fromMap parses frame payload and controller defaults', () {
    final bytes = Uint8List.fromList([1, 2, 3, 4]);
    final frame = DeepArVideoFrame.fromMap({
      'bytes': bytes,
      'width': 640,
      'height': 480,
      'rotation': 90,
      'format': 'bgra',
      'timestamp': 123456789,
    });

    expect(frame.bytes, bytes);
    expect(frame.width, 640);
    expect(frame.height, 480);
    expect(frame.rotation, 90);
    expect(frame.format, 'bgra');
    expect(frame.timestampMs, 123456789);

    final controller = DeepArControllerPlus();
    expect(controller.isPaused, isFalse);
    expect(controller.isInitialized, isFalse);
  });
}
