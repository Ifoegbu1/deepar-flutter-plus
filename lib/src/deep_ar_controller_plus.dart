import 'dart:developer';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:vector_math/vector_math_64.dart' as vector;

import 'deep_ar_platform_handler.dart';
import 'platform_strings.dart';
import 'resolution_preset.dart';
import 'utils.dart';

/// A processed video frame emitted by DeepAR when frame capture is active.
class DeepArVideoFrame {
  /// Raw pixel bytes (`rgba` on Android, `bgra` on iOS).
  final Uint8List bytes;

  /// Frame width in pixels.
  final int width;

  /// Frame height in pixels.
  final int height;

  /// Frame rotation in degrees.
  final int rotation;

  /// Pixel format (`"rgba"` or `"bgra"`).
  final String format;

  /// Capture timestamp in milliseconds since epoch.
  final int timestampMs;

  const DeepArVideoFrame({
    required this.bytes,
    required this.width,
    required this.height,
    required this.rotation,
    required this.format,
    required this.timestampMs,
  });

  factory DeepArVideoFrame.fromMap(Map<dynamic, dynamic> map) {
    return DeepArVideoFrame(
      bytes: map['bytes'] as Uint8List,
      width: map['width'] as int,
      height: map['height'] as int,
      rotation: (map['rotation'] as int?) ?? 0,
      format: (map['format'] as String?) ?? 'rgba',
      timestampMs: (map['timestamp'] as int?) ?? 0,
    );
  }
}

/// Result of the initialize method containing success status and a message
class InitializeResult {
  /// Whether initialization was successful
  final bool success;

  /// Message describing the result of initialization
  final String message;

  /// Creates a new [InitializeResult]
  const InitializeResult({required this.success, required this.message});
}

/// Controls all interaction with DeepAR Sdk.
/// Callback for face visibility changes
typedef FaceVisibilityCallback = void Function(bool isVisible);

/// Callback invoked while downloading an effect/filter/mask from a remote URL.
///
/// [progress] is between `0.0` and `1.0` when [totalSize] is known, or `null`
/// for indeterminate downloads. Not called when the URL is already cached.
typedef EffectDownloadProgressCallback = void Function(
  double? progress,
  int downloaded,
  int? totalSize,
);

class DeepArControllerPlus {
  late final DeepArPlatformHandler _deepArPlatformHandler;
  late final Resolution _resolution;

  int? _textureId;
  Size? _imageSize;
  double? _aspectRatio;
  bool _hasPermission = false;
  String? _iosLicenseKey;
  bool _isRecording = false;
  bool _isFaceVisible = false;
  bool _isPaused = false;

  CameraDirection _cameraDirection = CameraDirection.front;
  bool _flashState = false;

  /// Callback that will be invoked when face visibility changes
  FaceVisibilityCallback? onFaceVisibilityChanged;

  DeepArControllerPlus() {
    _deepArPlatformHandler = DeepArPlatformHandler();
  }

  ///Return true if the camera preview is initialized
  ///
  ///For [iOS], please call the function after [DeepArPreviewPlus] widget has been built.
  bool get isInitialized {
    // Check if textureId is set, which indicates the native resources are initialized
    if (_textureId == null) {
      log("DeepAR not initialized: textureId is null");
      return false;
    }

    // Additional platform-specific checks
    if (Platform.isAndroid) {
      // For Android, having a valid textureId is sufficient
      return true;
    } else if (Platform.isIOS) {
      // For iOS, we need both textureId and imageSize to be set
      // since textureId is set in onPlatformViewCreated callback
      if (_imageSize == null) {
        log("DeepAR iOS not fully initialized: imageSize is null");
        return false;
      }
      if (_aspectRatio == null) {
        log("DeepAR iOS not fully initialized: aspectRatio is null");
        return false;
      }
      return true;
    }

    return false;
  }

  ///If the user has allowed required camera permissions
  bool get hasPermission => _hasPermission;

  ///Aspect ratio of the preview image
  ///
  ///For [iOS], please call the function after [DeepArPreviewPlus] widget has been built.
  double get aspectRatio => _aspectRatio ?? 1.0;

  ///Return true if the recording is in progress.
  bool get isRecording => _isRecording;

  ///Return true if the camera and rendering are currently paused.
  bool get isPaused => _isPaused;

  ///Get current flash state as [FlashState.on] or [FlashState.off]
  bool get flashState => _flashState;

  ///Size of the preview image
  ///
  ///For [iOS], please call the function after [DeepArPreviewPlus] widget has been built.
  Size get imageDimensions {
    assert(isInitialized, "DeepArController isn't initialized yet");
    return _imageSize!;
  }

  ///Returns true if a face is currently detected in the frame
  bool get isFaceVisible => _isFaceVisible;

  ///Get current  camera direction as [CameraDirection.front] or [CameraDirection.rear]
  CameraDirection get cameraDirection => _cameraDirection;

  // Track initialization/destruction state to prevent race conditions
  bool _isInitializing = false;
  bool _isDestroying = false;
  DateTime? _lastDestroyTime;

  ///Initializes the DeepAR SDK with license keys and asks for required camera and microphone permissions.
  ///Returns an [InitializeResult] with success status and a message describing the result.
  ///
  ///[androidLicenseKey] and [iosLicenseKey] both cannot be null together.
  ///
  ///Recommended resolution: [Resolution.medium] for optimum quality without performance tradeoffs
  Future<InitializeResult> initialize({
    required String? androidLicenseKey,
    required String? iosLicenseKey,
    Resolution resolution = Resolution.medium,
  }) async {
    assert(androidLicenseKey != null || iosLicenseKey != null,
        "Both android and iOS license keys cannot be null");

    // Prevent concurrent initialization
    if (_isInitializing) {
      log("DeepAR initialization already in progress. Skipping.");
      return const InitializeResult(
          success: false, message: "Initialization already in progress");
    }

    // Set initializing flag
    _isInitializing = true;

    try {
      // If already initialized, destroy first to ensure clean state
      if (_textureId != null) {
        log("DeepAR controller is already initialized. Destroying previous instance before re-initializing.");
        await destroy();
      }

      // Check if we need to wait after a recent destroy operation
      if (_lastDestroyTime != null) {
        final timeSinceDestroy = DateTime.now().difference(_lastDestroyTime!);
        const minimumWaitTime = Duration(milliseconds: 500);

        if (timeSinceDestroy < minimumWaitTime) {
          // Need to wait longer after destroy
          final waitTime = minimumWaitTime - timeSinceDestroy;
          log("Waiting ${waitTime.inMilliseconds}ms after destroy before reinitializing");
          await Future.delayed(waitTime);
        }
      }

      // Reset state to ensure clean initialization
      _resetState();

      _iosLicenseKey = iosLicenseKey;
      _resolution = resolution;
      _hasPermission = await _askMediaPermission();

      if (!_hasPermission) {
        log("Camera or microphone permission denied");
        return const InitializeResult(
            success: false, message: "Camera or microphone permission denied");
      }

      if (Platform.isAndroid) {
        assert(androidLicenseKey != null, "androidLicenseKey missing");
        log("Initializing DeepAR on Android");

        // Try initialization with retries for Android
        String? dimensions;
        int retryCount = 0;
        const maxRetries = 2;
        String errorMessage = "";

        while (dimensions == null && retryCount <= maxRetries) {
          try {
            dimensions = await _deepArPlatformHandler.initialize(
                androidLicenseKey!, resolution);
          } catch (e) {
            errorMessage = "Error during Android initialization: $e";
            log("Error during Android initialization attempt ${retryCount + 1}: $e");
            if (retryCount < maxRetries) {
              // Wait before retry
              await Future.delayed(const Duration(milliseconds: 300));
            }
          }
          retryCount++;
        }

        if (dimensions != null) {
          _imageSize = sizeFromEncodedString(dimensions);
          _aspectRatio = _imageSize!.width / _imageSize!.height;

          // Start camera with retry mechanism
          int cameraRetryCount = 0;
          const maxCameraRetries = 2;
          bool cameraStarted = false;
          String cameraErrorMessage = "";

          while (!cameraStarted && cameraRetryCount <= maxCameraRetries) {
            try {
              _textureId = await _deepArPlatformHandler.startCameraAndroid();
              cameraStarted = true;
              log("DeepAR initialized successfully on Android with textureId: $_textureId");
            } catch (e) {
              cameraErrorMessage = "Error starting camera: $e";
              log("Error starting camera on attempt ${cameraRetryCount + 1}: $e");
              if (cameraRetryCount < maxCameraRetries) {
                await Future.delayed(const Duration(milliseconds: 300));
              }
            }
            cameraRetryCount++;
          }

          if (cameraStarted) {
            return const InitializeResult(
                success: true,
                message: "DeepAR initialized successfully on Android");
          } else {
            return InitializeResult(
                success: false,
                message: cameraErrorMessage.isNotEmpty
                    ? cameraErrorMessage
                    : "Failed to start camera after multiple attempts");
          }
        } else {
          log("Failed to get dimensions from DeepAR initialization after retries");
          return InitializeResult(
              success: false,
              message: errorMessage.isNotEmpty
                  ? errorMessage
                  : "Failed to get dimensions from DeepAR initialization after retries");
        }
      } else if (Platform.isIOS) {
        assert(iosLicenseKey != null, "iosLicenseKey missing");
        log("Initializing DeepAR on iOS");
        _imageSize = iOSImageSizeFromResolution(resolution);
        _aspectRatio = _imageSize!.width / _imageSize!.height;

        // Note: On iOS, _textureId is set later in buildPreview's onPlatformViewCreated
        log("DeepAR partially initialized on iOS. Will complete when view is created.");
        return const InitializeResult(
            success: true,
            message:
                "DeepAR partially initialized on iOS. Will complete when view is created.");
      } else {
        throw ("Platform not supported");
      }
    } catch (e) {
      log("Error during DeepAR initialization: $e");
      _resetState();
      return InitializeResult(
          success: false, message: "Error during DeepAR initialization: $e");
    } finally {
      _isInitializing = false;
    }
  }

  ///Builds and returns the DeepAR Camera Preview.
  ///
  ///[oniOSViewCreated] callback to update [imageDimensions] and [aspectRatio] after iOS
  ///widget is built
  ///
  ///Not recommended to use directly. Please use the wrapper [DeepArPreviewPlus] instead.
  ///
  ///Android layer uses FlutterTexture while iOS uses NativeViews.
  ///See: https://api.flutter.dev/flutter/widgets/Texture-class.html
  ///https://docs.flutter.dev/development/platform-integration/ios/platform-views
  Widget buildPreview({Function? oniOSViewCreated}) {
    try {
      if (Platform.isAndroid) {
        if (_textureId == null) {
          log("Error: Attempting to build preview with null textureId on Android");
          return const SizedBox
              .shrink(); // Return empty widget instead of crashing
        }
        return Texture(textureId: _textureId!);
      } else if (Platform.isIOS) {
        if (_iosLicenseKey == null) {
          log("Error: Attempting to build iOS preview with null license key");
          return const SizedBox.shrink();
        }

        return UiKitView(
            viewType: "deep_ar_view",
            layoutDirection: TextDirection.ltr,
            creationParams: <String, dynamic>{
              PlatformStrings.licenseKey: _iosLicenseKey,
              PlatformStrings.resolution: _resolution.stringValue
            },
            creationParamsCodec: const StandardMessageCodec(),
            onPlatformViewCreated: ((id) {
              log("iOS platform view created with id: $id");
              _textureId = id;

              // Set up native listener first to ensure we don't miss any callbacks
              _setNativeListenerIos();

              // Add a small delay to ensure the view is fully created before getting dimensions
              Future.delayed(const Duration(milliseconds: 100), () {
                _deepArPlatformHandler
                    .getResolutionDimensions(_textureId!)
                    .then((value) {
                  if (value != null) {
                    _imageSize = sizeFromEncodedString(value);
                    _aspectRatio = _imageSize!.width / _imageSize!.height;
                    log("iOS view dimensions set: $_imageSize, aspect ratio: $_aspectRatio");
                  } else {
                    log("Warning: Failed to get iOS view dimensions");
                    // Fallback to default dimensions if we can't get them from the platform
                    _imageSize = iOSImageSizeFromResolution(_resolution);
                    _aspectRatio = _imageSize!.width / _imageSize!.height;
                    log("Using fallback dimensions: $_imageSize, aspect ratio: $_aspectRatio");
                  }

                  // Notify that iOS view is created and initialized
                  oniOSViewCreated?.call();
                }).catchError((error) {
                  log("Error getting iOS view dimensions: $error");
                  // Fallback to default dimensions on error
                  _imageSize = iOSImageSizeFromResolution(_resolution);
                  _aspectRatio = _imageSize!.width / _imageSize!.height;
                  log("Using fallback dimensions after error: $_imageSize, aspect ratio: $_aspectRatio");
                  oniOSViewCreated?.call();
                });
              });
            }));
      } else {
        log("Platform not supported for DeepAR");
        return const SizedBox.shrink();
      }
    } catch (e) {
      log("Error building DeepAR preview: $e");
      return const SizedBox.shrink();
    }
  }

  ///Starts recording video
  Future<void> startVideoRecording() async {
    if (_isRecording) throw ("Recording already in progress");
    if (Platform.isAndroid) {
      _deepArPlatformHandler.startRecordingVideoAndroid();
      _isRecording = true;
    } else {
      _deepArPlatformHandler.startRecordingVideoIos(_textureId!);
      _isRecording = true;
    }
  }

  ///Stop recording video
  Future<File> stopVideoRecording() async {
    if (!_isRecording) {
      throw ("Invalid stopVideoRecording trigger. No recording was in progress");
    }
    final _file = await platformRun(
        androidFunction: _deepArPlatformHandler.stopRecordingVideoAndroid,
        iOSFunction: () =>
            _deepArPlatformHandler.stopRecordingVideoIos(_textureId!));
    _isRecording = false;
    if (_file == "ENDED_WITH_ERROR") throw ("Video capture failed");

    return File(_file!);
  }

  ///Takes picture of the current frame and returns a [File]
  Future<File> takeScreenshot() async {
    final _file = await platformRun(
        androidFunction: _deepArPlatformHandler.takeScreenShot,
        iOSFunction: () =>
            _deepArPlatformHandler.takeScreenShotIos(_textureId!));
    if (_file == "ENDED_WITH_ERROR") throw ("Screenshot capture failed");

    return File(_file!);
  }

  /// Helper function to handle file caching and path resolution
  /// Returns the file path for the effect, either from cache or local assets
  Future<String> _resolveEffectPath(
    String path,
    String effectType, {
    EffectDownloadProgressCallback? onProgress,
  }) async {
    log('Resolving $effectType path: $path');

    // Check if it's an absolute file path
    if (path.startsWith('/')) {
      final file = File(path);
      if (await file.exists()) {
        log('Using existing file path: $path');
        return path;
      } else {
        log('File does not exist at path: $path');
      }
    }

    // Try to parse as URL
    try {
      final uri = Uri.parse(path);
      if (uri.isAbsolute && (uri.scheme == 'http' || uri.scheme == 'https')) {
        log('Resolving from cache/URL: $path');
        try {
          await for (final response in DefaultCacheManager()
              .getFileStream(path, withProgress: true)) {
            if (response is DownloadProgress) {
              onProgress?.call(
                response.progress,
                response.downloaded,
                response.totalSize,
              );
            } else if (response is FileInfo) {
              log('Resolved and cached at: ${response.file.path}');
              return response.file.path;
            }
          }
        } catch (e) {
          log('Failed to download from URL: $e');
          // Fall through to asset path
        }
      }
    } catch (e) {
      log('Not a valid URL, treating as asset path: $e');
    }

    // If we get here, treat as asset path
    log('Using as asset path: $path');
    return path;
  }

  /// Clears all remotely downloaded effects cached by [DefaultCacheManager].
  Future<void> clearEffectCache() async {
    await DefaultCacheManager().emptyCache();
  }

  ///Switch DeepAR with the passed [effect] path from assets, file paths or URL.
  ///Pass `null` or an empty string to remove the current effect.
  Future<String?> switchEffect(
    String? effect, {
    EffectDownloadProgressCallback? onProgress,
  }) async {
    final String? effectPath = (effect == null || effect.trim().isEmpty)
        ? null
        : await _resolveEffectPath(
            effect,
            'Effect',
            onProgress: onProgress,
          ).then((path) {
            log('Resolved effect path: $path');
            return path;
          });
    return platformRun(
        androidFunction: () =>
            _deepArPlatformHandler.switchEffectAndroid(effectPath),
        iOSFunction: () =>
            _deepArPlatformHandler.switchCameraIos(effectPath, _textureId!));
  }

  ///Load contents of a DeepAR Studio file as an effect/filter in the scene.
  ///Pass `null` for [path] to clear the specified [slot].
  Future<void> switchEffectWithSlot(
      {required String slot,
      required String? path,
      String? targetGameObject,
      int? face}) async {
    await platformRun(
        androidFunction: () =>
            _deepArPlatformHandler.switchEffectWithSlot(slot: slot, path: path),
        iOSFunction: () => _deepArPlatformHandler
            .switchEffectWithSlotIos(_textureId!, slot: slot, path: path));
  }

  ///Switch DeepAR with the passed [mask] path from assets, file path or URL.
  ///Pass `null` or an empty string to remove the current face mask.
  Future<String?> switchFaceMask(
    String? mask, {
    EffectDownloadProgressCallback? onProgress,
  }) async {
    final String? maskPath = (mask == null || mask.trim().isEmpty)
        ? null
        : await _resolveEffectPath(
            mask,
            'Face Mask',
            onProgress: onProgress,
          );
    return platformRun(
        androidFunction: () =>
            _deepArPlatformHandler.switchFaceMaskAndroid(maskPath),
        iOSFunction: () =>
            _deepArPlatformHandler.switchFaceMaskIos(maskPath, _textureId!));
  }

  ///Switch DeepAR with the passed [filter] path from assets, file path or URL.
  ///Pass `null` or an empty string to remove the current filter.
  Future<String?> switchFilter(
    String? filter, {
    EffectDownloadProgressCallback? onProgress,
  }) async {
    final String? filterPath = (filter == null || filter.trim().isEmpty)
        ? null
        : await _resolveEffectPath(
            filter,
            'Filter',
            onProgress: onProgress,
          );
    return platformRun(
        androidFunction: () =>
            _deepArPlatformHandler.switchFilterAndroid(filterPath),
        iOSFunction: () =>
            _deepArPlatformHandler.switchFilterIos(filterPath, _textureId!));
  }

  /// Removes the currently active effect from the default `"effect"` slot.
  Future<String?> clearEffect() => switchEffect(null);

  /// Removes the currently active filter from the `"filters"` slot.
  Future<String?> clearFilter() => switchFilter(null);

  /// Removes the currently active face mask from the `"mask"` slot.
  Future<String?> clearFaceMask() => switchFaceMask(null);

  /// Removes all active effects, filters, and face masks.
  Future<void> clearAllEffects() async {
    await clearEffect();
    await clearFilter();
    await clearFaceMask();
  }

  /// Sets the intensity of the currently active filter
  ///
  /// [intensity] - Float value between 0.0 (no effect) and 1.0 (full effect)
  /// [filterName] - Optional filter name (defaults to "filters")
  Future<void> setFilterIntensity(double intensity,
      {String filterName = "filters"}) async {
    assert(intensity >= 0.0 && intensity <= 1.0,
        "Intensity must be between 0.0 and 1.0");
    await changeParameterFloat(
      gameObject: filterName,
      intensity: intensity,
    );
  }

  /// Enables or disables the currently active filter
  ///
  /// [enabled] - Boolean to enable/disable the filter
  /// [filterName] - Optional filter name (defaults to "filters")
  Future<void> setFilterEnabled(bool enabled,
      {String filterName = "filters"}) async {
    await changeParameterBool(
      gameObject: filterName,
      value: enabled,
    );
  }

  ///Moves the selected game object from its current position in a tree and sets it as a direct child of a target game object.
  Future<void> moveGameObject(
      {required String selectedGameObjectName,
      required String targetGameObjectName}) async {
    await platformRun(
        androidFunction: () => _deepArPlatformHandler.moveGameObject(
            selectedGameObjectName, targetGameObjectName),
        iOSFunction: () => _deepArPlatformHandler.moveGameObjectIos(
            _textureId!, selectedGameObjectName, targetGameObjectName));
  }

  /// Changes filter intensity (float parameter)
  ///
  /// This is a convenience method for adjusting filter intensity values.
  /// [gameObject] - The name of the filter/effect object
  /// [intensity] - Float value typically between 0.0 and 1.0
  /// [component] - Optional component name (defaults to empty string)
  /// [parameter] - Optional parameter name (defaults to "intensity")
  /// [fallbackCombinations] - Optional list of alternative parameter combinations to try
  Future<void> changeParameterFloat({
    required String gameObject,
    required double intensity,
    String component = "",
    String parameter = "intensity",
    List<Map<String, String>>? fallbackCombinations,
  }) async {
    assert(isInitialized, "DeepAR controller isn't initialized yet");

    await changeParameterWithFallback(
      gameObject: gameObject,
      component: component,
      parameter: parameter,
      newParameter: intensity,
      fallbackCombinations: fallbackCombinations,
    );
  }

  /// Changes filter boolean parameter
  ///
  /// This is a convenience method for toggling filter boolean values.
  /// [gameObject] - The name of the filter/effect object
  /// [value] - Boolean value to set
  /// [component] - Optional component name (defaults to empty string)
  /// [parameter] - Optional parameter name (defaults to "enabled")
  /// [fallbackCombinations] - Optional list of alternative parameter combinations to try
  Future<void> changeParameterBool({
    required String gameObject,
    required bool value,
    String component = "",
    String parameter = "enabled",
    List<Map<String, String>>? fallbackCombinations,
  }) async {
    assert(isInitialized, "DeepAR controller isn't initialized yet");

    await changeParameterWithFallback(
      gameObject: gameObject,
      component: component,
      parameter: parameter,
      newParameter: value,
      fallbackCombinations: fallbackCombinations,
    );
  }

  ///Changes a node or component newParameter.
  ///
  /// Only allowed datatype for newParameter are :
  /// String, Bool, Vector3, Vector4, Float
  Future<void> changeParameter({
    required String gameObject,
    required String component,
    required String parameter,
    dynamic newParameter,
  }) async {
    if (newParameter is String ||
        newParameter is bool ||
        newParameter is vector.Vector3 ||
        newParameter is vector.Vector4 ||
        newParameter is double) {
      Map<String, dynamic> arguments = {};
      arguments['gameObject'] = gameObject;
      arguments['component'] = component;
      arguments['parameter'] = parameter;

      if (newParameter is vector.Vector3) {
        arguments['x'] = newParameter.x;
        arguments['y'] = newParameter.y;
        arguments['z'] = newParameter.z;
      } else if (newParameter is vector.Vector4) {
        arguments['x'] = newParameter.x;
        arguments['y'] = newParameter.y;
        arguments['z'] = newParameter.z;
        arguments['w'] = newParameter.w;
      } else {
        arguments['newParameter'] = newParameter;
      }

      await platformRun(
          androidFunction: () =>
              _deepArPlatformHandler.changeParameter(arguments),
          iOSFunction: () => _deepArPlatformHandler.changeParameterIos(
              _textureId!, arguments));
    } else {
      log("Invalid datatype passed in newParameter");
      throw ("Invalid field newParameter. Please refer docs to pass correct value.");
    }
  }

  /// Changes a parameter with fallback combinations if the primary attempt fails
  ///
  /// This method tries the primary parameter combination first, then falls back
  /// to alternative combinations if the primary one fails.
  /// [fallbackCombinations] - List of maps with 'gameObject', 'component', 'parameter' keys
  Future<void> changeParameterWithFallback({
    required String gameObject,
    required String component,
    required String parameter,
    required dynamic newParameter,
    List<Map<String, String>>? fallbackCombinations,
  }) async {
    // Try the primary combination first
    try {
      await changeParameter(
        gameObject: gameObject,
        component: component,
        parameter: parameter,
        newParameter: newParameter,
      );
      log("Parameter changed successfully: $gameObject.$component.$parameter = $newParameter");
      return;
    } catch (e) {
      log("Primary parameter combination failed: $gameObject.$component.$parameter - $e");
    }

    // Try fallback combinations if provided
    if (fallbackCombinations != null) {
      for (int i = 0; i < fallbackCombinations.length; i++) {
        final combination = fallbackCombinations[i];
        try {
          await changeParameter(
            gameObject: combination['gameObject'] ?? gameObject,
            component: combination['component'] ?? component,
            parameter: combination['parameter'] ?? parameter,
            newParameter: newParameter,
          );
          log("Parameter changed with fallback ${i + 1}: ${combination['gameObject']}.${combination['component']}.${combination['parameter']} = $newParameter");
          return;
        } catch (e) {
          log("Fallback ${i + 1} failed: ${combination['gameObject']}.${combination['component']}.${combination['parameter']} - $e");
        }
      }
    }

    // If all attempts failed, throw an error
    throw Exception(
        "Failed to change parameter $gameObject.$component.$parameter with value $newParameter. All fallback combinations also failed.");
  }

  ///Flips Camera and return the current direction
  Future<CameraDirection> flipCamera() async {
    final result = await platformRun(
        androidFunction: _deepArPlatformHandler.flipCamera,
        iOSFunction: () => _deepArPlatformHandler.flipCameraIos(_textureId!));
    if (result != null && result) {
      _cameraDirection = _cameraDirection == CameraDirection.front
          ? CameraDirection.rear
          : CameraDirection.front;
      if (_cameraDirection == CameraDirection.front) _flashState = false;
    }
    return _cameraDirection;
  }

  ///Toggles flash and returns its status
  Future<bool> toggleFlash() async {
    bool result = await platformRun(
        androidFunction: _deepArPlatformHandler.toggleFlash,
        iOSFunction: () => _deepArPlatformHandler.toggleFlashIos(_textureId!));
    _flashState = result;
    return _flashState;
  }

  ///Fire named trigger of an fbx animation set on the currently loaded effect.
  Future<void> fireTrigger({required String trigger}) async {
    await platformRun(
        androidFunction: () => _deepArPlatformHandler.fireTrigger(trigger),
        iOSFunction: () =>
            _deepArPlatformHandler.fireTriggerIos(_textureId!, trigger));
  }

  ///Display debugging stats on screen.
  Future<void> showStats({required bool enabled}) async {
    await platformRun(
        androidFunction: () => _deepArPlatformHandler.showStats(enabled),
        iOSFunction: () =>
            _deepArPlatformHandler.showStatsIos(_textureId!, enabled));
  }

  ///Enable or disable global physics simulation.
  Future<void> simulatePhysics({required bool enabled}) async {
    await platformRun(
        androidFunction: () => _deepArPlatformHandler.simulatePhysics(enabled),
        iOSFunction: () =>
            _deepArPlatformHandler.simulatePhysicsIos(_textureId!, enabled));
  }

  ///Display physics colliders preview on screen.
  Future<void> showColliders({required bool enabled}) async {
    await platformRun(
        androidFunction: () => _deepArPlatformHandler.showColliders(enabled),
        iOSFunction: () =>
            _deepArPlatformHandler.showCollidersIos(_textureId!, enabled));
  }

  /// Pauses the camera feed and DeepAR rendering without releasing resources.
  Future<bool> pause() async {
    if (_isPaused) return true;
    final result = await platformRun(
      androidFunction: _deepArPlatformHandler.pauseAndroid,
      iOSFunction: () => _deepArPlatformHandler.pauseIos(_textureId!),
    );
    if (result) {
      _isPaused = true;
    }
    return result;
  }

  /// Resumes the camera feed and DeepAR rendering after [pause].
  Future<bool> resume() async {
    if (!_isPaused) return true;
    final result = await platformRun(
      androidFunction: _deepArPlatformHandler.resumeAndroid,
      iOSFunction: () => _deepArPlatformHandler.resumeIos(_textureId!),
    );
    if (result) {
      _isPaused = false;
    }
    return result;
  }

  /// Stream of processed DeepAR video frames when [startFrameCapture] is active.
  ///
  /// Useful for pushing AR-filtered frames to external video SDKs such as Agora.
  Stream<DeepArVideoFrame> get frameStream => _deepArPlatformHandler.frameStream
      .map((data) => DeepArVideoFrame.fromMap(data));

  /// Starts capturing processed AR frames on [frameStream].
  Future<bool> startFrameCapture({int? width, int? height}) async {
    return platformRun(
      androidFunction: () => _deepArPlatformHandler.startFrameCaptureAndroid(
        width: width,
        height: height,
      ),
      iOSFunction: () => _deepArPlatformHandler.startFrameCaptureIos(
        _textureId!,
        width: width,
        height: height,
      ),
    );
  }

  /// Stops capturing processed AR frames.
  Future<bool> stopFrameCapture() async {
    return platformRun(
      androidFunction: _deepArPlatformHandler.stopFrameCaptureAndroid,
      iOSFunction: () => _deepArPlatformHandler.stopFrameCaptureIos(_textureId!),
    );
  }

  ///Releases all resources required by DeepAR.
  Future<void> destroy() async {
    // Prevent concurrent destroy operations
    if (_isDestroying) {
      log("DeepAR destroy already in progress. Skipping.");
      return;
    }

    if (_textureId == null) {
      log("DeepAR controller is already destroyed or not initialized");
      return;
    }

    _isDestroying = true;

    try {
      log("Destroying DeepAR controller with textureId: $_textureId");
      await platformRun(
          androidFunction: _deepArPlatformHandler.destroy,
          iOSFunction: () => _deepArPlatformHandler.destroyIos(_textureId!));
      log("DeepAR controller destroyed successfully");
    } catch (e) {
      log("Error during DeepAR destroy: $e");
    } finally {
      // Reset controller state regardless of success/failure
      _resetState();
      // Record the time of destruction for initialization cooldown
      _lastDestroyTime = DateTime.now();
      _isDestroying = false;
    }
  }

  /// Process a static image with DeepAR effects
  ///
  /// This allows you to apply DeepAR effects to a static image instead of the camera feed
  /// [imagePath] is the path to the image file to process
  /// [outputPath] is the path where the processed image will be saved (optional)
  /// Returns the path to the processed image file
  Future<String?> processStaticImage({
    required String imagePath,
    String? outputPath,
  }) async {
    assert(isInitialized, "DeepAR controller isn't initialized yet");

    // If no output path is provided, create one in the temp directory
    outputPath ??=
        '${Directory.systemTemp.path}/deepar_processed_${DateTime.now().millisecondsSinceEpoch}.jpg';

    return platformRun(
      androidFunction: () => _deepArPlatformHandler.processStaticImageAndroid(
        imagePath: imagePath,
        outputPath: outputPath!,
      ),
      iOSFunction: () => _deepArPlatformHandler.processStaticImageIos(
        textureId: _textureId!,
        imagePath: imagePath,
        outputPath: outputPath!,
      ),
    );
  }

  /// Resets the internal state of the controller
  void _resetState() {
    _textureId = null;
    _isRecording = false;
    _isPaused = false;
    _flashState = false;
    _isFaceVisible = false;
    _cameraDirection = CameraDirection.front;
    // Don't reset _imageSize and _aspectRatio as they depend on resolution
    // which doesn't change between initializations
  }

  ///Listen to native delegate methods
  void _setNativeListenerIos() {
    try {
      _deepArPlatformHandler.setListenerIos(_textureId!);

      // Set up face visibility callback
      DeepArPlatformHandler.onFaceVisibilityChanged = (isVisible) {
        if (_isFaceVisible != isVisible) {
          _isFaceVisible = isVisible;
          onFaceVisibilityChanged?.call(isVisible);
          log("Face visibility changed: $isVisible");
        }
      };
    } catch (e) {
      log("Exception while setting iOS response listener, won't be able to notify flutter once files are available");
      log("Error $e");
    }
  }

  Future<bool> _askMediaPermission() async {
    await [
      Permission.camera,
      Permission.microphone,
    ].request();

    if (await Permission.camera.isGranted &&
        await Permission.microphone.isGranted) {
      return true;
    }

    return false;
  }
}
