import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

import 'adaptive_image_preview.dart';

/// A clean, self-contained image field with:
/// - Smart aspect-preserving display (`BoxFit.contain` by default) so very
///   tall or very wide images fit neatly without awkward cropping.
/// - Compact floating controls **inside** the image box (no extra button row
///   underneath) for Preview, Crop & adjust, Replace, and Remove.
class ManagedImageBox extends StatelessWidget {
  const ManagedImageBox({
    super.key,
    required this.pickedImage,
    required this.imageUrl,
    required this.busy,
    required this.onPick,
    required this.onPreview,
    required this.onEdit,
    required this.onDelete,
    this.width,
    this.height = 220,
    this.borderRadius = 20,
    this.isCircle = false,
    this.fit = BoxFit.contain,
    this.emptyLabel = 'Upload image',
    this.emptyIcon = Icons.add_photo_alternate_outlined,
    this.showLabels = true,
  });

  final XFile? pickedImage;
  final String imageUrl;
  final bool busy;
  final VoidCallback onPick;
  final VoidCallback onPreview;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final double? width;
  final double height;
  final double borderRadius;
  final bool isCircle;
  final BoxFit fit;
  final String emptyLabel;
  final IconData emptyIcon;
  final bool showLabels;

  bool get _hasImage => pickedImage != null || imageUrl.trim().isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bgColor = scheme.surfaceContainerHighest.withValues(alpha: 0.34);

    if (isCircle) {
      final size = width ?? height;
      return SizedBox(
        width: size + 56,
        height: size + 16,
        child: Stack(
          alignment: Alignment.topCenter,
          clipBehavior: Clip.none,
          children: [
            GestureDetector(
              onTap: busy ? null : (_hasImage ? onPreview : onPick),
              child: Container(
                width: size,
                height: size,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: bgColor,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: _hasImage
                        ? scheme.outlineVariant
                        : scheme.primary.withValues(alpha: 0.35),
                    width: 1.4,
                  ),
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Padding(
                      padding: EdgeInsets.all(_hasImage ? 6 : 0),
                      child: AdaptiveImagePreview(
                        pickedImage: pickedImage,
                        imageUrl: imageUrl,
                        fit: fit,
                        width: size,
                        height: size,
                        placeholder: _EmptyImageContent(
                          icon: emptyIcon,
                          label: emptyLabel,
                          compact: true,
                        ),
                      ),
                    ),
                    if (busy) _LoadingOverlay(isCircle: true),
                  ],
                ),
              ),
            ),
            if (!_hasImage && !busy)
              Positioned(
                bottom: 14,
                right: 28,
                child: _CircleBadgeButton(
                  icon: Icons.add_rounded,
                  tooltip: emptyLabel,
                  backgroundColor: scheme.primary,
                  iconColor: scheme.onPrimary,
                  onTap: onPick,
                ),
              ),
            if (_hasImage && !busy) ...[
              Positioned(
                top: 2,
                right: 26,
                child: _CircleBadgeButton(
                  icon: Icons.delete_outline_rounded,
                  tooltip: 'Remove image',
                  backgroundColor: Colors.black.withValues(alpha: 0.68),
                  iconColor: Colors.redAccent.shade100,
                  size: 30,
                  iconSize: 16,
                  onTap: onDelete,
                ),
              ),
              Positioned(
                bottom: 0,
                child: _FloatingOverlayPill(
                  showLabels: false,
                  onPreview: onPreview,
                  onEdit: onEdit,
                  onReplace: onPick,
                ),
              ),
            ],
          ],
        ),
      );
    }

    return SizedBox(
      width: width ?? double.infinity,
      height: height,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: busy ? null : (_hasImage ? onPreview : onPick),
          borderRadius: BorderRadius.circular(borderRadius),
          child: Ink(
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(borderRadius),
              border: Border.all(
                color: _hasImage
                    ? scheme.outlineVariant
                    : scheme.primary.withValues(alpha: 0.30),
                width: 1.2,
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(borderRadius - 1),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Padding(
                    padding: EdgeInsets.all(_hasImage ? 10 : 12),
                    child: AdaptiveImagePreview(
                      pickedImage: pickedImage,
                      imageUrl: imageUrl,
                      fit: fit,
                      placeholder: _EmptyImageContent(
                        icon: emptyIcon,
                        label: emptyLabel,
                        compact: height < 140,
                      ),
                    ),
                  ),
                  if (_hasImage && !busy) ...[
                    // Subtle bottom scrim so overlay pill always reads crisply.
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      height: 62,
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.transparent,
                                Colors.black.withValues(alpha: 0.28),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    // Top-right Remove button inside image frame.
                    Positioned(
                      top: 8,
                      right: 8,
                      child: _CircleBadgeButton(
                        icon: Icons.delete_outline_rounded,
                        tooltip: 'Remove image',
                        backgroundColor: Colors.black.withValues(alpha: 0.64),
                        iconColor: Colors.white,
                        hoverError: true,
                        size: 32,
                        iconSize: 17,
                        onTap: onDelete,
                      ),
                    ),
                    // Bottom-center floating pill for Preview / Crop / Replace.
                    Positioned(
                      left: 10,
                      right: 10,
                      bottom: 10,
                      child: Center(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: _FloatingOverlayPill(
                            showLabels: showLabels && height >= 165,
                            onPreview: onPreview,
                            onEdit: onEdit,
                            onReplace: onPick,
                          ),
                        ),
                      ),
                    ),
                  ],
                  if (busy) const _LoadingOverlay(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyImageContent extends StatelessWidget {
  const _EmptyImageContent({
    required this.icon,
    required this.label,
    this.compact = false,
  });

  final IconData icon;
  final String label;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: compact ? 42 : 52,
            height: compact ? 42 : 52,
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: scheme.primary, size: compact ? 22 : 26),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: scheme.onSurface.withValues(alpha: 0.72),
                  fontWeight: FontWeight.w600,
                ),
          ),
        ],
      ),
    );
  }
}

class _LoadingOverlay extends StatelessWidget {
  const _LoadingOverlay({this.isCircle = false});

  final bool isCircle;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.35),
        shape: isCircle ? BoxShape.circle : BoxShape.rectangle,
      ),
      child: const Center(
        child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
      ),
    );
  }
}

class _CircleBadgeButton extends StatelessWidget {
  const _CircleBadgeButton({
    required this.icon,
    required this.tooltip,
    required this.backgroundColor,
    required this.iconColor,
    required this.onTap,
    this.size = 34,
    this.iconSize = 18,
    this.hoverError = false,
  });

  final IconData icon;
  final String tooltip;
  final Color backgroundColor;
  final Color iconColor;
  final VoidCallback onTap;
  final double size;
  final double iconSize;
  final bool hoverError;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: backgroundColor,
        shape: const CircleBorder(),
        elevation: 2,
        shadowColor: Colors.black38,
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: size,
            height: size,
            child: Icon(
              icon,
              size: iconSize,
              color: hoverError ? Colors.redAccent.shade100 : iconColor,
            ),
          ),
        ),
      ),
    );
  }
}

class _FloatingOverlayPill extends StatelessWidget {
  const _FloatingOverlayPill({
    required this.showLabels,
    required this.onPreview,
    required this.onEdit,
    required this.onReplace,
  });

  final bool showLabels;
  final VoidCallback onPreview;
  final VoidCallback onEdit;
  final VoidCallback onReplace;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withValues(alpha: 0.68),
      borderRadius: BorderRadius.circular(999),
      elevation: 3,
      shadowColor: Colors.black45,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _PillActionButton(
              icon: Icons.visibility_outlined,
              label: 'Preview',
              showLabel: showLabels,
              onTap: onPreview,
            ),
            _PillDivider(),
            _PillActionButton(
              icon: Icons.tune_rounded,
              label: 'Crop',
              showLabel: showLabels,
              onTap: onEdit,
            ),
            _PillDivider(),
            _PillActionButton(
              icon: Icons.swap_horiz_rounded,
              label: 'Replace',
              showLabel: showLabels,
              onTap: onReplace,
            ),
          ],
        ),
      ),
    );
  }
}

class _PillDivider extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 16,
      color: Colors.white.withValues(alpha: 0.22),
    );
  }
}

class _PillActionButton extends StatelessWidget {
  const _PillActionButton({
    required this.icon,
    required this.label,
    required this.showLabel,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool showLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: showLabel ? 11 : 10,
            vertical: 7,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: Colors.white),
              if (showLabel) ...[
                const SizedBox(width: 5),
                Text(
                  label,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Compact action controls (Preview, Crop/Adjust, Replace, Delete) displayed
/// alongside an uploaded or picked image field.
class ImageActionBar extends StatelessWidget {
  const ImageActionBar({
    super.key,
    required this.hasImage,
    required this.busy,
    required this.onPick,
    this.onPreview,
    this.onEdit,
    this.onDelete,
    this.addLabel = 'Choose image',
    this.replaceLabel = 'Replace',
  });

  final bool hasImage;
  final bool busy;
  final VoidCallback onPick;
  final VoidCallback? onPreview;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final String addLabel;
  final String replaceLabel;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (!hasImage) {
      return Center(
        child: TextButton.icon(
          onPressed: busy ? null : onPick,
          icon: const Icon(Icons.add_photo_alternate_outlined, size: 18),
          label: Text(addLabel),
        ),
      );
    }

    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 6,
      runSpacing: 6,
      children: [
        if (onPreview != null)
          _ImageActionChip(
            icon: Icons.visibility_outlined,
            label: 'Preview',
            color: scheme.onSurface,
            onPressed: busy ? null : onPreview,
          ),
        if (onEdit != null)
          _ImageActionChip(
            icon: Icons.tune_rounded,
            label: 'Crop & adjust',
            color: scheme.primary,
            onPressed: busy ? null : onEdit,
          ),
        _ImageActionChip(
          icon: Icons.swap_horiz_rounded,
          label: replaceLabel,
          color: scheme.onSurface,
          onPressed: busy ? null : onPick,
        ),
        if (onDelete != null)
          _ImageActionChip(
            icon: Icons.delete_outline_rounded,
            label: 'Remove',
            color: scheme.error,
            onPressed: busy ? null : onDelete,
          ),
      ],
    );
  }
}

class _ImageActionChip extends StatelessWidget {
  const _ImageActionChip({
    required this.icon,
    required this.label,
    required this.color,
    this.onPressed,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return OutlinedButton.icon(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: color,
        side: BorderSide(
          color: color == scheme.error
              ? scheme.error.withValues(alpha: 0.4)
              : scheme.outlineVariant,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        minimumSize: const Size(0, 34),
        visualDensity: VisualDensity.compact,
        textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
      ),
      icon: Icon(icon, size: 16),
      label: Text(label),
    );
  }
}

/// Opens a full-screen zoomable preview of a picked or network image with
/// quick Crop/Adjust, Replace, and Delete actions.
Future<void> showImagePreviewDialog(
  BuildContext context, {
  XFile? pickedImage,
  String imageUrl = '',
  String title = 'Image preview',
  VoidCallback? onEdit,
  VoidCallback? onReplace,
  VoidCallback? onDelete,
}) {
  return Navigator.of(context).push<void>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (routeContext) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
          title: Text(title),
        ),
        body: Center(
          child: InteractiveViewer(
            minScale: 0.5,
            maxScale: 4.0,
            child: AdaptiveImagePreview(
              pickedImage: pickedImage,
              imageUrl: imageUrl,
              fit: BoxFit.contain,
              placeholder: const Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.broken_image_outlined,
                      color: Colors.white54, size: 48),
                  SizedBox(height: 8),
                  Text('Could not load image',
                      style: TextStyle(color: Colors.white70)),
                ],
              ),
            ),
          ),
        ),
        bottomNavigationBar:
            (onEdit == null && onReplace == null && onDelete == null)
                ? null
                : SafeArea(
                    top: false,
                    child: Container(
                      color: Colors.black.withValues(alpha: 0.85),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      child: Wrap(
                        alignment: WrapAlignment.spaceEvenly,
                        spacing: 12,
                        runSpacing: 8,
                        children: [
                          if (onEdit != null)
                            TextButton.icon(
                              onPressed: () {
                                Navigator.of(routeContext).pop();
                                onEdit();
                              },
                              style: TextButton.styleFrom(
                                foregroundColor: Colors.white,
                              ),
                              icon: const Icon(Icons.tune_rounded, size: 20),
                              label: const Text('Crop & adjust'),
                            ),
                          if (onReplace != null)
                            TextButton.icon(
                              onPressed: () {
                                Navigator.of(routeContext).pop();
                                onReplace();
                              },
                              style: TextButton.styleFrom(
                                foregroundColor: Colors.white,
                              ),
                              icon: const Icon(Icons.swap_horiz_rounded,
                                  size: 20),
                              label: const Text('Replace'),
                            ),
                          if (onDelete != null)
                            TextButton.icon(
                              onPressed: () {
                                Navigator.of(routeContext).pop();
                                onDelete();
                              },
                              style: TextButton.styleFrom(
                                foregroundColor: Colors.redAccent,
                              ),
                              icon: const Icon(Icons.delete_outline_rounded,
                                  size: 20),
                              label: const Text('Remove'),
                            ),
                        ],
                      ),
                    ),
                  ),
      ),
    ),
  );
}

/// Opens a pure-Flutter, cross-platform image crop & adjustment screen.
///
/// Supports aspect-ratio presets, interactive crop handles, 90° rotation,
/// horizontal/vertical flip, brightness, contrast, and saturation.
/// Returns the edited image as a PNG [XFile], or `null` if cancelled.
Future<XFile?> showImageEditorDialog(
  BuildContext context, {
  XFile? pickedImage,
  String imageUrl = '',
  String title = 'Crop & adjust',
  double? initialAspectRatio,
}) {
  return Navigator.of(context).push<XFile?>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => _ImageEditorScreen(
        pickedImage: pickedImage,
        imageUrl: imageUrl,
        title: title,
        initialAspectRatio: initialAspectRatio,
      ),
    ),
  );
}

enum _EditorTab { crop, adjust }

enum _DragHandle { none, move, topLeft, topRight, bottomLeft, bottomRight }

class _AspectPreset {
  const _AspectPreset(this.label, this.ratio);
  final String label;
  final double? ratio;
}

const _aspectPresets = <_AspectPreset>[
  _AspectPreset('Free', null),
  _AspectPreset('1:1', 1.0),
  _AspectPreset('4:3', 4 / 3),
  _AspectPreset('3:4', 3 / 4),
  _AspectPreset('16:9', 16 / 9),
];

class _ImageEditorScreen extends StatefulWidget {
  const _ImageEditorScreen({
    this.pickedImage,
    required this.imageUrl,
    required this.title,
    this.initialAspectRatio,
  });

  final XFile? pickedImage;
  final String imageUrl;
  final String title;
  final double? initialAspectRatio;

  @override
  State<_ImageEditorScreen> createState() => _ImageEditorScreenState();
}

class _ImageEditorScreenState extends State<_ImageEditorScreen> {
  ui.Image? _image;
  bool _isLoading = true;
  bool _isExporting = false;
  String? _error;

  _EditorTab _tab = _EditorTab.crop;
  int _rotationTurns = 0; // 0..3 clockwise 90° steps
  bool _flipH = false;
  bool _flipV = false;
  double _brightness = 0.0; // -0.5 .. 0.5
  double _contrast = 1.0; // 0.5 .. 1.8
  double _saturation = 1.0; // 0.0 .. 2.0

  double? _aspectRatio;
  Rect _cropRect = const Rect.fromLTWH(0, 0, 1, 1);

  Rect _lastDisplayRect = Rect.zero;
  _DragHandle _activeHandle = _DragHandle.none;
  Offset? _lastPanPosition;

  @override
  void initState() {
    super.initState();
    _aspectRatio = widget.initialAspectRatio;
    _loadImage();
  }

  @override
  void dispose() {
    _image?.dispose();
    super.dispose();
  }

  Future<void> _loadImage() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      Uint8List? bytes;
      if (widget.pickedImage != null) {
        bytes = await widget.pickedImage!.readAsBytes();
      } else if (widget.imageUrl.trim().isNotEmpty) {
        final response = await http.get(Uri.parse(widget.imageUrl.trim()));
        if (response.statusCode >= 200 && response.statusCode < 300) {
          bytes = response.bodyBytes;
        }
      }
      if (bytes == null || bytes.isEmpty) {
        throw Exception('Could not load image data for editing.');
      }
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      if (!mounted) {
        frame.image.dispose();
        return;
      }
      setState(() {
        _image = frame.image;
        _isLoading = false;
        if (_aspectRatio != null) {
          _cropRect = _centeredCropForAspect(_aspectRatio!);
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Size get _orientedSize {
    final img = _image;
    if (img == null) return const Size(1, 1);
    return _rotationTurns.isOdd
        ? Size(img.height.toDouble(), img.width.toDouble())
        : Size(img.width.toDouble(), img.height.toDouble());
  }

  Rect _centeredCropForAspect(double targetAspect) {
    final size = _orientedSize;
    final imgAspect = size.width / size.height;
    if (imgAspect > targetAspect) {
      final w = targetAspect / imgAspect;
      return Rect.fromLTWH((1 - w) / 2, 0, w, 1);
    } else {
      final h = imgAspect / targetAspect;
      return Rect.fromLTWH(0, (1 - h) / 2, 1, h);
    }
  }

  void _selectAspect(double? ratio) {
    setState(() {
      _aspectRatio = ratio;
      _cropRect = ratio == null
          ? const Rect.fromLTWH(0, 0, 1, 1)
          : _centeredCropForAspect(ratio);
    });
  }

  void _rotate(int delta) {
    setState(() {
      _rotationTurns = (_rotationTurns + delta) % 4;
      if (_rotationTurns < 0) _rotationTurns += 4;
      _cropRect = _aspectRatio == null
          ? const Rect.fromLTWH(0, 0, 1, 1)
          : _centeredCropForAspect(_aspectRatio!);
    });
  }

  void _resetAdjustments() {
    setState(() {
      _brightness = 0.0;
      _contrast = 1.0;
      _saturation = 1.0;
    });
  }

  void _resetAll() {
    setState(() {
      _rotationTurns = 0;
      _flipH = false;
      _flipV = false;
      _brightness = 0.0;
      _contrast = 1.0;
      _saturation = 1.0;
      _aspectRatio = widget.initialAspectRatio;
      _cropRect = _aspectRatio == null
          ? const Rect.fromLTWH(0, 0, 1, 1)
          : _centeredCropForAspect(_aspectRatio!);
    });
  }

  void _onPanStart(DragStartDetails details) {
    if (_lastDisplayRect.isEmpty) return;
    final local = details.localPosition;
    final cropPx = Rect.fromLTRB(
      _lastDisplayRect.left + _cropRect.left * _lastDisplayRect.width,
      _lastDisplayRect.top + _cropRect.top * _lastDisplayRect.height,
      _lastDisplayRect.left + _cropRect.right * _lastDisplayRect.width,
      _lastDisplayRect.top + _cropRect.bottom * _lastDisplayRect.height,
    );

    const hitRadius = 28.0;
    if ((local - cropPx.topLeft).distance <= hitRadius) {
      _activeHandle = _DragHandle.topLeft;
    } else if ((local - cropPx.topRight).distance <= hitRadius) {
      _activeHandle = _DragHandle.topRight;
    } else if ((local - cropPx.bottomLeft).distance <= hitRadius) {
      _activeHandle = _DragHandle.bottomLeft;
    } else if ((local - cropPx.bottomRight).distance <= hitRadius) {
      _activeHandle = _DragHandle.bottomRight;
    } else if (cropPx.contains(local)) {
      _activeHandle = _DragHandle.move;
    } else {
      _activeHandle = _DragHandle.none;
    }
    _lastPanPosition = local;
  }

  void _onPanUpdate(DragUpdateDetails details) {
    if (_activeHandle == _DragHandle.none ||
        _lastPanPosition == null ||
        _lastDisplayRect.isEmpty) {
      return;
    }

    final dx = (details.localPosition.dx - _lastPanPosition!.dx) /
        _lastDisplayRect.width;
    final dy = (details.localPosition.dy - _lastPanPosition!.dy) /
        _lastDisplayRect.height;
    _lastPanPosition = details.localPosition;

    const minSize = 0.14;
    var left = _cropRect.left;
    var top = _cropRect.top;
    var right = _cropRect.right;
    var bottom = _cropRect.bottom;

    if (_activeHandle == _DragHandle.move) {
      final w = right - left;
      final h = bottom - top;
      left = (left + dx).clamp(0.0, 1.0 - w);
      top = (top + dy).clamp(0.0, 1.0 - h);
      setState(() => _cropRect = Rect.fromLTWH(left, top, w, h));
      return;
    }

    switch (_activeHandle) {
      case _DragHandle.topLeft:
        left = (left + dx).clamp(0.0, right - minSize);
        top = (top + dy).clamp(0.0, bottom - minSize);
        break;
      case _DragHandle.topRight:
        right = (right + dx).clamp(left + minSize, 1.0);
        top = (top + dy).clamp(0.0, bottom - minSize);
        break;
      case _DragHandle.bottomLeft:
        left = (left + dx).clamp(0.0, right - minSize);
        bottom = (bottom + dy).clamp(top + minSize, 1.0);
        break;
      case _DragHandle.bottomRight:
        right = (right + dx).clamp(left + minSize, 1.0);
        bottom = (bottom + dy).clamp(top + minSize, 1.0);
        break;
      case _DragHandle.none:
      case _DragHandle.move:
        break;
    }

    if (_aspectRatio != null) {
      final imgSize = _orientedSize;
      final normRatio = _aspectRatio! / (imgSize.width / imgSize.height);
      var w = right - left;
      var h = w / normRatio;

      if (_activeHandle == _DragHandle.topLeft) {
        if (bottom - h < 0) {
          h = bottom;
          w = h * normRatio;
        }
        if (right - w < 0) {
          w = right;
          h = w / normRatio;
        }
        left = right - w;
        top = bottom - h;
      } else if (_activeHandle == _DragHandle.topRight) {
        if (bottom - h < 0) {
          h = bottom;
          w = h * normRatio;
        }
        if (left + w > 1) {
          w = 1 - left;
          h = w / normRatio;
        }
        right = left + w;
        top = bottom - h;
      } else if (_activeHandle == _DragHandle.bottomLeft) {
        if (top + h > 1) {
          h = 1 - top;
          w = h * normRatio;
        }
        if (right - w < 0) {
          w = right;
          h = w / normRatio;
        }
        left = right - w;
        bottom = top + h;
      } else if (_activeHandle == _DragHandle.bottomRight) {
        if (top + h > 1) {
          h = 1 - top;
          w = h * normRatio;
        }
        if (left + w > 1) {
          w = 1 - left;
          h = w / normRatio;
        }
        right = left + w;
        bottom = top + h;
      }
    }

    if (right - left >= minSize && bottom - top >= minSize) {
      setState(() {
        _cropRect = Rect.fromLTRB(
          left.clamp(0.0, 1.0),
          top.clamp(0.0, 1.0),
          right.clamp(0.0, 1.0),
          bottom.clamp(0.0, 1.0),
        );
      });
    }
  }

  void _onPanEnd(DragEndDetails _) {
    _activeHandle = _DragHandle.none;
    _lastPanPosition = null;
  }

  Future<void> _applyAndReturn() async {
    final img = _image;
    if (img == null || _isExporting) return;
    setState(() => _isExporting = true);
    try {
      final oriented = _orientedSize;
      final srcLeft = _cropRect.left * oriented.width;
      final srcTop = _cropRect.top * oriented.height;
      final srcWidth = (_cropRect.width * oriented.width).clamp(1.0, oriented.width);
      final srcHeight = (_cropRect.height * oriented.height).clamp(1.0, oriented.height);

      const maxOutputDim = 1600.0;
      final scale = math.min(
        1.0,
        maxOutputDim / math.max(srcWidth, srcHeight),
      );
      final outW = math.max(1, (srcWidth * scale).round());
      final outH = math.max(1, (srcHeight * scale).round());

      final recorder = ui.PictureRecorder();
      final canvas = Canvas(
        recorder,
        Rect.fromLTWH(0, 0, outW.toDouble(), outH.toDouble()),
      );

      final paint = Paint()
        ..filterQuality = FilterQuality.high
        ..colorFilter = ColorFilter.matrix(
          _buildColorMatrix(
            brightness: _brightness,
            contrast: _contrast,
            saturation: _saturation,
          ),
        );

      canvas.scale(outW / srcWidth, outH / srcHeight);
      canvas.translate(-srcLeft, -srcTop);
      _drawOrientedImage(
        canvas,
        img,
        rotationTurns: _rotationTurns,
        flipH: _flipH,
        flipV: _flipV,
        paint: paint,
      );

      final picture = recorder.endRecording();
      final rendered = await picture.toImage(outW, outH);
      final byteData = await rendered.toByteData(format: ui.ImageByteFormat.png);
      rendered.dispose();
      picture.dispose();

      if (byteData == null) {
        throw Exception('Failed to export edited image.');
      }

      final bytes = byteData.buffer.asUint8List();
      final file = XFile.fromData(
        bytes,
        mimeType: 'image/png',
        name: 'edited_${DateTime.now().millisecondsSinceEpoch}.png',
      );
      if (!mounted) return;
      Navigator.of(context).pop(file);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isExporting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: const Color(0xFF0F1115),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0F1115),
        foregroundColor: Colors.white,
        title: Text(widget.title),
        actions: [
          TextButton(
            onPressed: (_isLoading || _isExporting || _image == null)
                ? null
                : _resetAll,
            style: TextButton.styleFrom(foregroundColor: Colors.white70),
            child: const Text('Reset'),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilledButton(
              onPressed: (_isLoading || _isExporting || _image == null)
                  ? null
                  : _applyAndReturn,
              child: _isExporting
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Apply'),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(color: Colors.white),
                  )
                : _error != null || _image == null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.broken_image_outlined,
                                  color: Colors.white54, size: 48),
                              const SizedBox(height: 12),
                              Text(
                                _error ?? 'Could not load image.',
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: Colors.white70),
                              ),
                            ],
                          ),
                        ),
                      )
                    : LayoutBuilder(
                        builder: (context, constraints) {
                          const padding = 20.0;
                          final availW =
                              math.max(1.0, constraints.maxWidth - padding * 2);
                          final availH =
                              math.max(1.0, constraints.maxHeight - padding * 2);
                          final oriented = _orientedSize;
                          final fitScale = math.min(
                            availW / oriented.width,
                            availH / oriented.height,
                          );
                          final drawW = oriented.width * fitScale;
                          final drawH = oriented.height * fitScale;
                          final displayRect = Rect.fromLTWH(
                            (constraints.maxWidth - drawW) / 2,
                            (constraints.maxHeight - drawH) / 2,
                            drawW,
                            drawH,
                          );
                          _lastDisplayRect = displayRect;

                          return GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onPanStart: _tab == _EditorTab.crop
                                ? _onPanStart
                                : null,
                            onPanUpdate: _tab == _EditorTab.crop
                                ? _onPanUpdate
                                : null,
                            onPanEnd: _tab == _EditorTab.crop
                                ? _onPanEnd
                                : null,
                            child: CustomPaint(
                              size: Size(
                                constraints.maxWidth,
                                constraints.maxHeight,
                              ),
                              painter: _EditorImagePainter(
                                image: _image!,
                                displayRect: displayRect,
                                cropRect: _cropRect,
                                rotationTurns: _rotationTurns,
                                flipH: _flipH,
                                flipV: _flipV,
                                brightness: _brightness,
                                contrast: _contrast,
                                saturation: _saturation,
                                showCropOverlay: _tab == _EditorTab.crop,
                                accentColor: scheme.primary,
                              ),
                            ),
                          );
                        },
                      ),
          ),
          if (!_isLoading && _image != null)
            SafeArea(
              top: false,
              child: Container(
                color: const Color(0xFF171A21),
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_tab == _EditorTab.crop)
                      _buildCropControls(scheme)
                    else
                      _buildAdjustControls(scheme),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _EditorModeButton(
                            icon: Icons.crop_rotate_rounded,
                            label: 'Crop & Rotate',
                            selected: _tab == _EditorTab.crop,
                            onTap: () => setState(() => _tab = _EditorTab.crop),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _EditorModeButton(
                            icon: Icons.tune_rounded,
                            label: 'Adjust',
                            selected: _tab == _EditorTab.adjust,
                            onTap: () =>
                                setState(() => _tab = _EditorTab.adjust),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCropControls(ColorScheme scheme) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final preset in _aspectPresets) ...[
                ChoiceChip(
                  label: Text(preset.label),
                  selected: _aspectRatio == preset.ratio,
                  onSelected: (_) => _selectAspect(preset.ratio),
                  labelStyle: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: _aspectRatio == preset.ratio
                        ? scheme.onPrimary
                        : Colors.white70,
                  ),
                  selectedColor: scheme.primary,
                  backgroundColor: const Color(0xFF252A34),
                  side: BorderSide.none,
                  visualDensity: VisualDensity.compact,
                ),
                const SizedBox(width: 8),
              ],
            ],
          ),
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _ToolIconButton(
              icon: Icons.rotate_left_rounded,
              label: 'Left 90°',
              onTap: () => _rotate(-1),
            ),
            _ToolIconButton(
              icon: Icons.rotate_right_rounded,
              label: 'Right 90°',
              onTap: () => _rotate(1),
            ),
            _ToolIconButton(
              icon: Icons.flip_rounded,
              label: 'Flip H',
              active: _flipH,
              onTap: () => setState(() => _flipH = !_flipH),
            ),
            _ToolIconButton(
              icon: Icons.flip_camera_android_rounded,
              label: 'Flip V',
              active: _flipV,
              onTap: () => setState(() => _flipV = !_flipV),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildAdjustControls(ColorScheme scheme) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _AdjustmentSlider(
          icon: Icons.brightness_6_outlined,
          label: 'Brightness',
          value: _brightness,
          min: -0.5,
          max: 0.5,
          displayValue: '${(_brightness * 100).round()}',
          activeColor: scheme.primary,
          onChanged: (v) => setState(() => _brightness = v),
        ),
        _AdjustmentSlider(
          icon: Icons.contrast_rounded,
          label: 'Contrast',
          value: _contrast,
          min: 0.5,
          max: 1.8,
          displayValue: '${(_contrast * 100).round()}%',
          activeColor: scheme.primary,
          onChanged: (v) => setState(() => _contrast = v),
        ),
        _AdjustmentSlider(
          icon: Icons.palette_outlined,
          label: 'Saturation',
          value: _saturation,
          min: 0.0,
          max: 2.0,
          displayValue: '${(_saturation * 100).round()}%',
          activeColor: scheme.primary,
          onChanged: (v) => setState(() => _saturation = v),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: _resetAdjustments,
            style: TextButton.styleFrom(
              foregroundColor: Colors.white60,
              visualDensity: VisualDensity.compact,
            ),
            child: const Text('Reset adjustments'),
          ),
        ),
      ],
    );
  }
}

class _EditorModeButton extends StatelessWidget {
  const _EditorModeButton({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: selected
          ? scheme.primary.withValues(alpha: 0.22)
          : const Color(0xFF252A34),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 18,
                color: selected ? scheme.primary : Colors.white70,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: selected ? scheme.primary : Colors.white70,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ToolIconButton extends StatelessWidget {
  const _ToolIconButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.active = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final color = active ? Theme.of(context).colorScheme.primary : Colors.white70;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AdjustmentSlider extends StatelessWidget {
  const _AdjustmentSlider({
    required this.icon,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.displayValue,
    required this.activeColor,
    required this.onChanged,
  });

  final IconData icon;
  final String label;
  final double value;
  final double min;
  final double max;
  final String displayValue;
  final Color activeColor;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: Colors.white70, size: 18),
        const SizedBox(width: 8),
        SizedBox(
          width: 72,
          child: Text(
            label,
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
        ),
        Expanded(
          child: SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: activeColor,
              inactiveTrackColor: Colors.white24,
              thumbColor: Colors.white,
              overlayColor: activeColor.withValues(alpha: 0.2),
              trackHeight: 3,
            ),
            child: Slider(
              value: value.clamp(min, max),
              min: min,
              max: max,
              onChanged: onChanged,
            ),
          ),
        ),
        SizedBox(
          width: 38,
          child: Text(
            displayValue,
            textAlign: TextAlign.right,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

class _EditorImagePainter extends CustomPainter {
  const _EditorImagePainter({
    required this.image,
    required this.displayRect,
    required this.cropRect,
    required this.rotationTurns,
    required this.flipH,
    required this.flipV,
    required this.brightness,
    required this.contrast,
    required this.saturation,
    required this.showCropOverlay,
    required this.accentColor,
  });

  final ui.Image image;
  final Rect displayRect;
  final Rect cropRect;
  final int rotationTurns;
  final bool flipH;
  final bool flipV;
  final double brightness;
  final double contrast;
  final double saturation;
  final bool showCropOverlay;
  final Color accentColor;

  @override
  void paint(Canvas canvas, Size size) {
    final orientedW =
        rotationTurns.isOdd ? image.height.toDouble() : image.width.toDouble();
    final orientedH =
        rotationTurns.isOdd ? image.width.toDouble() : image.height.toDouble();

    final imagePaint = Paint()
      ..filterQuality = FilterQuality.medium
      ..colorFilter = ColorFilter.matrix(
        _buildColorMatrix(
          brightness: brightness,
          contrast: contrast,
          saturation: saturation,
        ),
      );

    canvas.save();
    canvas.translate(displayRect.left, displayRect.top);
    canvas.scale(
      displayRect.width / orientedW,
      displayRect.height / orientedH,
    );
    _drawOrientedImage(
      canvas,
      image,
      rotationTurns: rotationTurns,
      flipH: flipH,
      flipV: flipV,
      paint: imagePaint,
    );
    canvas.restore();

    if (!showCropOverlay) return;

    final cropPx = Rect.fromLTRB(
      displayRect.left + cropRect.left * displayRect.width,
      displayRect.top + cropRect.top * displayRect.height,
      displayRect.left + cropRect.right * displayRect.width,
      displayRect.top + cropRect.bottom * displayRect.height,
    );

    // Dim areas outside the crop rectangle.
    final dimPaint = Paint()..color = Colors.black.withValues(alpha: 0.56);
    canvas.drawRect(
      Rect.fromLTRB(
        displayRect.left,
        displayRect.top,
        displayRect.right,
        cropPx.top,
      ),
      dimPaint,
    );
    canvas.drawRect(
      Rect.fromLTRB(
        displayRect.left,
        cropPx.bottom,
        displayRect.right,
        displayRect.bottom,
      ),
      dimPaint,
    );
    canvas.drawRect(
      Rect.fromLTRB(
        displayRect.left,
        cropPx.top,
        cropPx.left,
        cropPx.bottom,
      ),
      dimPaint,
    );
    canvas.drawRect(
      Rect.fromLTRB(
        cropPx.right,
        cropPx.top,
        displayRect.right,
        cropPx.bottom,
      ),
      dimPaint,
    );

    // Rule-of-thirds grid.
    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.35)
      ..strokeWidth = 1;
    final thirdW = cropPx.width / 3;
    final thirdH = cropPx.height / 3;
    canvas.drawLine(
      Offset(cropPx.left + thirdW, cropPx.top),
      Offset(cropPx.left + thirdW, cropPx.bottom),
      gridPaint,
    );
    canvas.drawLine(
      Offset(cropPx.left + thirdW * 2, cropPx.top),
      Offset(cropPx.left + thirdW * 2, cropPx.bottom),
      gridPaint,
    );
    canvas.drawLine(
      Offset(cropPx.left, cropPx.top + thirdH),
      Offset(cropPx.right, cropPx.top + thirdH),
      gridPaint,
    );
    canvas.drawLine(
      Offset(cropPx.left, cropPx.top + thirdH * 2),
      Offset(cropPx.right, cropPx.top + thirdH * 2),
      gridPaint,
    );

    // Outer border.
    final borderPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    canvas.drawRect(cropPx, borderPaint);

    // Corner handles.
    final handlePaint = Paint()
      ..color = accentColor
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    const hLen = 18.0;
    void drawCorner(Offset origin, double dx, double dy) {
      canvas.drawLine(origin, Offset(origin.dx + dx, origin.dy), handlePaint);
      canvas.drawLine(origin, Offset(origin.dx, origin.dy + dy), handlePaint);
    }

    drawCorner(cropPx.topLeft, hLen, hLen);
    drawCorner(cropPx.topRight, -hLen, hLen);
    drawCorner(cropPx.bottomLeft, hLen, -hLen);
    drawCorner(cropPx.bottomRight, -hLen, -hLen);
  }

  @override
  bool shouldRepaint(covariant _EditorImagePainter old) {
    return old.image != image ||
        old.displayRect != displayRect ||
        old.cropRect != cropRect ||
        old.rotationTurns != rotationTurns ||
        old.flipH != flipH ||
        old.flipV != flipV ||
        old.brightness != brightness ||
        old.contrast != contrast ||
        old.saturation != saturation ||
        old.showCropOverlay != showCropOverlay ||
        old.accentColor != accentColor;
  }
}

void _drawOrientedImage(
  Canvas canvas,
  ui.Image image, {
  required int rotationTurns,
  required bool flipH,
  required bool flipV,
  required Paint paint,
}) {
  final isOddTurn = rotationTurns.isOdd;
  final orientedW = isOddTurn ? image.height.toDouble() : image.width.toDouble();
  final orientedH = isOddTurn ? image.width.toDouble() : image.height.toDouble();

  canvas.save();
  canvas.translate(orientedW / 2, orientedH / 2);
  canvas.scale(flipH ? -1.0 : 1.0, flipV ? -1.0 : 1.0);
  canvas.rotate(rotationTurns * math.pi / 2);
  canvas.translate(-image.width / 2, -image.height / 2);
  canvas.drawImage(image, Offset.zero, paint);
  canvas.restore();
}

List<double> _buildColorMatrix({
  required double brightness,
  required double contrast,
  required double saturation,
}) {
  const rw = 0.2126;
  const gw = 0.7152;
  const bw = 0.0722;
  final s = saturation;
  final c = contrast;
  final offset = 128.0 * (1.0 - c) + brightness * 255.0;

  final r0 = ((1.0 - s) * rw + s) * c;
  final g0 = ((1.0 - s) * gw) * c;
  final b0 = ((1.0 - s) * bw) * c;

  final r1 = ((1.0 - s) * rw) * c;
  final g1 = ((1.0 - s) * gw + s) * c;
  final b1 = ((1.0 - s) * bw) * c;

  final r2 = ((1.0 - s) * rw) * c;
  final g2 = ((1.0 - s) * gw) * c;
  final b2 = ((1.0 - s) * bw + s) * c;

  return <double>[
    r0, g0, b0, 0, offset,
    r1, g1, b1, 0, offset,
    r2, g2, b2, 0, offset,
    0,  0,  0,  1, 0,
  ];
}
