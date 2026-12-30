import 'package:shree_krishna_core/shree_krishna_core.dart';
import 'package:shree_krishna_emb_admin/domain/entities/ai_garment.dart';

/// The garment list of the AI dialog. Changes return the new list.
abstract class AiGarmentRepository {
  Future<Either<Failure, List<AiGarment>>> list();

  /// Adds [garment], or replaces the one with the same id.
  Future<Either<Failure, List<AiGarment>>> save(AiGarment garment);
  Future<Either<Failure, List<AiGarment>>> delete(String id);
}
