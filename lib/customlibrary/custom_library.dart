import 'dart:io';
import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'video_gallery_screen.dart';

class CustomLibraryScreen extends StatefulWidget {
  const CustomLibraryScreen({Key? key}) : super(key: key);

  @override
  State<CustomLibraryScreen> createState() => _CustomLibraryScreenState();
}

class _CustomLibraryScreenState extends State<CustomLibraryScreen> {
  CameraController? _controller;
  List<CameraDescription>? _cameras;
  bool _isRecording = false;
  bool _isUploading = false;
  double _uploadProgress = 0.0;

  @override
  void initState() {
    super.initState();
    _initializeCamera();
  }

  Future<void> _initializeCamera() async {
    _cameras = await availableCameras();
    if (_cameras!.isEmpty) return;

    _controller = CameraController(
      _cameras!.firstWhere(
        (camera) => camera.lensDirection == CameraLensDirection.front,
        orElse: () => _cameras![0],
      ),
      ResolutionPreset.max,
      enableAudio: true,
    );

    await _controller!.initialize();
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _startRecording() async {
    if (_controller == null ||
        !_controller!.value.isInitialized ||
        _isRecording) return;

    await _controller!.startVideoRecording();
    setState(() => _isRecording = true);
  }

  Future<void> _stopRecording() async {
    if (!_isRecording) return;

    final file = await _controller!.stopVideoRecording();
    setState(() => _isRecording = false);

    _showSaveDialog(file.path);
  }

  /// Uploads the recorded video to Firebase Storage under the "Recorded/" folder.
  Future<void> _uploadToFirebase(String path) async {
    setState(() {
      _isUploading = true;
      _uploadProgress = 0.0;
    });

    try {
      // ✅ Get current logged-in user
      final user = FirebaseAuth.instance.currentUser;

      if (user == null) {
        setState(() => _isUploading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('You must be logged in to save videos.'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final fileName = 'sign_$timestamp.mp4';

      // ✅ Save under: Recorded/<uid>/sign_<timestamp>.mp4
      // Each user only sees their own videos in the gallery
      final storageRef = FirebaseStorage.instance
          .ref()
          .child('Recorded')
          .child(user.uid)
          .child(fileName);

      final uploadTask = storageRef.putFile(
        File(path),
        SettableMetadata(contentType: 'video/mp4'),
      );

      // Listen to upload progress
      uploadTask.snapshotEvents.listen((TaskSnapshot snapshot) {
        if (mounted) {
          setState(() {
            _uploadProgress =
                snapshot.bytesTransferred / snapshot.totalBytes;
          });
        }
      });

      // Await completion
      final snapshot = await uploadTask.whenComplete(() {});

      // Get the public download URL (optional — useful for VideoGalleryScreen)
      final downloadUrl = await snapshot.ref.getDownloadURL();
      debugPrint('✅ Uploaded to Firebase: $downloadUrl');

      // Clean up the local temp file
      await File(path).delete();

      if (mounted) {
        setState(() {
          _isUploading = false;
          _uploadProgress = 1.0;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Video saved successfully!'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 2),
          ),
        );
      }
    } on FirebaseException catch (e) {
      debugPrint('Firebase upload error: ${e.message}');
      if (mounted) {
        setState(() => _isUploading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Upload failed: ${e.message}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      debugPrint('Upload exception: $e');
      if (mounted) {
        setState(() => _isUploading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Upload failed: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _showSaveDialog(String path) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Save Sign?'),
        content: const Text('Save this video to your library?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              await File(path).delete();
              Navigator.pop(context);
            },
            child: const Text('Discard'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _uploadToFirebase(path); // 🔥 Firebase upload
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF4A9B9B),
            ),
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Future<void> _switchCamera() async {
    if (_cameras!.length < 2) return;

    final newLens =
        _controller!.description.lensDirection == CameraLensDirection.front
            ? CameraLensDirection.back
            : CameraLensDirection.front;

    final newCam = _cameras!.firstWhere((c) => c.lensDirection == newLens);

    await _controller!.dispose();

    _controller = CameraController(
      newCam,
      ResolutionPreset.max,
      enableAudio: true,
    );

    await _controller!.initialize();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    if (_controller == null || !_controller!.value.isInitialized) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('My Custom Sign Library'),
          backgroundColor: const Color(0xFF4A9B9B),
        ),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text('My Custom Sign Library'),
        backgroundColor: const Color(0xFF4A9B9B),
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: SizedBox.expand(
        child: FittedBox(
          fit: BoxFit.cover,
          child: SizedBox(
            width: _controller!.value.previewSize!.height,
            height: _controller!.value.previewSize!.width,
            child: CameraPreview(_controller!),
          ),
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: _isRecording
          ? Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.red.withOpacity(0.9),
                borderRadius: BorderRadius.circular(30),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.circle, color: Colors.white, size: 14),
                  SizedBox(width: 8),
                  Text(
                    'Recording',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ],
              ),
            )
          : null,

      // 🔥 Upload progress indicator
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
                        color: Colors.white, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  LinearProgressIndicator(
                    value: _uploadProgress,
                    backgroundColor: Colors.white24,
                    valueColor: const AlwaysStoppedAnimation<Color>(
                        Color(0xFF4A9B9B)),
                  ),
                ],
              ),
            )
          : null,

      bottomNavigationBar: Container(
        color: const Color(0xFF4A9B9B),
        padding: const EdgeInsets.symmetric(vertical: 30),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            // Camera Switch Button
            IconButton(
              onPressed: _isRecording ? null : _switchCamera,
              icon: const Icon(Icons.flip_camera_ios,
                  color: Colors.white, size: 38),
            ),

            // Record / Stop Button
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
                  color:
                      _isRecording ? Colors.white : const Color(0xFF4A9B9B),
                ),
              ),
            ),

            // Gallery Button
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