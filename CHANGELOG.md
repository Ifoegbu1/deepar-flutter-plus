## 0.3.2

- **Android Static Image Processing Fix**
  - Replaced blocking main-thread `Thread.sleep()` / `Object.wait()` in `DeepArPlugin.java` with an asynchronous `Handler` + background `Executor` pipeline to eliminate ANRs and timeouts

- **Example App Polish**
  - Redesigned `FilterIntensityExample` and `main.dart` with dark Material 3 UI, accurate effect names (`None`, `Beauty Filter`, `Vendetta Mask`, `Viking Helmet`), and context-aware Beauty/Smoothness/Brightness sliders wired directly to `MakeupLook.deepar`'s `MeshRenderer` shader uniforms (`softAmount`, `smoothingAmount`, `lutAmount`)
  - Removed the deprecated Photo Edit example

## 0.3.1

- **Built-in URL Download Progress & Cache Management**
  - Added `EffectDownloadProgressCallback` and optional `onProgress` parameter to `switchEffect()`, `switchFilter()`, and `switchFaceMask()` using `DefaultCacheManager().getFileStream(..., withProgress: true)` so remote URLs stream download progress and automatically load from cache on subsequent calls
  - Added `clearEffectCache()` to clear cached remote effects

- **Android CameraX Fixes**
  - Fixed `IllegalStateException` in `SafeCameraXHandler` with DeepAR Android SDK `5.6.22` by running `ImageAnalysis` on the main executor (`DeepAR.checkValidState()` requires `receiveFrame()` on the initialization thread)
  - Added automatic camera lens fallback in `SafeCameraXHandler` when the requested lens (e.g., front camera on single-camera devices/emulators) is unavailable

- **Example App**
  - Added `UrlEffectExample` (`example/lib/url_effect_example.dart`) showcasing URL pasting, smooth animated download progress, instant cache hits, pause/resume, and effect/cache clearing
  - Fixed compile errors in `example/lib/main.dart`

## 0.3.0

- **Android 16KB Page Size Compliance (#13)**
  - Replaced bundled 4KB-aligned `deepar.aar` with `ai.deepar.ar:DeepAR:5.6.22` from DeepAR's Maven repository
  - Upgraded CameraX (`camera-core`, `camera-lifecycle`, `camera-camera2`) to `1.4.2`, `compileSdkVersion` to `35`, and AGP to `8.9.1`

- **iOS dSYM & Shutdown Stability (#8, #10)**
  - Packaged `DeepAR.framework` and its matching `DeepAR.framework.dSYM` into `DeepAR.xcframework` to resolve TestFlight missing-dSYM warnings
  - Hardened iOS `destroy()` / `shutdown()` lifecycle to stop active capture/recording, detach camera before `shutdown()`, wait for `didFinishShutdown()` (with fallback timeout), and guard against double-destroy crashes

- **Filter & Effect Reset (#11)**
  - Added `clearEffect()`, `clearFilter()`, `clearFaceMask()`, and `clearAllEffects()`
  - Updated `switchEffect()`, `switchFilter()`, `switchFaceMask()`, and `switchEffectWithSlot()` to accept `null` or empty strings on both Android and iOS

- **Pause & Resume Camera (#3)**
  - Added `pause()`, `resume()`, and `isPaused` across Dart, Android (`SafeCameraXHandler` + `changeLiveMode`), and iOS (`CameraController` + `DeepAR.pause()`/`resume()`)

- **Xiaomi / CameraX Stability (#5)**
  - Added `rowStride` / `pixelStride`-aware `YUV_NV21` frame packing in `SafeCameraXHandler` for devices with padded YUV planes
  - Moved `ImageAnalysis` onto a dedicated background `ExecutorService`, migrated to `ResolutionSelector`, and fixed landscape orientation detection

- **Agora / External Video Source Integration (#12)**
  - Added `startFrameCapture()`, `stopFrameCapture()`, `frameStream`, and `DeepArVideoFrame` (`rgba` on Android, `bgra` on iOS)
  - Added `AGORA_INTEGRATION.md` with a complete `agora_rtc_engine` bridge example

## 0.2.0

- Added face detection and static image processing features 🎭

  - Added `isFaceVisible` property to check if a face is currently detected
  - Added `onFaceVisibilityChanged` callback to get notified when face visibility changes
  - Added `processStaticImage()` method to apply effects to static images instead of camera feed
  - Improved native platform integration for face detection events

- Fixed iOS camera reinitialization issue 🛠️
  - Fixed white screen issue when destroying and recreating the controller on iOS
  - Added proper cleanup and delay mechanisms for camera resources
  - Improved camera initialization sequence to ensure proper restart
  - Enhanced logging for better debugging

## 0.1.9

- Updated iOS implementation for new DeepAR SDK 🚀
  - Fixed compatibility issues with the latest DeepAR SDK
  - Updated code to use the new API structure
  - Removed references to deprecated ARView class
  - Improved error handling for effect loading

## 0.1.8

- Fixed iOS camera initialization issues 🛠️

  - Added better error handling and debugging for iOS initialization
  - Improved platform view creation process with proper timing
  - Added fallback dimensions when native dimensions can't be retrieved
  - Enhanced example app with iOS-specific initialization handling

- Fixed iOS effect loading issues 🛠️
  - Improved error handling and debugging for effect loading on iOS
  - Enhanced path resolution for effects from assets, file paths, and URLs
  - Added proper error reporting when effects can't be found or loaded
  - Fixed issues with asset path resolution on iOS

## 0.1.7

- **BREAKING CHANGE**: Changed `initialize()` method to return `InitializeResult` with success status and message 🚨
  - Previously returned only a boolean value
  - Now returns an object with `success` (boolean) and `message` (string) properties
  - Provides more detailed information about initialization results
  - Requires updating code that calls `initialize()` to handle the new return type

## 0.1.6

- Fixed iOS framework linking errors 🛠️
  - Resolved "Undefined symbol" linker errors in iOS builds
  - Fixed framework search paths to properly locate DeepAR.framework

## 0.1.5

- Fixed iOS podspec configuration for DeepAR.framework 🛠️
  - Updated preserve_paths to correctly reference the framework
  - Improved xcconfig settings for better iOS integration

## 0.1.4

- Fixed controller initialization and camera issues ([#2](https://github.com/Ifoegbu1/deepar-flutter-plus/issues/2)) 🛠️
  - Added safeguards for Android BufferQueue abandonment issues
  - Fixed "dequeueBuffer: BufferQueue has been abandoned" errors during quick init/destroy cycles
  - Added protection against race conditions in controller lifecycle
  - Improved resource cleanup to prevent memory leaks
  - Enhanced controller state management for more reliable operation
  - Properly reset controller state during destroy
  - Improved initialization process with better error handling
  - Added safeguards for reinitializing the controller

## 0.1.3

- Added issue tracker URL to package metadata 📋
- Improved package discoverability on pub.dev

## 0.1.2

- Fixed iOS build error: 'deepar_flutter-Swift.h' file not found 🛠️
- Updated module name in podspec to match package name

## 0.1.1

- Fixed Android build issue with newer versions of Android Gradle Plugin 🛠️

## 0.1.0

- Code Refactoring 🔄

## 0.0.9

- Added enhanced iOS support for effect loading 📱
  - Support for loading effects, filters and masks from URLs and file paths

## 0.0.8

- Renamed core classes to include "Plus" suffix for better clarity 🏷️
  - `DeepArController` → `DeepArControllerPlus`
  - `DeepArPreview` → `DeepArPreviewPlus`

## 0.0.7

- Now you can load effects, filters, and masks from:
  - Asset files
  - File paths (e.g., "/path/to/effect/file.deepar")
  - URLs (e.g., "https://example.com/effects/effect.deepar")
- Added automatic caching for downloaded effects

## 0.0.6

- Added support for loading effects from file paths 🎉
- Now you can load effects from:
  - File paths (e.g., "/path/to/effect/file.deepar")
- Perfect for loading downloaded or dynamically stored effects
