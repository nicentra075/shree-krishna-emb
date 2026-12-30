import 'package:flutter/material.dart';
import 'package:shree_krishna_design_system/shree_krishna_design_system.dart';
import 'package:shree_krishna_emb_admin/l10n/app_localization.dart';

/// Shows [image] as large as the screen allows, with pinch, scroll, button and
/// double-tap zoom.
Future<void> showImageViewer(
  BuildContext context, {
  required ImageProvider image,
  required String title,
}) {
  return showDialog<void>(
    context: context,
    useSafeArea: false,
    builder: (_) => _ImageViewer(image: image, title: title),
  );
}

class _ImageViewer extends StatefulWidget {
  final ImageProvider image;
  final String title;
  const _ImageViewer({required this.image, required this.title});

  @override
  State<_ImageViewer> createState() => _ImageViewerState();
}

class _ImageViewerState extends State<_ImageViewer> {
  static const _maxScale = 8.0;
  final _transform = TransformationController();
  Offset _doubleTapAt = Offset.zero;

  @override
  void dispose() {
    _transform.dispose();
    super.dispose();
  }

  /// Zooms to [scale] while the picture point under [focus] stays in place.
  void _zoomTo(double scale, Offset focus) {
    final next = scale.clamp(1.0, _maxScale);
    if (next == 1) {
      _transform.value = Matrix4.identity();
      return;
    }
    final point = _transform.toScene(focus);
    _transform.value = Matrix4.identity()
      ..translateByDouble(
        focus.dx - point.dx * next,
        focus.dy - point.dy * next,
        0,
        1,
      )
      ..scaleByDouble(next, next, 1, 1);
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalization.strings;
    final colorScheme = Theme.of(context).colorScheme;
    return Dialog.fullscreen(
      backgroundColor: colorScheme.surface,
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.title,
                      style: AppTextStyles.bodyLarge(
                        color: colorScheme.onSurface,
                        fontWeight: FontWeight.w700,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    tooltip: strings.close,
                    icon: Icon(Icons.close, color: colorScheme.onSurface),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final center = constraints.biggest.center(Offset.zero);
                  double scale() => _transform.value.getMaxScaleOnAxis();
                  return Stack(
                    children: [
                      Positioned.fill(
                        child: GestureDetector(
                          onDoubleTapDown: (d) =>
                              _doubleTapAt = d.localPosition,
                          onDoubleTap: () =>
                              _zoomTo(scale() > 1.1 ? 1 : 3, _doubleTapAt),
                          child: ClipRect(
                            child: InteractiveViewer(
                              transformationController: _transform,
                              maxScale: _maxScale,
                              minScale: 1,
                              child: SizedBox.expand(
                                child: Image(
                                  image: widget.image,
                                  fit: BoxFit.contain,
                                  filterQuality: FilterQuality.medium,
                                  semanticLabel: widget.title,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        right: 16,
                        bottom: 16,
                        child: Material(
                          color: colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(24),
                          elevation: 2,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: strings.zoomOut,
                                icon: const Icon(Icons.zoom_out),
                                color: colorScheme.onSurface,
                                onPressed: () => _zoomTo(scale() / 1.6, center),
                              ),
                              IconButton(
                                tooltip: strings.zoomIn,
                                icon: const Icon(Icons.zoom_in),
                                color: colorScheme.onSurface,
                                onPressed: () => _zoomTo(scale() * 1.6, center),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
