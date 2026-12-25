import 'dart:async';
import 'dart:developer';
import 'dart:io';

import 'package:deepar_flutter_plus/deepar_flutter_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:permission_handler/permission_handler.dart';

import 'filter_intensity_example.dart';
import 'photo_edit_example.dart';
import 'url_effect_example.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'DeepAR Flutter Plus Examples',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
        useMaterial3: true,
      ),
      home: const ExampleList(),
    );
  }
}

class ExampleList extends StatelessWidget {
  const ExampleList({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('DeepAR Flutter Plus Examples'),
        backgroundColor: Colors.deepPurple,
        foregroundColor: Colors.white,
      ),
      body: ListView(
        children: [
          ListTile(
            title: const Text('Filter Intensity Example'),
            subtitle: const Text('Real-time filter intensity control'),
            trailing: const Icon(Icons.arrow_forward_ios),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const FilterIntensityExample(),
                ),
              );
            },
          ),
          ListTile(
            title: const Text('Photo Edit Example'),
            subtitle: const Text('Apply filters to photos from gallery'),
            trailing: const Icon(Icons.arrow_forward_ios),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const PhotoEditExample(),
                ),
              );
            },
          ),
          ListTile(
            title: const Text('URL Effect Loader'),
            subtitle: const Text(
                'Paste a .deepar URL, download with progress, and preview live'),
            trailing: const Icon(Icons.arrow_forward_ios),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const UrlEffectExample(),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class ARView extends StatefulWidget {
  const ARView({super.key});

  @override
  State<ARView> createState() => _ARViewState();
}

class _ARViewState extends State<ARView> {
  final DeepArControllerPlus _controller = DeepArControllerPlus();
  bool _isInitialized = false;
  final String _effectURL = 'assets/effects/background_blur.deepar';
  // ignore: unused_field
  double _downloadProgress = 0;
  StreamSubscription<FileResponse>? _downloadSubscription;

  @override
  void initState() {
    _checkPermissionsAndInitialize();

    super.initState();
  }

  Future<void> _checkPermissionsAndInitialize() async {
    // Request camera and microphone permissions
    final cameraStatus = await Permission.camera.request();
    final microphoneStatus = await Permission.microphone.request();

    if (cameraStatus.isGranted && microphoneStatus.isGranted) {
      await _initializeAR();
      if (Platform.isIOS) {
        // Delay for iOS to ensure platform view is ready
        Future.delayed(const Duration(seconds: 2), () {
          _cancelDownload();
          _switchEffect();
        });
      }
    } else {
      // Handle case when permissions are not granted
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Camera and microphone access is required for AR features',
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _cancelDownload() {
    _downloadProgress = 0;
    _downloadSubscription?.cancel();
    _downloadSubscription = null;
  }

  Future<void> _switchEffect() async {
    if (!mounted) return;

    setState(() {
      _isInitialized = false;
    });

    final fileStream = DefaultCacheManager().getFileStream(
      _effectURL,
      withProgress: true,
    );

    _downloadSubscription = fileStream.listen(
      (result) async {
        if (result is DownloadProgress) {
          if (mounted) {
            setState(() {
              _downloadProgress = result.progress ?? 0;
            });
          }
          log('Download progress: ${result.progress}');
        } else if (result is FileInfo) {
          try {
            await _controller.switchEffect(result.file.path);
            if (mounted) {
              setState(() {
                _isInitialized = true;
              });
            }
          } catch (e) {
            log('Error switching effect: $e');
            if (mounted) {
              setState(() {
                _isInitialized = true;
              });
            }
          }
        }
      },
      onError: (e) {
        log('Error downloading effect: $e');
        if (mounted) {
          setState(() {
            _isInitialized = true;
          });
        }
      },
      onDone: () {
        _downloadSubscription = null;
      },
    );
  }

  Future<void> _initializeAR() async {
    if (!mounted) return;

    try {
      final result = await _controller.initialize(
        androidLicenseKey:
            "d85643dd036c813eb547cd69ff945ca6165da09340382a0a1738ae8bf2ac10a1609047d22c35be36",
        iosLicenseKey: "<YOUR-IOS-LICENSE-KEY>",
        resolution: Resolution.medium,
      );

      log('AR initialization result: ${result.success}, message: ${result.message}');

      if (result.success) {
        _controller.switchEffect(_effectURL);

        // For iOS, we need to wait for the platform view to be created
        if (Platform.isIOS) {
          log('iOS platform detected, waiting for view initialization');
          // Check initialization status periodically
          _checkIOSInitialization();
        } else {
          setState(() {
            _isInitialized = true;
          });
        }
      } else {
        log('Failed to initialize AR: ${result.message}');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Failed to initialize AR: ${result.message}'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e, s) {
      log('Error initializing AR: $e', stackTrace: s);
    }
  }

  // Helper method to check iOS initialization status
  void _checkIOSInitialization() {
    // Start a timer to check initialization status
    Timer.periodic(const Duration(milliseconds: 500), (timer) {
      if (_controller.isInitialized) {
        log('iOS view is now initialized');
        setState(() {
          _isInitialized = true;
        });
        timer.cancel();
      } else if (timer.tick > 20) {
        // Timeout after 10 seconds
        log('Timeout waiting for iOS view initialization');
        timer.cancel();
      }
    });
  }

  @override
  void dispose() {
    _cancelDownload();
    _controller.destroy();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Basic AR Example'),
      ),
      body: _isInitialized
          ? Transform.scale(
              scale: _controller.aspectRatio * 1.3, //change value as needed
              child: DeepArPreviewPlus(_controller),
            )
          : const Center(
              child: CircularProgressIndicator(),
            ),
    );
  }
}
