import 'dart:developer';

import 'package:deepar_flutter_plus/deepar_flutter_plus.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:vector_math/vector_math_64.dart' as vector;

class _EffectOption {
  final String name;
  final String? path;
  final IconData icon;

  const _EffectOption({
    required this.name,
    required this.path,
    required this.icon,
  });
}

class FilterIntensityExample extends StatefulWidget {
  const FilterIntensityExample({super.key});

  @override
  State<FilterIntensityExample> createState() => _FilterIntensityExampleState();
}

class _FilterIntensityExampleState extends State<FilterIntensityExample> {
  final DeepArControllerPlus _controller = DeepArControllerPlus();

  bool _isInitialized = false;
  bool _isPaused = false;
  bool _showControls = true;
  String? _initError;

  double _beautyIntensity = 0.5;
  double _smoothnessIntensity = 0.3;
  double _brightnessIntensity = 0.5;

  String? _currentEffectPath = 'assets/effects/MakeupLook.deepar';

  static const List<_EffectOption> _effects = [
    _EffectOption(
      name: 'None',
      path: null,
      icon: Icons.block,
    ),
    _EffectOption(
      name: 'Beauty Filter',
      path: 'assets/effects/MakeupLook.deepar',
      icon: Icons.face_retouching_natural,
    ),
    _EffectOption(
      name: 'Vendetta Mask',
      path: 'assets/effects/Vendetta_Mask.deepar',
      icon: Icons.masks,
    ),
    _EffectOption(
      name: 'Viking Helmet',
      path: 'assets/effects/viking_helmet.deepar',
      icon: Icons.shield,
    ),
  ];

  bool get _supportsIntensityControls =>
      _currentEffectPath == 'assets/effects/MakeupLook.deepar';

  @override
  void initState() {
    super.initState();
    _initializeDeepAR();
  }

  @override
  void dispose() {
    _controller.destroy();
    super.dispose();
  }

  Future<void> _initializeDeepAR() async {
    setState(() {
      _initError = null;
      _isInitialized = false;
    });

    final statuses = await [
      Permission.camera,
      Permission.microphone,
    ].request();

    final cameraGranted = statuses[Permission.camera]?.isGranted ?? false;
    final micGranted = statuses[Permission.microphone]?.isGranted ?? false;
    if (!cameraGranted || !micGranted) {
      if (!mounted) return;
      setState(() {
        _initError = 'Camera and microphone permissions are required.';
      });
      return;
    }

    try {
      final result = await _controller.initialize(
        androidLicenseKey:
            'd85643dd036c813eb547cd69ff945ca6165da09340382a0a1738ae8bf2ac10a1609047d22c35be36',
        iosLicenseKey: '<YOUR-IOS-LICENSE-KEY>',
        resolution: Resolution.medium,
      );

      if (!mounted) return;
      if (result.success) {
        setState(() {
          _isInitialized = true;
        });
        await _selectEffect(_currentEffectPath);
      } else {
        setState(() {
          _initError = result.message;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _initError = 'Failed to initialize DeepAR: $e';
      });
    }
  }

  Future<void> _selectEffect(String? effectPath) async {
    setState(() {
      _currentEffectPath = effectPath;
    });

    try {
      if (effectPath == null) {
        await _controller.clearEffect();
      } else {
        await _controller.switchEffect(effectPath);
        if (_supportsIntensityControls) {
          await Future.delayed(const Duration(milliseconds: 200));
          await _applyParameters();
        }
      }
    } catch (e) {
      log('Error switching effect: $e');
    }
  }

  Future<void> _applyParameters() async {
    await _setBeautySoftAmount(_beautyIntensity);
    await _setBeautySmoothingAmount(_smoothnessIntensity);
    await _setLutBrightnessAmount(_brightnessIntensity);
  }

  Future<void> _setUniform({
    required String gameObject,
    required String parameter,
    required double value,
  }) async {
    try {
      await _controller.changeParameter(
        gameObject: gameObject,
        component: 'MeshRenderer',
        parameter: parameter,
        newParameter: vector.Vector4(value, value, value, value),
      );
    } catch (e) {
      log('Parameter update failed ($gameObject.MeshRenderer.$parameter): $e');
    }
  }

  Future<void> _setBeautySoftAmount(double value) => _setUniform(
        gameObject: 'beauty_V2',
        parameter: 'softAmount',
        value: value,
      );

  Future<void> _setBeautySmoothingAmount(double value) => _setUniform(
        gameObject: 'beauty_V2',
        parameter: 'smoothingAmount',
        value: value,
      );

  Future<void> _setLutBrightnessAmount(double value) => _setUniform(
        gameObject: 'LUT_quad',
        parameter: 'lutAmount',
        value: value,
      );

  Future<void> _togglePause() async {
    if (_isPaused) {
      await _controller.resume();
    } else {
      await _controller.pause();
    }
    if (!mounted) return;
    setState(() => _isPaused = !_isPaused);
  }

  Future<void> _takeScreenshot() async {
    try {
      final file = await _controller.takeScreenshot();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Screenshot saved: ${file.path.split('/').last}'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Screenshot failed: $e'),
          backgroundColor: Colors.redAccent,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          _buildPreview(),
          _buildTopBar(),
          if (_isInitialized) _buildBottomPanel(),
        ],
      ),
    );
  }

  Widget _buildPreview() {
    if (_initError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline,
                  color: Colors.redAccent, size: 48),
              const SizedBox(height: 12),
              Text(
                _initError!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _initializeDeepAR,
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    if (!_isInitialized) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: Colors.white),
            SizedBox(height: 12),
            Text(
              'Initializing DeepAR...',
              style: TextStyle(color: Colors.white70),
            ),
          ],
        ),
      );
    }

    return Center(
      child: AspectRatio(
        aspectRatio: _controller.aspectRatio,
        child: DeepArPreviewPlus(_controller),
      ),
    );
  }

  Widget _buildTopBar() {
    return SafeArea(
      child: Align(
        alignment: Alignment.topCenter,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              IconButton(
                icon: const Icon(Icons.arrow_back, color: Colors.white),
                onPressed: () => Navigator.of(context).pop(),
              ),
              const Expanded(
                child: Text(
                  'AR Effects & Filters',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (_isInitialized) ...[
                IconButton(
                  tooltip: _isPaused ? 'Resume camera' : 'Pause camera',
                  icon: Icon(
                    _isPaused ? Icons.play_arrow : Icons.pause,
                    color: Colors.white,
                  ),
                  onPressed: _togglePause,
                ),
                IconButton(
                  tooltip: 'Flip camera',
                  icon: const Icon(Icons.flip_camera_ios, color: Colors.white),
                  onPressed: _controller.flipCamera,
                ),
                IconButton(
                  tooltip: 'Take screenshot',
                  icon: const Icon(Icons.camera_alt_outlined,
                      color: Colors.white),
                  onPressed: _takeScreenshot,
                ),
                if (_supportsIntensityControls)
                  IconButton(
                    tooltip: _showControls
                        ? 'Hide intensity sliders'
                        : 'Show sliders',
                    icon: Icon(
                      _showControls ? Icons.tune : Icons.tune_outlined,
                      color: _showControls
                          ? Colors.deepPurpleAccent
                          : Colors.white,
                    ),
                    onPressed: () {
                      setState(() => _showControls = !_showControls);
                    },
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBottomPanel() {
    return SafeArea(
      child: Align(
        alignment: Alignment.bottomCenter,
        child: Container(
          margin: const EdgeInsets.all(12),
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.72),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: 44,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  scrollDirection: Axis.horizontal,
                  itemCount: _effects.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    final effect = _effects[index];
                    final isSelected = effect.path == _currentEffectPath;
                    return ChoiceChip(
                      avatar: Icon(
                        effect.icon,
                        size: 16,
                        color: isSelected ? Colors.white : Colors.white70,
                      ),
                      label: Text(effect.name),
                      selected: isSelected,
                      onSelected: (_) => _selectEffect(effect.path),
                      selectedColor: Colors.deepPurpleAccent,
                      backgroundColor: Colors.white.withValues(alpha: 0.1),
                      labelStyle: TextStyle(
                        color: isSelected ? Colors.white : Colors.white70,
                        fontWeight:
                            isSelected ? FontWeight.w600 : FontWeight.normal,
                        fontSize: 13,
                      ),
                      side: BorderSide.none,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(22),
                      ),
                    );
                  },
                ),
              ),
              if (_showControls && _supportsIntensityControls) ...[
                const SizedBox(height: 10),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(
                    children: [
                      _IntensitySlider(
                        label: 'Beauty',
                        value: _beautyIntensity,
                        onChanged: (v) {
                          setState(() => _beautyIntensity = v);
                          _setBeautySoftAmount(v);
                        },
                      ),
                      _IntensitySlider(
                        label: 'Smoothness',
                        value: _smoothnessIntensity,
                        onChanged: (v) {
                          setState(() => _smoothnessIntensity = v);
                          _setBeautySmoothingAmount(v);
                        },
                      ),
                      _IntensitySlider(
                        label: 'Brightness',
                        value: _brightnessIntensity,
                        onChanged: (v) {
                          setState(() => _brightnessIntensity = v);
                          _setLutBrightnessAmount(v);
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _IntensitySlider extends StatelessWidget {
  final String label;
  final double value;
  final ValueChanged<double> onChanged;

  const _IntensitySlider({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 82,
          child: Text(
            label,
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
        ),
        Expanded(
          child: SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 3,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
            ),
            child: Slider(
              value: value,
              onChanged: onChanged,
              min: 0.0,
              max: 1.0,
              activeColor: Colors.deepPurpleAccent,
              inactiveColor: Colors.white24,
            ),
          ),
        ),
        SizedBox(
          width: 36,
          child: Text(
            '${(value * 100).round()}%',
            textAlign: TextAlign.right,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
}
