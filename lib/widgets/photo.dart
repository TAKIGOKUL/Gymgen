import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import '../theme/app_theme.dart';
import 'common.dart';

/// Asks for camera or gallery, keeps a private copy in [folder] and returns
/// its path, or null if nothing was picked.
Future<String?> pickPhoto(BuildContext context, String folder) async {
  final source = await sheet<ImageSource>(
    context,
    'Add a photo',
    (ctx) => Column(
      children: [
        Line(lead: IconTile(Icons.photo_camera_outlined), title: 'Take a photo', onTap: () => Navigator.pop(ctx, ImageSource.camera)),
        Line(lead: IconTile(Icons.photo_library_outlined), title: 'Choose from gallery', onTap: () => Navigator.pop(ctx, ImageSource.gallery), last: true),
      ],
    ),
  );
  if (source == null) return null;
  XFile? picked;
  try {
    picked = await ImagePicker().pickImage(source: source, maxWidth: 2000, maxHeight: 2000, imageQuality: 85);
  } catch (_) {
    return null;
  }
  if (picked == null) return null;
  // The picker's file lives in a cache that can be cleared, so keep a copy.
  final dir = Directory('${(await getApplicationSupportDirectory()).path}/$folder')..createSync(recursive: true);
  final path = '${dir.path}/${DateTime.now().millisecondsSinceEpoch}.jpg';
  await File(picked.path).copy(path);
  return path;
}

/// A photo on this phone, or a quiet placeholder when the file is gone.
class LocalPhoto extends StatelessWidget {
  final String path;
  final BoxFit fit;
  const LocalPhoto(this.path, {super.key, this.fit = BoxFit.cover});
  @override
  Widget build(BuildContext context) => Image.file(
    File(path),
    fit: fit,
    gaplessPlayback: true,
    errorBuilder: (_, _, _) => ColoredBox(
      color: context.c.surface,
      child: Center(child: Icon(Icons.image_not_supported_outlined, color: context.c.muted)),
    ),
  );
}

/// A preview that opens the photo full screen when tapped.
class PhotoPreview extends StatelessWidget {
  final String path;
  final double ratio;
  final String? title;
  const PhotoPreview(this.path, {super.key, this.ratio = 16 / 9, this.title});
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'Photo. Open full size',
    child: GestureDetector(
      onTap: () => openPhoto(context, path, title: title),
      child: ClipRSuperellipse(
        borderRadius: BorderRadius.circular(R.s),
        child: AspectRatio(
          aspectRatio: ratio,
          child: Hero(tag: path, child: LocalPhoto(path)),
        ),
      ),
    ),
  );
}

void openPhoto(BuildContext context, String path, {String? title}) => Navigator.of(context).push(
  PageRouteBuilder(
    opaque: false,
    barrierColor: Colors.transparent,
    transitionDuration: const Duration(milliseconds: 260),
    reverseTransitionDuration: const Duration(milliseconds: 200),
    pageBuilder: (_, _, _) => _FullPhoto(path, title: title),
    transitionsBuilder: (_, a, _, child) {
      final t = CurvedAnimation(parent: a, curve: Curves.easeOutCubic);
      return FadeTransition(
        opacity: t,
        child: ScaleTransition(scale: Tween(begin: 0.94, end: 1.0).animate(t), child: child),
      );
    },
  ),
);

/// The photo fills the screen, centred, letterboxed if needed. Pinch or
/// double-tap to zoom, swipe down to close.
class _FullPhoto extends StatefulWidget {
  final String path;
  final String? title;
  const _FullPhoto(this.path, {this.title});
  @override
  State<_FullPhoto> createState() => _FullPhotoState();
}

class _FullPhotoState extends State<_FullPhoto> with SingleTickerProviderStateMixin {
  final _zoom = TransformationController();
  late final AnimationController _back = AnimationController(vsync: this, duration: const Duration(milliseconds: 220))
    ..addListener(() => setState(() => _dy = _from * (1 - Curves.easeOut.transform(_back.value))));
  double _dy = 0, _from = 0;
  Offset _tap = Offset.zero;

  bool get _zoomed => _zoom.value.getMaxScaleOnAxis() > 1.01;

  @override
  void dispose() {
    _zoom.dispose();
    _back.dispose();
    super.dispose();
  }

  void _toggleZoom() {
    if (_zoomed) {
      _zoom.value = Matrix4.identity();
    } else {
      const k = 2.5;
      _zoom.value = Matrix4.identity()
        ..translateByDouble(-_tap.dx * (k - 1), -_tap.dy * (k - 1), 0, 1)
        ..scaleByDouble(k, k, 1, 1);
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final fade = (1 - _dy.abs() / 400).clamp(0.0, 1.0);
    return Scaffold(
      backgroundColor: Colors.black.withValues(alpha: fade),
      body: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              onDoubleTapDown: (d) => _tap = d.localPosition,
              onDoubleTap: _toggleZoom,
              onVerticalDragUpdate: _zoomed ? null : (d) => setState(() => _dy += d.delta.dy),
              onVerticalDragEnd: _zoomed
                  ? null
                  : (d) {
                      if (_dy.abs() > 120 || (d.primaryVelocity ?? 0).abs() > 900) {
                        Navigator.pop(context);
                      } else {
                        _from = _dy;
                        _back.forward(from: 0);
                      }
                    },
              child: Transform.translate(
                offset: Offset(0, _dy),
                child: Transform.scale(
                  scale: 1 - (_dy.abs() / 2000).clamp(0.0, 0.15),
                  child: InteractiveViewer(
                    transformationController: _zoom,
                    minScale: 1,
                    maxScale: 5,
                    onInteractionEnd: (_) => setState(() {}),
                    // Fit inside the screen whatever the photo's own size.
                    child: SizedBox.expand(child: LocalPhoto(widget.path, fit: BoxFit.contain)),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            child: Opacity(
              opacity: fade,
              child: DecoratedBox(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x99000000), Color(0x00000000)]),
                ),
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(8, 4, 16, 16),
                    child: Row(
                      children: [
                        IconButton(
                          tooltip: 'Close',
                          onPressed: () => Navigator.pop(context),
                          icon: const Icon(Icons.close_rounded, color: Colors.white, size: 26),
                        ),
                        if (widget.title != null) ...[
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(widget.title!, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.title(Colors.white, size: 16)),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
