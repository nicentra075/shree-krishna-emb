import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shree_krishna_core/shree_krishna_core.dart';
import 'package:shree_krishna_emb_admin/core/utils/app_logger.dart';
import 'package:shree_krishna_emb_admin/data/models/ai_garment_model.dart';
import 'package:shree_krishna_emb_admin/domain/entities/ai_garment.dart';

abstract class AiGarmentDataSource {
  Future<List<AiGarment>> list();
  Future<List<AiGarment>> save(AiGarment garment);
  Future<List<AiGarment>> delete(String id);
}

/// Keeps the whole list in one document, `config/aiGarments`. Until an admin
/// changes something the document doesn't exist and the built-in list applies.
class FirebaseAiGarmentDataSource implements AiGarmentDataSource {
  final FirebaseFirestore _firestore;

  FirebaseAiGarmentDataSource({required FirebaseFirestore firestore})
    : _firestore = firestore;

  DocumentReference<Map<String, dynamic>> get _ref => _firestore
      .collection(FirestoreCollections.config)
      .doc(FirestoreCollections.configAiGarmentsDoc);

  List<AiGarment> _parse(Map<String, dynamic>? data) {
    final items = data?['items'];
    if (items is! List) return kBuiltInGarments;
    return [
      for (final item in items)
        AiGarmentModel.fromFirebaseJson(Map<String, dynamic>.from(item as Map)),
    ];
  }

  @override
  Future<List<AiGarment>> list() => _guard(
    'load the garment list',
    () async => _parse((await _ref.get()).data()),
  );

  @override
  Future<List<AiGarment>> save(AiGarment garment) => _change((items) {
    final at = items.indexWhere((g) => g.id == garment.id);
    return at < 0 ? [...items, garment] : ([...items]..[at] = garment);
  });

  @override
  Future<List<AiGarment>> delete(String id) =>
      _change((items) => items.where((g) => g.id != id).toList());

  /// Applies [edit] to the latest saved list, so two admins working at the
  /// same time don't undo each other.
  Future<List<AiGarment>> _change(
    List<AiGarment> Function(List<AiGarment> items) edit,
  ) => _guard(
    'save the garment list',
    () => _firestore.runTransaction((tx) async {
      final next = edit(_parse((await tx.get(_ref)).data()));
      tx.set(_ref, {
        'items': [
          for (final g in next) AiGarmentModel.from(g).toFirebaseJson(),
        ],
        'updatedAt': DateTime.now().toUtc().toIso8601String(),
      });
      return next;
    }),
  );

  Future<T> _guard<T>(String action, Future<T> Function() work) async {
    try {
      return await work();
    } on FirebaseException catch (e, s) {
      AppLogger.logError(action, error: e, stackTrace: s);
      throw ServerException(
        message: e.code == 'permission-denied'
            ? 'You do not have permission to $action.'
            : 'Could not $action. Check your connection and try again.',
      );
    }
  }
}
