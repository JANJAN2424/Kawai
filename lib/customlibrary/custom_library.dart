import 'dart:io';
import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:firebase_storage/firebase_storage.dart';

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

    // Use front camera + highest possible resolution
    _controller = CameraController(
      _cameras!.firstWhere(
        (camera) => camera.lensDirection == CameraLensDirection.front,
        orElse: () => _cameras![0],
      ),
      ResolutionPreset.max, // This gives the widest, most natural view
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
    if (_controller == null || !_controller!.value.isInitialized || _isRecording) return;
    await _controller!.startVideoRecording();
    setState(() => _isRecording = true);
  }

  Future<void> _stopRecording() async {
    if (!_isRecording) return;
    final file = await _controller!.stopVideoRecording();
    setState(() => _isRecording = false);
    _showSaveDialog(file.path);
  }

  Future<void> _uploadToFirebase(String path) async {
    setState(() => _isUploading = true);
    final file = File(path);
    final ref = FirebaseStorage.instance.ref().child(
        'custom_signs/${DateTime.now().millisecondsSinceEpoch}.mp4');
    final task = ref.putFile(file);

    task.snapshotEvents.listen((s) {
      setState(() => _uploadProgress = s.bytesTransferred / s.totalBytes);
    });

    await task;
    await file.delete();
    setState(() => _isUploading = false);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Uploaded successfully!'), backgroundColor: Colors.green),
    );
  }

  void _showSaveDialog(String path) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Save Sign?'),
        content: const Text('Save this video to your library?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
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
              _uploadToFirebase(path);
            },
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF4A9B9B)),
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Future<void> _switchCamera() async {
    if (_cameras!.length < 2) return;
    final newLens = _controller!.description.lensDirection == CameraLensDirection.front
        ? CameraLensDirection.back
        : CameraLensDirection.front;
    final newCam = _cameras!.firstWhere((c) => c.lensDirection == newLens);

    await _controller!.dispose();
    _controller = CameraController(newCam, ResolutionPreset.max, enableAudio: true);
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

      // PERFECT FULL WIDE NATURAL CAMERA — NO DARKNESS, NO ZOOM, NO CROP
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

      // Recording indicator
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: _isRecording
          ? Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.red.withOpacity(0.9),
                borderRadius: BorderRadius.circular(30),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.circle, color: Colors.white, size: 14),
                  SizedBox(width: 8),
                  Text('Recording', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                ],
              ),
            )
          : null,

      // Upload overlay
      bottomSheet: _isUploading
          ? Container(
              height: 120,
              color: Colors.black54,
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const CircularProgressIndicator(color: Colors.white),
                    const SizedBox(height: 16),
                    Text(
                      'Uploading ${(_uploadProgress * 100).toStringAsFixed(0)}%',
                      style: const TextStyle(color: Colors.white, fontSize: 18),
                    ),
                  ],
                ),
              ),
            )
          : null,

      // Bottom controls
      bottomNavigationBar: Container(
        color: const Color(0xFF4A9B9B),
        padding: const EdgeInsets.symmetric(vertical: 30),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            IconButton(
              onPressed: _isRecording ? null : _switchCamera,
              icon: const Icon(Icons.flip_camera_ios, color: Colors.white, size: 38),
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
                  color: _isRecording ? Colors.white : const Color(0xFF4A9B9B),
                ),
              ),
            ),
            const SizedBox(width: 38),
          ],
        ),
      ),
    );
  }
}