import 'dart:developer';
import 'dart:io';

import 'package:deepar_flutter_plus/deepar_flutter_plus.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

class PhotoEditExample extends StatefulWidget {
  const PhotoEditExample({super.key});

  @override
  State<PhotoEditExample> createState() => _PhotoEditExampleState();
}

class _PhotoEditExampleState extends State<PhotoEditExample> {
  final DeepArControllerPlus _controller = DeepArControllerPlus();
  bool _isInitialized = false;
  String? _selectedImagePath;
  String? _processedImagePath;
  bool _isProcessing = false;

  // Current effect
  String _currentEffect = 'assets/effects/MakeupLook.deepar';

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
        log('DeepAR initialized successfully');
      } else {
        log('Failed to initialize DeepAR: ${result.message}');
      }
    } catch (e) {
      log('Error initializing DeepAR: $e');
    }
  }

  Future<void> _pickImage() async {
    try {
      final ImagePicker picker = ImagePicker();
      final XFile? image = await picker.pickImage(source: ImageSource.gallery);

      if (image != null) {
        setState(() {
          _selectedImagePath = image.path;
          _processedImagePath = null;
        });
      }
    } catch (e) {
      log('Error picking image: $e');
    }
  }

  // Helper method to optimize image size before processing
  Future<String> _optimizeImageForProcessing(String originalPath) async {
    try {
      final originalFile = File(originalPath);
      final originalSize = await originalFile.length();

      log('Original image size: ${(originalSize / 1024 / 1024).toStringAsFixed(2)} MB');

      // If image is smaller than 2MB, use original
      if (originalSize < 2 * 1024 * 1024) {
        log('Image size is acceptable, using original');
        return originalPath;
      }

      // For larger images, we need to resize to prevent timeout
      log('Image is large (${(originalSize / 1024 / 1024).toStringAsFixed(2)} MB), needs optimization');
      
      // Create a copy with reduced quality for processing
      final directory = await getTemporaryDirectory();
      final optimizedPath =
          '${directory.path}/optimized_${DateTime.now().millisecondsSinceEpoch}.jpg';

      // Simple file copy approach - in production use flutter_image_compress
      // For now, we'll warn the user about large images
      await originalFile.copy(optimizedPath);
      
      log('Created optimized copy at: $optimizedPath');
      log('RECOMMENDATION: For better results, compress images to under 2MB before processing');

      return optimizedPath;
    } catch (e) {
      log('Error optimizing image, using original: $e');
      return originalPath;
    }
  }

  Future<void> _processImage() async {
    if (_selectedImagePath == null) return;

    setState(() {
      _isProcessing = true;
    });

    try {
      // First load the effect with a delay to ensure it's fully loaded
      await _controller.switchEffect(_currentEffect);
      log('Effect loaded: $_currentEffect');

      // Add a delay to ensure the effect is fully initialized
      await Future.delayed(const Duration(milliseconds: 500));
      log('Effect initialization delay completed');

      // Optimize image for faster processing
      final optimizedImagePath =
          await _optimizeImageForProcessing(_selectedImagePath!);
      log('Using image path for processing: $optimizedImagePath');

      // Get temporary directory for processed image
      final directory = await getTemporaryDirectory();
      final outputPath =
          '${directory.path}/processed_${DateTime.now().millisecondsSinceEpoch}.jpg';

      log('Starting image processing with output path: $outputPath');

      // Try processing with different timeout strategies
      await _processWithMultipleAttempts(optimizedImagePath, outputPath);
      
    } catch (e) {
      log('Error processing image: $e');
      setState(() {
        _isProcessing = false;
      });

      // Show specific error messages based on error type
      String errorMessage = 'Failed to process image';
      if (e.toString().contains('TIMEOUT_ERROR')) {
        errorMessage =
            'Processing timed out. Try with a smaller image or different effect.';
      } else if (e.toString().contains('timeout')) {
        errorMessage =
            'Processing took too long. Please try again with a smaller image.';
      } else if (e.toString().contains('PROCESSING_ERROR')) {
        errorMessage =
            'Image processing failed. Please try a different image or effect.';
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(errorMessage),
            backgroundColor: Colors.red,
            action: SnackBarAction(
              label: 'Retry',
              textColor: Colors.white,
              onPressed: () {
                _processImage();
              },
            ),
            duration: const Duration(seconds: 6),
          ),
        );
      }
    }
  }

  // Process with multiple timeout strategies and retry logic
  Future<void> _processWithMultipleAttempts(String imagePath, String outputPath) async {
    const timeouts = [30, 45, 60]; // Try different timeout durations
    
    for (int i = 0; i < timeouts.length; i++) {
      try {
        log('Processing attempt ${i + 1}/${timeouts.length} with ${timeouts[i]}s timeout');
        
        final result = await Future.any([
          _controller.processStaticImage(
            imagePath: imagePath,
            outputPath: outputPath,
          ),
          Future.delayed(
            Duration(seconds: timeouts[i]),
            () => throw Exception('Processing timeout after ${timeouts[i]} seconds'),
          ),
        ]);

        // If we get here, processing was successful
        await _handleSuccessfulProcessing(outputPath);
        return; // Exit the retry loop
        
      } catch (e) {
        log('Attempt ${i + 1} failed: $e');
        
        // If this is the last attempt, rethrow the error
        if (i == timeouts.length - 1) {
          rethrow;
        }
        
        // If it's a timeout, try again with longer timeout
        if (e.toString().contains('timeout') || e.toString().contains('TIMEOUT')) {
          log('Timeout detected, trying with longer timeout...');
          await Future.delayed(const Duration(milliseconds: 1000)); // Brief pause
          continue;
        } else {
          // If it's not a timeout error, don't retry
          rethrow;
        }
      }
    }
  }

  // Handle successful processing
  Future<void> _handleSuccessfulProcessing(String outputPath) async {
    // Verify the output file exists
    final outputFile = File(outputPath);
    if (await outputFile.exists()) {
      final outputSize = await outputFile.length();
      log('Image processing completed successfully');
      log('Output file size: ${(outputSize / 1024 / 1024).toStringAsFixed(2)} MB');

      setState(() {
        _processedImagePath = outputPath;
        _isProcessing = false;
      });

      // Show success message
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Image processed successfully!'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } else {
      throw Exception('Processed image file was not created');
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
        title: const Text('Photo Edit Example'),
        backgroundColor: Colors.deepPurple,
        foregroundColor: Colors.white,
      ),
      body: _isInitialized
          ? SingleChildScrollView(
              child: Column(
                children: [
                  // Effect Selection
                  Container(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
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
                      ],
                    ),
                  ),

                  // Image Preview Section
                  Container(
                    height: 300,
                    margin: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.grey[200],
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: _selectedImagePath != null
                        ? ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.file(
                              File(_selectedImagePath!),
                              fit: BoxFit.cover,
                            ),
                          )
                        : const Center(
                            child: Text('No image selected'),
                          ),
                  ),

                  // Processed Image Preview (if available)
                  if (_processedImagePath != null)
                    Container(
                      height: 300,
                      margin: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.grey[200],
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.file(
                          File(_processedImagePath!),
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),

                  // Action Buttons
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        ElevatedButton.icon(
                          onPressed: _pickImage,
                          icon: const Icon(Icons.photo_library),
                          label: const Text('Pick Image'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.deepPurple,
                            foregroundColor: Colors.white,
                          ),
                        ),
                        ElevatedButton.icon(
                          onPressed: _isProcessing ? null : _processImage,
                          icon: _isProcessing
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.auto_fix_high),
                          label:
                              Text(_isProcessing ? 'Processing...' : 'Process'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.deepPurple,
                            foregroundColor: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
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
}
