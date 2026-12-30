import 'dart:typed_data';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shree_krishna_emb_admin/domain/entities/ai_design.dart';
import 'package:shree_krishna_emb_admin/domain/entities/ai_garment.dart';
import 'package:shree_krishna_emb_admin/domain/repositories/ai_design_repository.dart';
import 'package:shree_krishna_emb_admin/domain/repositories/media_repository.dart';

enum AiDesignStep { idle, reading, drawing, saving }

class AiDesignState extends Equatable {
  final AiDesignStep step;
  final DesignFileInfo? info;

  /// The generated photo, not saved anywhere until it is approved.
  final Uint8List? image;
  final String? error;

  const AiDesignState({
    this.step = AiDesignStep.idle,
    this.info,
    this.image,
    this.error,
  });

  bool get isBusy => step != AiDesignStep.idle;

  @override
  List<Object?> get props => [step, info, image, error];
}

/// Drives the "Generate with AI" dialog: read the file, draw the model photo,
/// and save the photo once the person approves it.
class AiDesignCubit extends Cubit<AiDesignState> {
  final AiDesignRepository _ai;
  final MediaRepository _media;

  AiDesignCubit({
    required AiDesignRepository repository,
    required MediaRepository media,
  }) : _ai = repository,
       _media = media,
       super(const AiDesignState());

  /// The file and photo [AiDesignState.info] was read from.
  (String?, String?) _readFrom = (null, null);

  /// Forgets the results, because the file or mode changed.
  void clear() => emit(const AiDesignState());

  /// Forgets only the photo, because it was drawn from another picture.
  void clearImage() => emit(AiDesignState(info: state.info));

  /// Reads the file (if one is given and not read yet), then draws the photo.
  /// Pressing it again only draws a new photo.
  Future<void> generate({
    required AiGarment garment,
    String? filePath,
    String? photoUrl,
    String notes = '',
  }) async {
    if (state.isBusy) return;
    var info = filePath == null ? null : state.info;
    final source = (filePath, photoUrl);
    if (filePath != null &&
        (info?.suggestedName == null || _readFrom != source)) {
      emit(AiDesignState(step: AiDesignStep.reading, info: info));
      final read = await _ai.readDesignFile(
        filePath: filePath,
        photoUrl: photoUrl,
      );
      if (isClosed) return;
      final error = read.fold((f) => f.message, (value) {
        info = value;
        return null;
      });
      if (error != null) {
        emit(AiDesignState(info: info, error: error));
        return;
      }
      _readFrom = source;
      if (photoUrl == null && !info!.previewIsClear) {
        // Nothing clear enough to draw from; the dialog asks for a photo.
        emit(AiDesignState(info: info));
        return;
      }
    }

    final previous = state.image;
    emit(
      AiDesignState(step: AiDesignStep.drawing, info: info, image: previous),
    );
    final drawn = await _ai.generateModelImage(
      garment: garment,
      photoUrl: photoUrl,
      filePath: filePath,
      notes: notes,
    );
    if (isClosed) return;
    emit(
      drawn.fold(
        // Keep the last good photo when a retry fails.
        (f) => AiDesignState(info: info, image: previous, error: f.message),
        (image) => AiDesignState(info: info, image: image),
      ),
    );
  }

  /// Saves the approved photo to the Media Library and returns its link, or
  /// null when that failed (the error is in the state).
  Future<String?> saveImage() async {
    final image = state.image;
    if (image == null || state.isBusy) return null;
    final info = state.info;
    emit(AiDesignState(step: AiDesignStep.saving, info: info, image: image));
    final saved = await _media.uploadOne(
      bytes: image,
      filename: kAiPhotoName,
      timestamp: DateTime.now().millisecondsSinceEpoch,
    );
    if (isClosed) return null;
    return saved.fold(
      (f) {
        emit(AiDesignState(info: info, image: image, error: f.message));
        return null;
      },
      (asset) {
        emit(AiDesignState(info: info, image: image));
        return asset.url;
      },
    );
  }
}
