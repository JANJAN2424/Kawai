import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'video_gallery_screen.dart';

class CustomLibraryScreen extends StatefulWidget {
  const CustomLibraryScreen({super.key});

  @override
  State<CustomLibraryScreen> createState() => _CustomLibraryScreenState();
}

class _CustomLibraryScreenState extends State<CustomLibraryScreen> {
  // Record with a lighter profile so the uploaded file is already compressed.
  static const ResolutionPreset _recordingResolution =
      ResolutionPreset.medium;
  static const int _recordingFps = 24;
  static const int _recordingVideoBitrate = 1000000;
  static const int _recordingAudioBitrate = 48000;
  CameraController? _controller;
  List<CameraDescription>? _cameras;
  bool _isRecording = false;
  bool _isUploading = false;
  double _uploadProgress = 0.0;

  static const int _maxSeconds = 7;
  int _secondsElapsed = 0;
  Timer? _recordingTimer;

  @override
  void initState() {
    super.initState();
    _initializeCamera();
  }

  CameraController _buildCameraController(CameraDescription camera) {
    return CameraController(
      camera,
      _recordingResolution,
      enableAudio: true,
      fps: _recordingFps,
      videoBitrate: _recordingVideoBitrate,
      audioBitrate: _recordingAudioBitrate,
    );
  }

  Future<void> _initializeCamera() async {
    _cameras = await availableCameras();
    if (_cameras!.isEmpty) {
      return;
    }

    final camera = _cameras!.firstWhere(
      (camera) => camera.lensDirection == CameraLensDirection.front,
      orElse: () => _cameras![0],
    );
    _controller = _buildCameraController(camera);

    await _controller!.initialize();
    await _controller!.prepareForVideoRecording();
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _recordingTimer?.cancel();
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _startRecording() async {
    if (_controller == null ||
        !_controller!.value.isInitialized ||
        _isRecording) {
      return;
    }

    await _controller!.startVideoRecording();
    setState(() {
      _isRecording = true;
      _secondsElapsed = 0;
    });

    _recordingTimer = Timer.periodic(const Duration(seconds: 1), (timer) async {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() => _secondsElapsed++);

      if (_secondsElapsed >= _maxSeconds) {
        timer.cancel();
        await _stopRecording();
      }
    });
  }

  Future<void> _stopRecording() async {
    if (!_isRecording) {
      return;
    }

    _recordingTimer?.cancel();
    _recordingTimer = null;

    final file = await _controller!.stopVideoRecording();
    setState(() {
      _isRecording = false;
      _secondsElapsed = 0;
    });

    _showSaveDialog(file.path);
  }

  void _showSaveDialog(String path) {
    final TextEditingController nameController = TextEditingController(
      text: 'sign_${DateTime.now().millisecondsSinceEpoch}',
    );

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        title: const Text('Save Sign'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Give your sign a name:'),
            const SizedBox(height: 12),
            TextField(
              controller: nameController,
              autofocus: true,
              decoration: InputDecoration(
                hintText: 'e.g. Hello, Thank You...',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(
                    color: Color(0xFF00782B),
                    width: 2,
                  ),
                ),
                prefixIcon: const Icon(Icons.edit, color: Color(0xFF00782B)),
              ),
              maxLength: 40,
              textCapitalization: TextCapitalization.words,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              await File(path).delete();
              // ignore: use_build_context_synchronously
              if (context.mounted) {
                // ignore: use_build_context_synchronously
                Navigator.pop(context);
              }
            },
            child: const Text('Discard', style: TextStyle(color: Colors.red)),
          ),
          ElevatedButton(
            onPressed: () {
              final name = nameController.text.trim().isEmpty
                  ? 'sign_${DateTime.now().millisecondsSinceEpoch}'
                  : nameController.text.trim();
              Navigator.pop(context);
              _uploadToFirebase(path, name);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF00782B),
            ),
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  // Uploads the recorded video to Firebase Storage under Recorded/[uid]/[name].mp4
  Future<void> _uploadToFirebase(String path, String videoName) async {
    setState(() {
      _isUploading = true;
      _uploadProgress = 0.0;
    });

    try {
      final user = FirebaseAuth.instance.currentUser;

      if (user == null) {
        // ✅ Fix: setState first (safe, no context), THEN guard + use context
        setState(() => _isUploading = false);
        if (!mounted) {
          return;
        }
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('You must be logged in to save videos.'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      final safeName = videoName
          .replaceAll(RegExp(r'[^\w\s-]'), '')
          .replaceAll(' ', '_');
      final fileName = '$safeName.mp4';

      final storageRef = FirebaseStorage.instance
          .ref()
          .child('Recorded')
          .child(user.uid)
          .child(fileName);

      final uploadTask = storageRef.putFile(
        File(path),
        SettableMetadata(
          contentType: 'video/mp4',
          customMetadata: {
            'resolutionPreset': _recordingResolution.name,
            'fps': '$_recordingFps',
            'videoBitrate': '$_recordingVideoBitrate',
            'audioBitrate': '$_recordingAudioBitrate',
          },
        ),
      );

      uploadTask.snapshotEvents.listen((TaskSnapshot snapshot) {
        if (mounted) {
          setState(() {
            _uploadProgress = snapshot.bytesTransferred / snapshot.totalBytes;
          });
        }
      });

      final snapshot = await uploadTask.whenComplete(() {});
      final downloadUrl = await snapshot.ref.getDownloadURL();
      debugPrint('Uploaded to Firebase: $downloadUrl');

      await File(path).delete();

      if (!mounted) {
        return;
      }
      setState(() {
        _isUploading = false;
        _uploadProgress = 1.0;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('"$videoName" saved successfully!'),
          backgroundColor: Colors.green,
          duration: const Duration(seconds: 2),
        ),
      );
    } on FirebaseException catch (e) {
      debugPrint('Firebase upload error: ${e.message}');
      if (!mounted) {
        return;
      }
      setState(() => _isUploading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Upload failed: ${e.message}'),
          backgroundColor: Colors.red,
        ),
      );
    } catch (e) {
      debugPrint('Upload exception: $e');
      if (!mounted) {
        return;
      }
      setState(() => _isUploading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Upload failed: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _switchCamera() async {
    if (_cameras!.length < 2) {
      return;
    }

    final newLens =
        _controller!.description.lensDirection == CameraLensDirection.front
        ? CameraLensDirection.back
        : CameraLensDirection.front;

    final newCam = _cameras!.firstWhere((c) => c.lensDirection == newLens);

    await _controller!.dispose();

    _controller = _buildCameraController(newCam);

    await _controller!.initialize();
    await _controller!.prepareForVideoRecording();
    if (mounted) {
      setState(() {});
    }
  }

  Widget _buildTimerBar(int secondsLeft, double timerProgress) {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: Column(
        children: [
          LinearProgressIndicator(
            value: timerProgress,
            minHeight: 6,
            backgroundColor: Colors.white24,
            valueColor: AlwaysStoppedAnimation<Color>(
              secondsLeft <= 2 ? Colors.red : const Color(0xFF4A9B9B),
            ),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: secondsLeft <= 2
                  ? Colors.red.withOpacity(0.85)
                  : Colors.black54,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.circle, color: Colors.red, size: 10),
                const SizedBox(width: 6),
                Text(
                  '$secondsLeft s left',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_controller == null || !_controller!.value.isInitialized) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('My Custom Sign Library'),
          backgroundColor: const Color(0xFF00782B),
        ),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final int secondsLeft = _maxSeconds - _secondsElapsed;
    final double timerProgress = _secondsElapsed / _maxSeconds;

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text('My Custom Sign Library'),
        backgroundColor: const Color(0xFF00782B),
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: Stack(
        children: [
          SizedBox.expand(
            child: FittedBox(
              fit: BoxFit.cover,
              child: SizedBox(
                width: _controller!.value.previewSize!.height,
                height: _controller!.value.previewSize!.width,
                child: CameraPreview(_controller!),
              ),
            ),
          ),
          if (_isRecording) _buildTimerBar(secondsLeft, timerProgress),
        ],
      ),
      bottomSheet: _isUploading
          ? Container(
              height: 120,
              color: Colors.black54,
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'Uploading… ${(_uploadProgress * 100).toStringAsFixed(0)}%',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 12),
                  LinearProgressIndicator(
                    value: _uploadProgress,
                    backgroundColor: Colors.white24,
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      Color(0xFF00782B),
                    ),
                  ),
                ],
              ),
            )
          : null,
      bottomNavigationBar: Container(
        color: const Color(0xFF00782B),
        padding: const EdgeInsets.symmetric(vertical: 30),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            IconButton(
              onPressed: _isRecording ? null : _switchCamera,
              icon: const Icon(
                Icons.flip_camera_ios,
                color: Colors.white,
                size: 38,
              ),
            ),
            GestureDetector(
              onTap: _isRecording ? _stopRecording : _startRecording,
              child: Container(
                width: 82,
                height: 82,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _isRecording ? Colors.red : Colors.white,
                  border: Border.all(color: Colors.white, width: 6),
                ),
                child: Icon(
                  _isRecording ? Icons.stop : Icons.videocam,
                  size: 46,
                  color: _isRecording ? Colors.white : const Color(0xFF00782B),
                ),
              ),
            ),
            GestureDetector(
              onTap: _isRecording
                  ? null
                  : () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const VideoGalleryScreen(),
                        ),
                      );
                    },
              child: Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withOpacity(0.3),
                  border: Border.all(color: Colors.white, width: 3),
                ),
                child: const Icon(
                  Icons.video_library,
                  size: 28,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
