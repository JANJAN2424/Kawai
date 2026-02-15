import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:http/http.dart' as http;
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

  final String cloudName = "duuc0qune";
  final String uploadPreset = "RecordedVideos";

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

  Future<void> _uploadToCloudinary(String path) async {
    setState(() {
      _isUploading = true;
      _uploadProgress = 0.0;
    });

    final uri = Uri.parse(
        "https://api.cloudinary.com/v1_1/$cloudName/video/upload");

    final request = http.MultipartRequest("POST", uri);

    request.fields['upload_preset'] = uploadPreset;
    request.fields['folder'] = 'Recorded';  // ✅ FIXED - matches your folder
    
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    request.fields['public_id'] = 'sign_$timestamp';

    request.files.add(
      await http.MultipartFile.fromPath('file', path),
    );

    try {
      final response = await request.send();

      if (response.statusCode == 200) {
        final responseData = await response.stream.bytesToString();
        final jsonData = jsonDecode(responseData);

        final videoUrl = jsonData['secure_url'];
        final publicId = jsonData['public_id'];

        await File(path).delete();

        setState(() {
          _isUploading = false;
          _uploadProgress = 1.0;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Video saved successfully!'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 2),
          ),
        );
      } else {
        final errorBody = await response.stream.bytesToString();
        print('Upload error (${response.statusCode}): $errorBody');
        
        setState(() => _isUploading = false);

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Upload failed: ${response.statusCode}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      print('Upload exception: $e');
      setState(() => _isUploading = false);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Upload failed: $e'),
          backgroundColor: Colors.red,
        ),
      );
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
              child: const Text('Cancel')),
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
              _uploadToCloudinary(path);
            },
            style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF4A9B9B)),
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Future<void> _switchCamera() async {
    if (_cameras!.length < 2) return;

    final newLens =
        _controller!.description.lensDirection ==
                CameraLensDirection.front
            ? CameraLensDirection.back
            : CameraLensDirection.front;

    final newCam =
        _cameras!.firstWhere((c) => c.lensDirection == newLens);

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
      floatingActionButtonLocation:
          FloatingActionButtonLocation.centerFloat,
      floatingActionButton: _isRecording
          ? Container(
              padding: const EdgeInsets.symmetric(
                  horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.red.withOpacity(0.9),
                borderRadius: BorderRadius.circular(30),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.circle,
                      color: Colors.white, size: 14),
                  SizedBox(width: 8),
                  Text(
                    'Recording',
                    style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 16),
                  ),
                ],
              ),
            )
          : null,
      bottomSheet: _isUploading
          ? Container(
              height: 120,
              color: Colors.black54,
              child: const Center(
                child: CircularProgressIndicator(
                  color: Colors.white,
                ),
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
            
            // Record/Stop Button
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
                  color: _isRecording
                      ? Colors.white
                      : const Color(0xFF4A9B9B),
                ),
              ),
            ),
            
            // Gallery Button - Navigate to Gallery Screen
            GestureDetector(
              onTap: _isRecording ? null : () {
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