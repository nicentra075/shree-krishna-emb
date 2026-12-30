import 'dart:typed_data';

import 'package:shree_krishna_core/shree_krishna_core.dart';
import 'package:shree_krishna_emb_admin/domain/entities/ai_design.dart';
import 'package:shree_krishna_emb_admin/domain/entities/ai_garment.dart';

/// AI help for the Add Design form. Nothing here changes the catalog.
abstract class AiDesignRepository {
  /// Reads the EMB file stored at [filePath]. With a [photoUrl] the AI writes
  /// the name and description from that photo instead of the file's preview.
  Future<Either<Failure, DesignFileInfo>> readDesignFile({
    required String filePath,
    String? photoUrl,
  });

  /// Draws a woman wearing the design, from [photoUrl] or, without one, from
  /// the preview inside the EMB file at [filePath]. Returns a JPEG.
  Future<Either<Failure, Uint8List>> generateModelImage({
    required AiGarment garment,
    String? photoUrl,
    String? filePath,
    String notes,
  });
}
