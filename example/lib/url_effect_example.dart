import 'package:deepar_flutter_plus/deepar_flutter_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

class UrlEffectExample extends StatefulWidget {
  const UrlEffectExample({super.key});

  @override
  State<UrlEffectExample> createState() => _UrlEffectExampleState();
}

class _UrlEffectExampleState extends State<UrlEffectExample> {
  final DeepArControllerPlus _controller = DeepArControllerPlus();
  final TextEditingController _urlController = TextEditingController();

  bool _isInitialized = false;
  bool _isPaused = false;
  String? _initError;

  bool _isLoading = false;
  bool _didDownload = false;
  double? _downloadProgress; // null => indeterminate
  int _bytesReceived = 0;
  int? _totalBytes;
  String? _statusMessage;
  bool _isError = false;
  String? _activeEffectName;

  @override
  void initState() {
    super.initState();
    _initializeDeepAR();
  }

  @override
  void dispose() {
    _urlController.dispose();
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
      if (mounted) {
        setState(() {
          _initError = 'Camera and microphone permissions are required.';
        });
      }
      return;
    }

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
    } else {
      setState(() {
        _initError = result.message;
      });
    }
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim();
    if (text != null && text.isNotEmpty) {
      _urlController.text = text;
      _urlController.selection = TextSelection.fromPosition(
        TextPosition(offset: text.length),
      );
    }
  }

  Future<void> _loadEffectFromUrl() async {
    final rawUrl = _urlController.text.trim();
    final uri = Uri.tryParse(rawUrl);
    if (uri == null ||
        !uri.hasScheme ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.isEmpty) {
      setState(() {
        _isError = true;
        _statusMessage = 'Please enter a valid http/https URL to a .deepar file.';
      });
      return;
    }

    FocusScope.of(context).unfocus();
    final effectName = _resolveFileName(uri);

    setState(() {
      _isLoading = true;
      _didDownload = false;
      _downloadProgress = 0.0;
      _bytesReceived = 0;
      _totalBytes = null;
      _isError = false;
      _statusMessage = 'Checking cache for $effectName...';
    });

    try {
      await _controller.switchEffect(
        rawUrl,
        onProgress: (progress, downloaded, totalSize) {
          if (!mounted) return;
          setState(() {
            _didDownload = true;
            _downloadProgress = progress;
            _bytesReceived = downloaded;
            _totalBytes = totalSize;
            _statusMessage = 'Downloading $effectName...';
          });
        },
      );

      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _downloadProgress = 1.0;
        _activeEffectName = effectName;
        _isError = false;
        _statusMessage = _didDownload
            ? 'Downloaded & loaded $effectName'
            : 'Loaded $effectName from cache (instant!)';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _downloadProgress = null;
        _isError = true;
        _statusMessage = 'Failed to load effect: $e';
      });
    }
  }

  String _resolveFileName(Uri uri) {
    final segment =
        uri.pathSegments.isNotEmpty ? uri.pathSegments.last.trim() : '';
    return segment.isNotEmpty ? segment : uri.host;
  }

  String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }

  Future<void> _togglePause() async {
    if (_isPaused) {
      await _controller.resume();
    } else {
      await _controller.pause();
    }
    if (mounted) {
      setState(() => _isPaused = !_isPaused);
    }
  }

  Future<void> _clearEffect() async {
    await _controller.clearEffect();
    if (mounted) {
      setState(() {
        _activeEffectName = null;
        _isError = false;
        _statusMessage = 'Effect cleared';
      });
    }
  }

  Future<void> _clearCache() async {
    await _controller.clearEffectCache();
    if (mounted) {
      setState(() {
        _isError = false;
        _statusMessage = 'Effect cache cleared';
      });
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
          _buildBottomPanel(),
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
              const Icon(Icons.error_outline, color: Colors.redAccent, size: 48),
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
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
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
                  'URL Effect Loader',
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
                  tooltip: 'Clear effect',
                  icon: const Icon(Icons.layers_clear, color: Colors.white),
                  onPressed: _clearEffect,
                ),
                IconButton(
                  tooltip: 'Clear download cache',
                  icon: const Icon(Icons.delete_sweep, color: Colors.white),
                  onPressed: _clearCache,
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
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.78),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_activeEffectName != null) ...[
                Row(
                  children: [
                    const Icon(Icons.auto_awesome,
                        color: Colors.deepPurpleAccent, size: 16),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Active: $_activeEffectName',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
              ],
              TextField(
                controller: _urlController,
                enabled: !_isLoading,
                style: const TextStyle(color: Colors.white, fontSize: 14),
                keyboardType: TextInputType.url,
                textInputAction: TextInputAction.go,
                onSubmitted: (_) => _loadEffectFromUrl(),
                decoration: InputDecoration(
                  hintText: 'Paste .deepar effect URL (https://...)',
                  hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.45)),
                  filled: true,
                  fillColor: Colors.white.withValues(alpha: 0.08),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                  suffixIcon: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Paste URL',
                        icon: const Icon(Icons.content_paste,
                            color: Colors.white70, size: 20),
                        onPressed: _isLoading ? null : _pasteFromClipboard,
                      ),
                      IconButton(
                        tooltip: 'Clear URL',
                        icon: const Icon(Icons.clear,
                            color: Colors.white70, size: 20),
                        onPressed:
                            _isLoading ? null : () => _urlController.clear(),
                      ),
                    ],
                  ),
                ),
              ),
              if (_isLoading && _didDownload) ...[
                const SizedBox(height: 14),
                _buildProgressIndicator(),
              ],
              if (_statusMessage != null) ...[
                const SizedBox(height: 10),
                Text(
                  _statusMessage!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: _isError ? Colors.redAccent : Colors.white70,
                    fontSize: 12,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              SizedBox(
                height: 46,
                child: FilledButton.icon(
                  onPressed:
                      (!_isInitialized || _isLoading) ? null : _loadEffectFromUrl,
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.deepPurpleAccent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.download_rounded),
                  label: Text(
                    _isLoading
                        ? (_didDownload ? 'Downloading...' : 'Loading...')
                        : 'Load Effect',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProgressIndicator() {
    final progress = _downloadProgress;
    if (progress == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: const LinearProgressIndicator(
              minHeight: 8,
              backgroundColor: Colors.white12,
              valueColor:
                  AlwaysStoppedAnimation<Color>(Colors.deepPurpleAccent),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Downloaded ${_formatBytes(_bytesReceived)}',
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
        ],
      );
    }

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: progress),
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      builder: (context, animatedValue, _) {
        final percent = (animatedValue * 100).clamp(0, 100).toStringAsFixed(0);
        final byteLabel = _totalBytes != null
            ? '${_formatBytes(_bytesReceived)} / ${_formatBytes(_totalBytes!)}'
            : _formatBytes(_bytesReceived);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: animatedValue,
                minHeight: 8,
                backgroundColor: Colors.white12,
                valueColor: const AlwaysStoppedAnimation<Color>(
                  Colors.deepPurpleAccent,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  byteLabel,
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
                Text(
                  '$percent%',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}
