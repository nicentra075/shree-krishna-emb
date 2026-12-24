import 'package:shree_krishna_core/errors/failures.dart';
import 'package:shree_krishna_core/utils/either.dart';
import 'package:shree_krishna_emb/domain/entities/design_download.dart';

abstract class DesignFilesRepository {
  /// Temporary links for a design's files. The server checks the purchase;
  /// [AuthenticationFailure] means this user doesn't own the design.
  Future<Either<Failure, List<DesignFileLink>>> getLinks(String designId);
}
