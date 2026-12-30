import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:shree_krishna_design_system/shree_krishna_design_system.dart';
import 'package:shree_krishna_emb_admin/domain/repositories/design_file_repository.dart';
import 'package:shree_krishna_emb_admin/l10n/app_localization.dart';
import 'package:shree_krishna_emb_admin/screens/design_store/widgets/image_viewer.dart';

/// Picture of the design inside an EMB or DST file; tap it for a large view.
/// Files without a readable picture keep the plain file icon.
class DesignFileThumb extends StatefulWidget {
  final String path;
  final String name;
  final double size;

  const DesignFileThumb({
    super.key,
    required this.path,
    required this.name,
    this.size = 64,
  });

  @override
  State<DesignFileThumb> createState() => _DesignFileThumbState();
}

class _DesignFileThumbState extends State<DesignFileThumb> {
  late Future<Uint8List?> _preview = _load();

  Future<Uint8List?> _load() async {
    if (widget.path.isEmpty) return null;
    final result = await GetIt.instance<DesignFileRepository>().preview(
      widget.path,
    );
    // The picture is a help, not a must: on failure the icon stays.
    return result.fold((_) => null, (bytes) => bytes);
  }

  @override
  void didUpdateWidget(DesignFileThumb old) {
    super.didUpdateWidget(old);
    if (old.path != widget.path) _preview = _load();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      width: widget.size,
      height: widget.size,
      clipBehavior: Clip.antiAlias,
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colorScheme.outline.withValues(alpha: 0.4)),
      ),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(8),
      ),
      child: FutureBuilder<Uint8List?>(
        future: _preview,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return AppShimmer(
              child: ColoredBox(color: colorScheme.surfaceContainerHighest),
            );
          }
          final bytes = snapshot.data;
          if (bytes == null) {
            return Icon(
              Icons.insert_drive_file_outlined,
              color: colorScheme.primary,
            );
          }
          return Tooltip(
            message: AppLocalization.strings.viewLarger,
            child: InkWell(
              onTap: () => showImageViewer(
                context,
                image: MemoryImage(bytes),
                title: widget.name,
              ),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.memory(
                    bytes,
                    fit: BoxFit.contain,
                    gaplessPlayback: true,
                    semanticLabel: widget.name,
                  ),
                  Align(
                    alignment: Alignment.bottomRight,
                    child: Container(
                      padding: const EdgeInsets.all(2),
                      color: colorScheme.surface.withValues(alpha: 0.85),
                      child: Icon(
                        Icons.zoom_in,
                        size: 16,
                        color: colorScheme.primary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
