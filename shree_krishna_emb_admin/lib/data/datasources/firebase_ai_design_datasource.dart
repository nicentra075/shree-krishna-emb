import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:shree_krishna_core/shree_krishna_core.dart';
import 'package:shree_krishna_emb_admin/core/utils/app_logger.dart';
import 'package:shree_krishna_emb_admin/data/models/design_file_info_model.dart';

abstract class AiDesignDataSource {
  Future<DesignFileInfoModel> readDesignFile({
    required String filePath,
    String? photoUrl,
  });

  Future<Uint8List> generateModelImage({
    required String garment,
    String? photoUrl,
    String? filePath,
    String notes,
  });
}

/// Calls the staff-only AI Cloud Functions. The AI key stays on the server.
class FirebaseAiDesignDataSource implements AiDesignDataSource {
  final FirebaseFunctions _functions;

  FirebaseAiDesignDataSource({required FirebaseFunctions functions})
    : _functions = functions;

  @override
  Future<DesignFileInfoModel> readDesignFile({
    required String filePath,
    String? photoUrl,
  }) async {
    final data = await _call(CloudFunctionNames.readDesignFile, {
      'filePath': filePath,
      'photoUrl': photoUrl,
    });
    return DesignFileInfoModel.fromFirebaseJson(data);
  }

  @override
  Future<Uint8List> generateModelImage({
    required String garment,
    String? photoUrl,
    String? filePath,
    String notes = '',
  }) async {
    final data = await _call(CloudFunctionNames.generateModelImage, {
      'garment': garment,
      'photoUrl': photoUrl,
      'filePath': filePath,
      'notes': notes,
    });
    return base64Decode(data['imageBase64'] as String);
  }

  Future<Map<String, dynamic>> _call(
    String name,
    Map<String, dynamic> input,
  ) async {
    try {
      final result = await _functions
          .httpsCallable(
            name,
            // Matches the server's own limit; drawing is slower than most calls.
            options: HttpsCallableOptions(timeout: const Duration(minutes: 2)),
          )
          .call<Map<String, dynamic>>(input);
      return result.data;
    } on FirebaseFunctionsException catch (e, s) {
      AppLogger.logError('$name (${e.code})', error: e, stackTrace: s);
      throw ServerException(message: _message(e));
    }
  }

  /// The server writes its own readable messages; these codes are the ones
  /// that come from the connection instead.
  String _message(FirebaseFunctionsException e) => switch (e.code) {
    'internal' =>
      'The AI service could not be reached. Check your internet connection; '
          'if this keeps happening, it may not be set up on the server yet.',
    'deadline-exceeded' => 'The AI took too long. Please try again.',
    _ => e.message ?? 'The AI request failed. Please try again.',
  };
}
