import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import '../data/onboarding_fields.dart';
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

/// Captures a photo or picks an image/document for verification, returning either
/// the saved local path or an inline error message for retry.
Future<({String? path, String? error})> pickProofMedia(
  ImageSource source, {
  String folder = 'gym_proof',
  Future<XFile?> Function(ImageSource)? picker,
}) async {
  XFile? picked;
  try {
    picked = await (picker != null
        ? picker(source)
        : ImagePicker().pickImage(source: source, maxWidth: 2000, maxHeight: 2000, imageQuality: 85));
  } catch (_) {
    return (
      path: null,
      error: source == ImageSource.camera
          ? 'Could not open camera. Check permissions and retry.'
          : 'Could not read the selected file. Please retry.',
    );
  }
  if (picked == null) return (path: null, error: null);
  try {
    final dir = Directory('${(await getApplicationSupportDirectory()).path}/$folder')..createSync(recursive: true);
    final orig = picked.name.isNotEmpty ? picked.name : picked.path.split('/').last;
    final ext = orig.contains('.') ? '.${orig.split('.').last}' : '.jpg';
    final path = '${dir.path}/proof_${DateTime.now().millisecondsSinceEpoch}$ext';
    await File(picked.path).copy(path);
    return (path: path, error: null);
  } catch (_) {
    return (path: null, error: 'Upload preparation failed. Tap Retry to try again.');
  }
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

/// A feed photo shown whole, like Instagram: full width at its own shape,
/// only trimmed past 4:5 portrait. Tap for full size.
class FeedPhoto extends StatelessWidget {
  final String path;
  final String? title;
  const FeedPhoto(this.path, {super.key, this.title});
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'Photo. Open full size',
    child: GestureDetector(
      onTap: () => openPhoto(context, path, title: title),
      // Fixed 3:4 frame; the photo fills its height and is centred, never stretched to width.
      child: AspectRatio(
        aspectRatio: 3 / 4,
        child: ColoredBox(
          color: G.abyss,
          child: ClipRect(
            child: Hero(
              tag: path,
              child: Image.file(
                File(path),
                fit: BoxFit.fitHeight,
                height: double.infinity,
                gaplessPlayback: true,
                errorBuilder: (_, _, _) => Center(child: Icon(Icons.image_not_supported_outlined, color: context.c.muted)),
              ),
            ),
          ),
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

class _FullPhotoState extends State<_FullPhoto> with TickerProviderStateMixin {
  final _zoom = TransformationController();
  late final AnimationController _back = AnimationController(vsync: this, duration: const Duration(milliseconds: 220))
    ..addListener(() => setState(() => _dy = _from * (1 - Curves.easeOut.transform(_back.value))));
  double _dy = 0, _from = 0;
  Offset _tap = Offset.zero;

  /// The viewer closes itself after a minute; the ring round the close button drains with it.
  late final AnimationController _life = AnimationController(vsync: this, duration: const Duration(minutes: 1))
    ..addStatusListener((st) {
      if (st == AnimationStatus.completed && mounted) Navigator.maybePop(context);
    })
    ..forward();

  bool get _zoomed => _zoom.value.getMaxScaleOnAxis() > 1.01;

  @override
  void dispose() {
    _zoom.dispose();
    _back.dispose();
    _life.dispose();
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
                        SizedBox(
                          width: 48,
                          height: 48,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              AnimatedBuilder(
                                animation: _life,
                                builder: (_, _) => SizedBox(
                                  width: 38,
                                  height: 38,
                                  child: CircularProgressIndicator(
                                    value: 1 - _life.value,
                                    strokeWidth: 2.5,
                                    color: Colors.white,
                                    backgroundColor: Colors.white24,
                                  ),
                                ),
                              ),
                              IconButton(
                                tooltip: 'Close',
                                onPressed: () => Navigator.pop(context),
                                icon: const Icon(Icons.close_rounded, color: Colors.white, size: 22),
                              ),
                            ],
                          ),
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

/// Camera + file picker upload slot for gym ownership proof, with thumbnail/filename
/// preview, replace/remove actions, inline retry on failure, and clear expectations.
class ProofUploadCard extends StatefulWidget {
  final String proofKind;
  final String proofPath;
  final ValueChanged<String> onKindChanged;
  final ValueChanged<String> onPathChanged;
  final Future<({String? path, String? error})> Function(ImageSource source)? onPick;

  const ProofUploadCard({
    super.key,
    required this.proofKind,
    required this.proofPath,
    required this.onKindChanged,
    required this.onPathChanged,
    this.onPick,
  });

  @override
  State<ProofUploadCard> createState() => _ProofUploadCardState();
}

class _ProofUploadCardState extends State<ProofUploadCard> {
  String? _error;
  ImageSource? _lastSource;
  bool _busy = false;

  Future<void> _pick(ImageSource source) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
      _lastSource = source;
    });
    final res = await (widget.onPick != null ? widget.onPick!(source) : pickProofMedia(source));
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (res.error != null) {
        _error = res.error;
      } else if (res.path != null && res.path!.isNotEmpty) {
        widget.onPathChanged(res.path!);
      }
    });
  }

  Future<void> _chooseSource() async {
    final source = await sheet<ImageSource>(
      context,
      'Replace document',
      (ctx) => Column(
        children: [
          Line(lead: IconTile(Icons.photo_camera_outlined), title: 'Take photo', onTap: () => Navigator.pop(ctx, ImageSource.camera)),
          Line(lead: IconTile(Icons.upload_file_rounded), title: 'Choose image / PDF', onTap: () => Navigator.pop(ctx, ImageSource.gallery), last: true),
        ],
      ),
    );
    if (source != null) await _pick(source);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final path = widget.proofPath.trim();
    final fileName = path.isEmpty ? '' : path.split('/').last;
    final isPdf = fileName.toLowerCase().endsWith('.pdf');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Document type', style: T.label(c.muted)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final k in proofKinds) Choice(k, on: widget.proofKind == k, onTap: () => widget.onKindChanged(k)),
          ],
        ),
        const SizedBox(height: 14),
        if (path.isEmpty)
          Row(
            children: [
              Expanded(
                child: AppButton(
                  _busy ? 'Opening…' : 'Take photo',
                  kind: Btn.outline,
                  small: true,
                  icon: Icons.photo_camera_outlined,
                  onTap: () => _pick(ImageSource.camera),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: AppButton(
                  _busy ? 'Opening…' : 'Choose image / PDF',
                  kind: Btn.outline,
                  small: true,
                  icon: Icons.upload_file_rounded,
                  onTap: () => _pick(ImageSource.gallery),
                ),
              ),
            ],
          )
        else
          Panel(
            color: c.surface,
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(R.s),
                  child: SizedBox(
                    width: 56,
                    height: 56,
                    child: isPdf
                        ? ColoredBox(
                            color: c.goodBg,
                            child: Center(child: Icon(Icons.picture_as_pdf_rounded, color: c.good, size: 28)),
                          )
                        : LocalPhoto(path),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(fileName, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.title(c.ink, size: 14)),
                      const SizedBox(height: 2),
                      Text(
                        widget.proofKind.isEmpty ? 'Document ready' : '${widget.proofKind} · Ready',
                        style: T.body(c.good, size: 12),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Replace',
                  icon: Icon(Icons.refresh_rounded, color: c.ink),
                  onPressed: _chooseSource,
                ),
                IconButton(
                  tooltip: 'Remove',
                  icon: Icon(Icons.delete_outline_rounded, color: c.bad),
                  onPressed: () {
                    setState(() => _error = null);
                    widget.onPathChanged('');
                  },
                ),
              ],
            ),
          ),
        if (_error != null) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: sq(color: c.badBg, borderRadius: BorderRadius.circular(R.m)),
            child: Row(
              children: [
                Icon(Icons.error_outline_rounded, color: c.bad, size: 18),
                const SizedBox(width: 8),
                Expanded(child: Text(_error!, style: T.body(c.bad, size: 12))),
                const SizedBox(width: 8),
                TextButton(
                  onPressed: () => _pick(_lastSource ?? ImageSource.gallery),
                  child: Text('Retry', style: T.title(c.bad, size: 12)),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        Panel(
          color: c.surface,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Verification details', style: T.title(c.ink, size: 13)),
              const SizedBox(height: 4),
              Text(
                'Accepted: GST / shop license, rent agreement, utility bill matching gym address, or gym storefront photo.',
                style: T.body(c.muted, size: 12),
              ),
              const SizedBox(height: 4),
              Text('Turnaround: Usually reviewed within 24–48 hours.', style: T.body(c.muted, size: 12)),
              const SizedBox(height: 4),
              Text('Privacy: Documents are used solely for verification and are not shown to members.', style: T.body(c.muted, size: 12)),
            ],
          ),
        ),
      ],
    );
  }
}
