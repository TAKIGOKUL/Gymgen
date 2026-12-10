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
  const PhotoPreview(this.path, {super.key, this.ratio = 16 / 9});
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'Photo. Open full size',
    child: GestureDetector(
      onTap: () => openPhoto(context, path),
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

void openPhoto(BuildContext context, String path) => Navigator.of(context).push(
  PageRouteBuilder(
    opaque: false,
    barrierColor: Colors.black,
    pageBuilder: (_, _, _) => _FullPhoto(path),
    transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
  ),
);

class _FullPhoto extends StatelessWidget {
  final String path;
  const _FullPhoto(this.path);
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    body: Stack(
      children: [
        Positioned.fill(
          child: InteractiveViewer(
            maxScale: 5,
            child: Center(
              child: Hero(
                tag: path,
                child: LocalPhoto(path, fit: BoxFit.contain),
              ),
            ),
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: IconButton(
              tooltip: 'Close',
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.close_rounded, color: Colors.white, size: 28),
            ),
          ),
        ),
      ],
    ),
  );
}
