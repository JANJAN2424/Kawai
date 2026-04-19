import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:kamai/services/reels_moderation_service.dart';
import 'package:kamai/services/video_caption_utils.dart';
import 'package:kamai/theme/kawai_theme.dart';
import 'video_gallery_screen.dart';

enum _SaveSignDialogAction { discard, save }

class CustomLibraryScreen extends StatefulWidget {
  const CustomLibraryScreen({super.key});

  @override
  State<CustomLibraryScreen> createState() => _CustomLibraryScreenState();
}

class _CustomLibraryScreenState extends State<CustomLibraryScreen> {
  // Record with a lighter profile so the uploaded file is already compressed.
  static const ResolutionPreset _recordingResolution = ResolutionPreset.medium;
  static const int _recordingFps = 24;
  static const int _recordingVideoBitrate = 1000000;
  static const int _recordingAudioBitrate = 48000;
  CameraController? _controller;
  List<CameraDescription>? _cameras;
  bool _isRecording = false;
  bool _isUploading = false;
  double _uploadProgress = 0.0;

  static const int _maxSeconds = 10;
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

  Future<void> _waitForUiToSettle() {
    final completer = Completer<void>();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!completer.isCompleted) {
          completer.complete();
        }
      });
    });
    return completer.future;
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

    await _showSaveDialog(file.path);
  }

  Future<void> _showSaveDialog(String path) async {
    final TextEditingController nameController = TextEditingController();
    String submittedCaption = '';

    final action = await showDialog<_SaveSignDialogAction>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: KawAIColors.cream,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text(
          'Save Sign',
          style: TextStyle(
            color: KawAIColors.deepTeal,
            fontWeight: FontWeight.w800,
          ),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Write a caption for your sign:',
                style: TextStyle(color: KawAIColors.ink),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: nameController,
                autofocus: true,
                keyboardType: TextInputType.multiline,
                decoration: InputDecoration(
                  hintText: 'e.g. Hello there! :) Can you help me?',
                  hintStyle: const TextStyle(color: KawAIColors.mutedInk),
                  helperText:
                      'Long captions, emoji, and special characters are supported.',
                  filled: true,
                  fillColor: Colors.white.withOpacity(0.86),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide: BorderSide(
                      color: KawAIColors.deepTeal.withOpacity(0.12),
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide: BorderSide(
                      color: KawAIColors.deepTeal.withOpacity(0.12),
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide: const BorderSide(
                      color: KawAIColors.gold,
                      width: 2,
                    ),
                  ),
                  prefixIcon: const Icon(
                    Icons.edit_rounded,
                    color: KawAIColors.deepTeal,
                  ),
                ),
                maxLength: VideoCaptionUtils.maxCaptionLength,
                minLines: 2,
                maxLines: 4,
                textCapitalization: TextCapitalization.sentences,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            style: TextButton.styleFrom(foregroundColor: KawAIColors.deepTeal),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () =>
                Navigator.of(dialogContext).pop(_SaveSignDialogAction.discard),
            style: TextButton.styleFrom(foregroundColor: Colors.red.shade700),
            child: const Text('Discard'),
          ),
          ElevatedButton(
            onPressed: () {
              submittedCaption = VideoCaptionUtils.sanitizeInput(
                nameController.text,
              );
              Navigator.of(dialogContext).pop(_SaveSignDialogAction.save);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: KawAIColors.deepTeal,
              foregroundColor: Colors.white,
            ),
            child: const Text('Save'),
          ),
        ],
      ),
    );

    await _waitForUiToSettle();
    nameController.dispose();

    if (action == _SaveSignDialogAction.discard) {
      try {
        await File(path).delete();
      } catch (_) {}
      return;
    }

    if (action == _SaveSignDialogAction.save) {
      if (!mounted) {
        return;
      }
      await _uploadToFirebase(path, submittedCaption);
    }
  }

  // Uploads the recorded video to Firebase Storage under Recorded/[uid]/.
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

      final fileName = VideoCaptionUtils.buildStorageFileName();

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
            VideoCaptionUtils.captionMetadataKey: videoName,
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
      final localFile = File(path);
      var moderationMetadataSynced = true;
      ReelModerationReviewResult? reviewResult;
      try {
        await ReelsModerationService.registerUploadedReel(
          ownerUid: user.uid,
          fileName: fileName,
          videoName: videoName,
        );
        reviewResult = await ReelsModerationService.reviewUploadedVideo(
          file: localFile,
          ownerUid: user.uid,
          fileName: fileName,
          videoName: videoName,
        );
      } catch (error) {
        moderationMetadataSynced = false;
        debugPrint('Reel moderation registration failed: $error');
      }

      await localFile.delete();

      if (!mounted) {
        return;
      }
      setState(() {
        _isUploading = false;
        _uploadProgress = 1.0;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            moderationMetadataSynced
                ? (reviewResult?.feedbackMessage ??
                      '"$videoName" saved. Reels safety checks remain active.')
                : '"$videoName" saved, but moderation metadata did not sync yet.',
          ),
          backgroundColor: KawAIColors.jade,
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
              secondsLeft <= 2 ? Colors.red : KawAIColors.gold,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: secondsLeft <= 2
                  ? Colors.red.withOpacity(0.85)
                  : KawAIColors.deepTeal.withOpacity(0.82),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: KawAIColors.softGold.withOpacity(0.55)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.circle,
                  color: secondsLeft <= 2 ? Colors.red : KawAIColors.gold,
                  size: 10,
                ),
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
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    if (_controller == null || !_controller!.value.isInitialized) {
      return Scaffold(
        backgroundColor: KawAIColors.mist,
        appBar: AppBar(
          title: const Text(
            'My Custom Sign Library',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          backgroundColor: KawAIColors.deepTeal,
          foregroundColor: Colors.white,
        ),
        body: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [KawAIColors.mist, KawAIColors.cream],
            ),
          ),
          child: const Center(
            child: CircularProgressIndicator(color: KawAIColors.deepTeal),
          ),
        ),
      );
    }

    final int secondsLeft = _maxSeconds - _secondsElapsed;
    final double timerProgress = _secondsElapsed / _maxSeconds;

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text(
          'My Custom Sign Library',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        backgroundColor: KawAIColors.deepTeal,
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
          IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    KawAIColors.deepTeal.withOpacity(0.38),
                    Colors.transparent,
                    Colors.transparent,
                    KawAIColors.deepTeal.withOpacity(0.78),
                  ],
                  stops: const [0.0, 0.16, 0.56, 1.0],
                ),
              ),
              child: const SizedBox.expand(),
            ),
          ),
          if (_isRecording) _buildTimerBar(secondsLeft, timerProgress),
        ],
      ),
      bottomSheet: _isUploading
          ? Container(
              height: 120,
              decoration: BoxDecoration(
                gradient: KawAIGradients.hero,
                border: Border(
                  top: BorderSide(
                    color: KawAIColors.softGold.withOpacity(0.34),
                  ),
                ),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'Uploading... ${(_uploadProgress * 100).toStringAsFixed(0)}%',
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
                      KawAIColors.gold,
                    ),
                  ),
                ],
              ),
            )
          : null,
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          gradient: KawAIGradients.hero,
          border: Border(
            top: BorderSide(color: KawAIColors.softGold.withOpacity(0.34)),
          ),
          boxShadow: KawAIShadows.soft,
        ),
        padding: EdgeInsets.fromLTRB(0, 30, 0, 30 + bottomInset),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            IconButton(
              onPressed: _isRecording ? null : _switchCamera,
              icon: const Icon(
                Icons.flip_camera_ios,
                color: KawAIColors.softGold,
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
                  color: _isRecording ? Colors.red : KawAIColors.cream,
                  border: Border.all(
                    color: _isRecording ? Colors.white : KawAIColors.softGold,
                    width: 6,
                  ),
                  boxShadow: KawAIShadows.soft,
                ),
                child: Icon(
                  _isRecording ? Icons.stop : Icons.videocam,
                  size: 46,
                  color: _isRecording ? Colors.white : KawAIColors.deepTeal,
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
                  color: KawAIColors.softGold.withOpacity(0.92),
                  border: Border.all(color: KawAIColors.cream, width: 3),
                  boxShadow: KawAIShadows.soft,
                ),
                child: const Icon(
                  Icons.video_library,
                  size: 28,
                  color: KawAIColors.deepTeal,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
