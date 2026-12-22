import 'dart:developer';

import 'package:deepar_flutter_plus/deepar_flutter_plus.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:vector_math/vector_math_64.dart' as vector;

class FilterIntensityExample extends StatefulWidget {
  const FilterIntensityExample({super.key});

  @override
  State<FilterIntensityExample> createState() => _FilterIntensityExampleState();
}

class _FilterIntensityExampleState extends State<FilterIntensityExample> {
  final DeepArControllerPlus _controller = DeepArControllerPlus();
  bool _isInitialized = false;

  // Filter intensity values
  double _beautyIntensity = 0.5;
  double _smoothnessIntensity = 0.3;
  double _brightnessIntensity = 0.5;  // Changed from 0.0 to 0.5 for better visibility

  // Filter toggles
  bool _beautyEnabled = true;
  bool _smoothnessEnabled = true;
  bool _eyeEnhancementEnabled = false;

  // Current effect
  String _currentEffect = 'assets/effects/MakeupLook.deepar';
  
  // Add debug mode to track what's working
  bool _debugMode = true;

  // Available effects for testing
  final List<Map<String, String>> _availableEffects = [
    {'name': 'Beauty Filter', 'path': 'assets/effects/MakeupLook.deepar'},
    {'name': 'Smooth Skin', 'path': 'assets/effects/Vendetta_Mask.deepar'},
    {'name': 'Face Enhancement', 'path': 'assets/effects/viking_helmet.deepar'},
  ];

  @override
  void initState() {
    super.initState();
    _initializeDeepAR();
  }

  Future<void> _initializeDeepAR() async {
    try {
      // Request camera and microphone permissions
      await [Permission.camera, Permission.microphone].request();

      // Initialize DeepAR with your license keys
      final result = await _controller.initialize(
        androidLicenseKey:
            "d85643dd036c813eb547cd69ff945ca6165da09340382a0a1738ae8bf2ac10a1609047d22c35be36",
        iosLicenseKey: "your_ios_license_key",
        resolution: Resolution.medium,
      );

      if (result.success) {
        setState(() {
          _isInitialized = true;
        });

        // Load initial effect
        await _loadEffect(_currentEffect);

        log('DeepAR initialized successfully');
      } else {
        log('Failed to initialize DeepAR: ${result.message}');
      }
    } catch (e) {
      log('Error initializing DeepAR: $e');
    }
  }

  Future<void> _loadEffect(String effectPath) async {
    try {
      await _controller.switchEffect(effectPath);

      // Apply current parameter values after loading effect
      await _applyAllParameters();

      log('Effect loaded: $effectPath');
    } catch (e) {
      log('Error loading effect: $e');
    }
  }

  Future<void> _applyAllParameters() async {
    try {
      // Apply intensity parameters
      await _updateBeautyIntensity(_beautyIntensity);
      await _updateSmoothnessIntensity(_smoothnessIntensity);
      await _updateBrightnessIntensity(_brightnessIntensity);

      // Apply boolean parameters
      await _toggleBeauty(_beautyEnabled);
      await _toggleSmoothness(_smoothnessEnabled);
      await _toggleEyeEnhancement(_eyeEnhancementEnabled);
    } catch (e) {
      log('Error applying parameters: $e');
    }
  }

  // Beauty intensity adjustment
  Future<void> _updateBeautyIntensity(double value) async {
    try {
      await _controller.changeParameterFloat(
        gameObject: "Beauty",
        intensity: value,
        component: "",
        parameter: "intensity",
        fallbackCombinations: [
          {'gameObject': 'beauty', 'component': '', 'parameter': 'intensity'},
          {
            'gameObject': 'filters',
            'component': 'Beauty',
            'parameter': 'value'
          },
          {
            'gameObject': 'effect',
            'component': 'BeautyComponent',
            'parameter': 'intensity'
          },
          {
            'gameObject': 'BeautyFilter',
            'component': '',
            'parameter': 'strength'
          },
          {'gameObject': 'face', 'component': 'Beauty', 'parameter': 'amount'},
        ],
      );
      log('Beauty intensity updated to: $value');
    } catch (e) {
      log('Error updating beauty intensity: $e');
    }
  }

  // Smoothness intensity adjustment
  Future<void> _updateSmoothnessIntensity(double value) async {
    try {
      await _controller.changeParameterFloat(
        gameObject: "SkinSmooth",
        intensity: value,
        component: "",
        parameter: "intensity",
        fallbackCombinations: [
          {
            'gameObject': 'Smoothness',
            'component': '',
            'parameter': 'intensity'
          },
          {'gameObject': 'smooth', 'component': '', 'parameter': 'intensity'},
          {
            'gameObject': 'filters',
            'component': 'Smooth',
            'parameter': 'value'
          },
          {
            'gameObject': 'skin',
            'component': 'SmoothFilter',
            'parameter': 'amount'
          },
          {
            'gameObject': 'effect',
            'component': 'SmoothComponent',
            'parameter': 'smoothness'
          },
        ],
      );
      log('Smoothness intensity updated to: $value');
    } catch (e) {
      log('Error updating smoothness intensity: $e');
    }
  }

  // Brightness adjustment with comprehensive parameter testing
  Future<void> _updateBrightnessIntensity(double value) async {
    if (_debugMode) {
      log('========== TESTING BRIGHTNESS PARAMETERS ==========');
      log('Attempting to set brightness to: $value');
    }

    // Extended list of possible brightness parameter combinations
    final brightnessParameterCombinations = [
      // Direct brightness parameters
      {'gameObject': 'Brightness', 'component': '', 'parameter': 'intensity'},
      {'gameObject': 'brightness', 'component': '', 'parameter': 'intensity'},
      {'gameObject': 'Brightness', 'component': '', 'parameter': 'value'},
      {'gameObject': 'brightness', 'component': '', 'parameter': 'value'},
      {'gameObject': 'Brightness', 'component': '', 'parameter': 'amount'},
      {'gameObject': 'brightness', 'component': '', 'parameter': 'amount'},
      {'gameObject': 'Brightness', 'component': '', 'parameter': 'strength'},
      {'gameObject': 'brightness', 'component': '', 'parameter': 'strength'},
      {'gameObject': 'Brightness', 'component': '', 'parameter': 'brightness'},
      {'gameObject': 'brightness', 'component': '', 'parameter': 'brightness'},
      
      // Filter-based brightness
      {'gameObject': 'filters', 'component': 'Brightness', 'parameter': 'intensity'},
      {'gameObject': 'filters', 'component': 'brightness', 'parameter': 'intensity'},
      {'gameObject': 'filters', 'component': 'Brightness', 'parameter': 'value'},
      {'gameObject': 'filters', 'component': 'brightness', 'parameter': 'value'},
      {'gameObject': 'filters', 'component': '', 'parameter': 'brightness'},
      
      // Effect-based brightness
      {'gameObject': 'effect', 'component': 'Brightness', 'parameter': 'intensity'},
      {'gameObject': 'effect', 'component': 'BrightnessFilter', 'parameter': 'intensity'},
      {'gameObject': 'effect', 'component': 'BrightnessFilter', 'parameter': 'strength'},
      {'gameObject': 'effect', 'component': 'ColorCorrection', 'parameter': 'brightness'},
      {'gameObject': 'effect', 'component': 'PostProcess', 'parameter': 'brightness'},
      
      // Exposure-based (often used for brightness)
      {'gameObject': 'Exposure', 'component': '', 'parameter': 'intensity'},
      {'gameObject': 'exposure', 'component': '', 'parameter': 'intensity'},
      {'gameObject': 'Exposure', 'component': '', 'parameter': 'value'},
      {'gameObject': 'exposure', 'component': '', 'parameter': 'value'},
      {'gameObject': 'Exposure', 'component': '', 'parameter': 'exposure'},
      {'gameObject': 'exposure', 'component': '', 'parameter': 'exposure'},
      
      // Root and global parameters
      {'gameObject': 'root', 'component': '', 'parameter': 'brightness'},
      {'gameObject': '', 'component': '', 'parameter': 'brightness'},
      {'gameObject': 'Global', 'component': '', 'parameter': 'brightness'},
      {'gameObject': 'global', 'component': '', 'parameter': 'brightness'},
      
      // Face-specific brightness
      {'gameObject': 'face', 'component': 'Brightness', 'parameter': 'amount'},
      {'gameObject': 'face', 'component': 'brightness', 'parameter': 'amount'},
      {'gameObject': 'Face', 'component': 'Brightness', 'parameter': 'intensity'},
      {'gameObject': 'Face', 'component': 'brightness', 'parameter': 'intensity'},
      
      // Color correction alternatives
      {'gameObject': 'ColorCorrection', 'component': '', 'parameter': 'brightness'},
      {'gameObject': 'colorCorrection', 'component': '', 'parameter': 'brightness'},
      {'gameObject': 'ColorCorrect', 'component': '', 'parameter': 'brightness'},
      {'gameObject': 'colorCorrect', 'component': '', 'parameter': 'brightness'},
      
      // Light and luminance parameters
      {'gameObject': 'Light', 'component': '', 'parameter': 'intensity'},
      {'gameObject': 'light', 'component': '', 'parameter': 'intensity'},
      {'gameObject': 'Luminance', 'component': '', 'parameter': 'value'},
      {'gameObject': 'luminance', 'component': '', 'parameter': 'value'},
      
      // Post-processing alternatives
      {'gameObject': 'PostProcess', 'component': '', 'parameter': 'brightness'},
      {'gameObject': 'postProcess', 'component': '', 'parameter': 'brightness'},
      {'gameObject': 'PostProcessing', 'component': '', 'parameter': 'brightness'},
      {'gameObject': 'postProcessing', 'component': '', 'parameter': 'brightness'},
    ];

    try {
      await _controller.changeParameterFloat(
        gameObject: "Brightness",
        intensity: value,
        component: "",
        parameter: "intensity",
        fallbackCombinations: brightnessParameterCombinations,
      );
      if (_debugMode) {
        log('✅ Brightness intensity updated successfully to: $value');
      }
    } catch (e) {
      if (_debugMode) {
        log('❌ Error updating brightness intensity: $e');
        log('This might mean the current effect does not support brightness adjustment.');
        log('Try switching to a different effect or check the PARAMETER_DISCOVERY_GUIDE.md');
      }
    }
    
    if (_debugMode) {
      log('========== END BRIGHTNESS TESTING ==========');
    }
  }

  // Toggle beauty filter on/off
  Future<void> _toggleBeauty(bool enabled) async {
    try {
      await _controller.changeParameterBool(
        gameObject: "Beauty",
        value: enabled,
        component: "BeautyComponent",
        parameter: "enabled",
      );
      log('Beauty filter toggled: $enabled');
    } catch (e) {
      log('Error toggling beauty filter: $e');
    }
  }

  // Toggle smoothness filter on/off
  Future<void> _toggleSmoothness(bool enabled) async {
    try {
      await _controller.changeParameterBool(
        gameObject: "SkinSmooth",
        value: enabled,
        component: "SmoothComponent",
        parameter: "enabled",
      );
      log('Smoothness filter toggled: $enabled');
    } catch (e) {
      log('Error toggling smoothness filter: $e');
    }
  }

  // Toggle eye enhancement on/off
  Future<void> _toggleEyeEnhancement(bool enabled) async {
    try {
      await _controller.changeParameterBool(
        gameObject: "EyeEnhancer",
        value: enabled,
        component: "EyeComponent",
        parameter: "enhance",
      );
      log('Eye enhancement toggled: $enabled');
    } catch (e) {
      log('Error toggling eye enhancement: $e');
    }
  }

  // Alternative brightness testing method using exposure/gamma
  Future<void> _testAlternativeBrightness() async {
    if (_debugMode) {
      log('========== TESTING ALTERNATIVE BRIGHTNESS METHODS ==========');
    }
    
    final testValue = _brightnessIntensity;
    
    // Test 1: Try using exposure instead of brightness
    try {
      await _controller.changeParameter(
        gameObject: "exposure",
        component: "",
        parameter: "value",
        newParameter: testValue,
      );
      if (_debugMode) {
        log('✅ Alternative test 1: Exposure value set successfully');
      }
      return;
    } catch (e) {
      if (_debugMode) {
        log('❌ Alternative test 1 failed: $e');
      }
    }
    
    // Test 2: Try using gamma correction
    try {
      await _controller.changeParameter(
        gameObject: "gamma",
        component: "",
        parameter: "value",
        newParameter: 1.0 + testValue, // Gamma typically ranges from 0.5 to 2.0
      );
      if (_debugMode) {
        log('✅ Alternative test 2: Gamma correction set successfully');
      }
      return;
    } catch (e) {
      if (_debugMode) {
        log('❌ Alternative test 2 failed: $e');
      }
    }
    
    // Test 3: Try using light intensity
    try {
      await _controller.changeParameter(
        gameObject: "light",
        component: "DirectionalLight",
        parameter: "intensity",
        newParameter: testValue * 2.0, // Lights often need higher values
      );
      if (_debugMode) {
        log('✅ Alternative test 3: Light intensity set successfully');
      }
      return;
    } catch (e) {
      if (_debugMode) {
        log('❌ Alternative test 3 failed: $e');
      }
    }
    
    // Test 4: Try using a Vector4 for RGBA adjustment (common in shaders)
    try {
      final brightnessVector = vector.Vector4(testValue, testValue, testValue, 1.0);
      await _controller.changeParameter(
        gameObject: "colorAdjust",
        component: "ColorAdjustment",
        parameter: "brightness",
        newParameter: brightnessVector,
      );
      if (_debugMode) {
        log('✅ Alternative test 4: Vector4 brightness adjustment set successfully');
      }
      return;
    } catch (e) {
      if (_debugMode) {
        log('❌ Alternative test 4 failed: $e');
      }
    }
    
    if (_debugMode) {
      log('❌ All alternative brightness methods failed');
      log('The current effect likely does not support brightness adjustment');
      log('========== END ALTERNATIVE BRIGHTNESS TESTING ==========');
    }
  }
  
  // Color correction testing method
  Future<void> _testColorCorrection() async {
    if (_debugMode) {
      log('========== TESTING COLOR CORRECTION METHODS ==========');
    }
    
    final testValue = _brightnessIntensity;
    
    // Test 1: HSV adjustment
    try {
      await _controller.changeParameter(
        gameObject: "hsv",
        component: "",
        parameter: "value", // V in HSV stands for Value (brightness)
        newParameter: testValue,
      );
      if (_debugMode) {
        log('✅ Color correction test 1: HSV Value adjustment successful');
      }
      return;
    } catch (e) {
      if (_debugMode) {
        log('❌ Color correction test 1 failed: $e');
      }
    }
    
    // Test 2: RGB scaling
    try {
      final rgbScale = 1.0 + testValue; // Scale RGB values
      final rgbVector = vector.Vector3(rgbScale, rgbScale, rgbScale);
      await _controller.changeParameter(
        gameObject: "rgb",
        component: "ColorScale",
        parameter: "scale",
        newParameter: rgbVector,
      );
      if (_debugMode) {
        log('✅ Color correction test 2: RGB scaling successful');
      }
      return;
    } catch (e) {
      if (_debugMode) {
        log('❌ Color correction test 2 failed: $e');
      }
    }
    
    // Test 3: Contrast adjustment (often affects perceived brightness)
    try {
      await _controller.changeParameter(
        gameObject: "contrast",
        component: "",
        parameter: "value",
        newParameter: 1.0 + testValue,
      );
      if (_debugMode) {
        log('✅ Color correction test 3: Contrast adjustment successful');
      }
      return;
    } catch (e) {
      if (_debugMode) {
        log('❌ Color correction test 3 failed: $e');
      }
    }
    
    // Test 4: Saturation adjustment (can affect brightness perception)
    try {
      await _controller.changeParameter(
        gameObject: "saturation",
        component: "",
        parameter: "value",
        newParameter: 1.0 + testValue,
      );
      if (_debugMode) {
        log('✅ Color correction test 4: Saturation adjustment successful');
      }
      return;
    } catch (e) {
      if (_debugMode) {
        log('❌ Color correction test 4 failed: $e');
      }
    }
    
    if (_debugMode) {
      log('❌ All color correction methods failed');
      log('Try using effects that specifically support color adjustments');
      log('========== END COLOR CORRECTION TESTING ==========');
    }
  }

  @override
  void dispose() {
    _controller.destroy();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Filter Intensity Control'),
        backgroundColor: Colors.deepPurple,
        foregroundColor: Colors.white,
      ),
      body: _isInitialized
          ? Column(
              children: [
                // DeepAR Preview
                Expanded(
                  flex: 3,
                  child: Container(
                    margin: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.3),
                          blurRadius: 8,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: DeepArPreviewPlus(
                        _controller,
                        onViewCreated: () {
                          // Load effect when view is created
                          _loadEffect(_currentEffect);
                        },
                      ),
                    ),
                  ),
                ),

                // Controls Panel
                Expanded(
                  flex: 2,
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.grey[100],
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(20),
                        topRight: Radius.circular(20),
                      ),
                    ),
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Effect Selection
                          const Text(
                            'Select Effect:',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 8),
                          SizedBox(
                            height: 40,
                            child: ListView.builder(
                              scrollDirection: Axis.horizontal,
                              itemCount: _availableEffects.length,
                              itemBuilder: (context, index) {
                                final effect = _availableEffects[index];
                                final isSelected =
                                    effect['path'] == _currentEffect;
                                return Container(
                                  margin: const EdgeInsets.only(right: 8),
                                  child: ElevatedButton(
                                    onPressed: () {
                                      setState(() {
                                        _currentEffect = effect['path']!;
                                      });
                                      _loadEffect(_currentEffect);
                                    },
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: isSelected
                                          ? Colors.deepPurple
                                          : Colors.grey[300],
                                      foregroundColor: isSelected
                                          ? Colors.white
                                          : Colors.black,
                                    ),
                                    child: Text(effect['name']!),
                                  ),
                                );
                              },
                            ),
                          ),

                          const SizedBox(height: 20),

                          // Intensity Controls
                          const Text(
                            'Filter Intensity:',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 12),

                          // Beauty Intensity
                          _buildSliderControl(
                            'Beauty',
                            _beautyIntensity,
                            (value) {
                              setState(() {
                                _beautyIntensity = value;
                              });
                              _updateBeautyIntensity(value);
                            },
                          ),

                          // Smoothness Intensity
                          _buildSliderControl(
                            'Smoothness',
                            _smoothnessIntensity,
                            (value) {
                              setState(() {
                                _smoothnessIntensity = value;
                              });
                              _updateSmoothnessIntensity(value);
                            },
                          ),

                          // Brightness Intensity
                          _buildSliderControl(
                            'Brightness',
                            _brightnessIntensity,
                            (value) {
                              setState(() {
                                _brightnessIntensity = value;
                              });
                              _updateBrightnessIntensity(value);
                            },
                          ),

                          const SizedBox(height: 20),

                          // Toggle Controls
                          const Text(
                            'Filter Toggles:',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 8),

                          _buildSwitchControl(
                            'Beauty Filter',
                            _beautyEnabled,
                            (value) {
                              setState(() {
                                _beautyEnabled = value;
                              });
                              _toggleBeauty(value);
                            },
                          ),

                          _buildSwitchControl(
                            'Skin Smoothness',
                            _smoothnessEnabled,
                            (value) {
                              setState(() {
                                _smoothnessEnabled = value;
                              });
                              _toggleSmoothness(value);
                            },
                          ),

                          _buildSwitchControl(
                            'Eye Enhancement',
                            _eyeEnhancementEnabled,
                            (value) {
                              setState(() {
                                _eyeEnhancementEnabled = value;
                              });
                              _toggleEyeEnhancement(value);
                            },
                          ),
                          
                          const SizedBox(height: 20),
                          
                          // Debug and Testing Controls
                          const Text(
                            'Debug & Testing:',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 8),
                          
                          _buildSwitchControl(
                            'Debug Mode',
                            _debugMode,
                            (value) {
                              setState(() {
                                _debugMode = value;
                              });
                            },
                          ),
                          
                          const SizedBox(height: 12),
                          
                          // Test brightness with alternative methods
                          Row(
                            children: [
                              Expanded(
                                child: ElevatedButton(
                                  onPressed: () => _testAlternativeBrightness(),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.orange,
                                    foregroundColor: Colors.white,
                                  ),
                                  child: const Text('Test Alternative\nBrightness'),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: ElevatedButton(
                                  onPressed: () => _testColorCorrection(),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.blue,
                                    foregroundColor: Colors.white,
                                  ),
                                  child: const Text('Test Color\nCorrection'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            )
          : const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 16),
                  Text('Initializing DeepAR...'),
                ],
              ),
            ),
    );
  }

  Widget _buildSliderControl(
    String label,
    double value,
    ValueChanged<double> onChanged,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
            Text(
              '${(value * 100).round()}%',
              style: TextStyle(
                color: Colors.grey[600],
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        Slider(
          value: value,
          onChanged: onChanged,
          min: 0.0,
          max: 1.0,
          divisions: 20,
          activeColor: Colors.deepPurple,
        ),
        const SizedBox(height: 8),
      ],
    );
  }

  Widget _buildSwitchControl(
    String label,
    bool value,
    ValueChanged<bool> onChanged,
  ) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(fontWeight: FontWeight.w500),
        ),
        Switch(
          value: value,
          onChanged: onChanged,
          activeColor: Colors.deepPurple,
        ),
      ],
    );
  }
}
