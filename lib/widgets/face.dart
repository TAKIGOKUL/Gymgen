import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import '../theme/app_theme.dart';
import 'common.dart';

/// Checks a profile photo on the phone, with no upload: one real face, big
/// enough, eyes open, in usable light. A second shot with the head turned
/// shows it is a person in front of the camera and not a poster or screen.
class FaceCheck {
  /// Tests replace the camera with this.
  static Future<String?> Function()? fake;

  /// What is wrong with the photo, or null when it passes.
  static Future<String?> problem(String path, {required bool straight}) async {
    final bytes = await File(path).readAsBytes();
    final codec = await ui.instantiateImageCodec(bytes);
    final image = (await codec.getNextFrame()).image;
    final w = image.width, h = image.height;
    final data = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
    image.dispose();
    // Light: average brightness and spread over a sample of pixels.
    var sum = 0.0, sq = 0.0, n = 0;
    final step = (w * h / 4000).ceil().clamp(1, 1 << 20);
    for (var i = 0; i < w * h; i += step) {
      final o = i * 4;
      final y = 0.299 * data.getUint8(o) + 0.587 * data.getUint8(o + 1) + 0.114 * data.getUint8(o + 2);
      sum += y;
      sq += y * y;
      n++;
    }
    final mean = sum / n, spread = (sq / n - mean * mean).clamp(0, double.infinity);
    if (mean < 55) return 'Too dark. Face a window or a light';
    if (mean > 215) return 'Too bright. Move out of direct light';
    if (spread < 20 * 20) return 'The picture is flat. Try better light';

    final detector = FaceDetector(options: FaceDetectorOptions(enableClassification: true, performanceMode: FaceDetectorMode.accurate, minFaceSize: 0.15));
    try {
      final faces = await detector.processImage(InputImage.fromFilePath(path));
      if (faces.isEmpty) return 'No face found. Hold the phone at eye level';
      if (faces.length > 1) return 'Only you in the photo, please';
      final f = faces.first;
      final share = f.boundingBox.width * f.boundingBox.height / (w * h);
      if (share < 0.06) return 'Come closer so your face fills the circle';
      final eyes = [f.leftEyeOpenProbability, f.rightEyeOpenProbability].whereType<double>();
      if (straight && eyes.isNotEmpty && eyes.every((e) => e < 0.35)) return 'Keep your eyes open';
      final yaw = (f.headEulerAngleY ?? 0).abs();
      if (straight && yaw > 14) return 'Look straight at the camera';
      if (!straight && yaw < 18) return 'Turn your head a little more to the side';
      return null;
    } finally {
      await detector.close();
    }
  }
}

/// Opens the face photo steps and returns the saved photo, or null.
Future<String?> takeFacePhoto(BuildContext context) {
  if (FaceCheck.fake != null) return FaceCheck.fake!();
  return Navigator.of(context).push<String>(MaterialPageRoute(fullscreenDialog: true, builder: (_) => const _FacePage()));
}

class _FacePage extends StatefulWidget {
  const _FacePage();
  @override
  State<_FacePage> createState() => _FacePageState();
}

class _FacePageState extends State<_FacePage> {
  int _step = 0; // 0 look straight, 1 turn your head
  String? _front, _error;
  bool _busy = false;

  Future<void> _shoot() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    XFile? x;
    try {
      x = await ImagePicker().pickImage(
        source: ImageSource.camera,
        preferredCameraDevice: CameraDevice.front,
        maxWidth: 1080,
        maxHeight: 1080,
        imageQuality: 88,
      );
    } catch (_) {
      _error = 'Could not open the camera';
    }
    if (x == null) {
      if (mounted) setState(() => _busy = false);
      return;
    }
    String? why;
    try {
      why = await FaceCheck.problem(x.path, straight: _step == 0);
    } catch (_) {
      why = 'Could not check that photo. Try again';
    }
    if (!mounted) return;
    if (why != null) {
      setState(() {
        _busy = false;
        _error = why;
      });
      return;
    }
    if (_step == 0) {
      final dir = Directory('${(await getApplicationSupportDirectory()).path}/faces')..createSync(recursive: true);
      final keep = '${dir.path}/${DateTime.now().millisecondsSinceEpoch}.jpg';
      await File(x.path).copy(keep);
      setState(() {
        _front = keep;
        _step = 1;
        _busy = false;
      });
    } else {
      try {
        await File(x.path).delete();
      } catch (_) {}
      if (mounted) Navigator.pop(context, _front);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final turn = _step == 1;
    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(
        backgroundColor: c.bg,
        title: Text('Your photo', style: T.title(c.ink, size: 18)),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(),
              Center(
                child: AnimatedContainer(
                  duration: M.base,
                  width: 200,
                  height: 200,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: c.surface,
                    border: Border.all(color: _front != null ? c.good : c.line, width: 4),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: _front != null ? Image.file(File(_front!), fit: BoxFit.cover) : Icon(Icons.face_retouching_natural_rounded, size: 96, color: c.muted),
                ),
              ),
              const SizedBox(height: 28),
              Text(turn ? 'Now turn your head' : 'Look at the camera', textAlign: TextAlign.center, style: T.h2(c.ink, size: 24)),
              const SizedBox(height: 8),
              Text(
                turn
                    ? 'Take one more photo with your head turned a little to the side. This shows it is really you, not a picture.'
                    : 'Your face only, in good light. Your gym and trainer use it to know you at the desk.',
                textAlign: TextAlign.center,
                style: T.body(c.muted),
              ),
              const SizedBox(height: 16),
              AnimatedSwitcher(
                duration: M.base,
                child: _error == null
                    ? const SizedBox(height: 44)
                    : Container(
                        key: ValueKey(_error),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        decoration: sq(color: c.warm.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(R.m)),
                        child: Row(
                          children: [
                            Icon(Icons.error_outline_rounded, color: c.warm, size: 20),
                            const SizedBox(width: 10),
                            Expanded(child: Text(_error!, style: T.body(c.ink, size: 14))),
                          ],
                        ),
                      ),
              ),
              const Spacer(),
              Text('Step ${_step + 1} of 2', textAlign: TextAlign.center, style: T.label(c.muted)),
              const SizedBox(height: 12),
              AppButton(
                _busy ? 'Checking' : (turn ? 'Take the turned photo' : 'Take photo'),
                icon: Icons.photo_camera_front_outlined,
                lead: true,
                expand: true,
                onTap: _busy ? null : _shoot,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A round photo slot that runs the face check. Required to join.
class FacePhotoField extends StatelessWidget {
  final String? photo, error;
  final ValueChanged<String> onPhoto;
  const FacePhotoField({super.key, required this.photo, required this.onPhoto, this.error});
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final has = photo != null;
    return Semantics(
      button: true,
      label: has ? 'Your photo. Retake' : 'Add a photo of your face',
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(R.l),
        onTap: () async {
          final p = await takeFacePhoto(context);
          if (p != null) onPhoto(p);
        },
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: sq(
            color: c.card,
            borderRadius: BorderRadius.circular(R.l),
            border: Border.all(color: error != null ? c.warm : (has ? c.good : c.line), width: error != null ? 1.5 : 1),
          ),
          child: Row(
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(shape: BoxShape.circle, color: c.surface),
                clipBehavior: Clip.antiAlias,
                child: has
                    ? Image.file(File(photo!), fit: BoxFit.cover, errorBuilder: (_, _, _) => const SizedBox())
                    : Icon(Icons.add_a_photo_outlined, color: c.ink),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(has ? 'Face photo checked' : 'Your face photo', style: T.title(c.ink, size: 15)),
                    const SizedBox(height: 2),
                    Text(error ?? (has ? 'Tap to retake' : 'Required. Taken with the front camera'), style: T.body(error != null ? c.warm : c.muted, size: 13)),
                  ],
                ),
              ),
              Icon(has ? Icons.check_circle_rounded : Icons.chevron_right_rounded, color: has ? c.good : c.muted),
            ],
          ),
        ),
      ),
    );
  }
}
