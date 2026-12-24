import 'package:cloud_functions/cloud_functions.dart';
import 'package:shree_krishna_core/shree_krishna_core.dart';
import 'package:shree_krishna_emb/core/utils/app_logger.dart';
import 'package:shree_krishna_emb/domain/entities/design_download.dart';
import 'package:shree_krishna_emb/domain/repositories/design_files_repository.dart';

class DesignFilesRepositoryImpl implements DesignFilesRepository {
  @override
  Future<Either<Failure, List<DesignFileLink>>> getLinks(
    String designId,
  ) async {
    try {
      final result =
          await FirebaseFunctions.instanceFor(region: CloudFunctionNames.region)
              .httpsCallable(CloudFunctionNames.getDesignDownloadLinks)
              .call<Map<String, dynamic>>({'designId': designId});
      return Right(parseLinks(result.data));
    } on FirebaseFunctionsException catch (e) {
      AppLogger.logError('getDesignDownloadLinks', error: e);
      return e.code == 'permission-denied'
          ? Left(AuthenticationFailure(e.message ?? ''))
          : Left(ServerFailure(e.message ?? '', code: e.code));
    } catch (e) {
      AppLogger.logError('getDesignDownloadLinks', error: e);
      return Left(UnknownFailure(e.toString()));
    }
  }

  static List<DesignFileLink> parseLinks(Map<String, dynamic> data) =>
      (data['files'] as List? ?? const [])
          .whereType<Map>()
          .map(
            (m) => DesignFileLink(
              index: (m['index'] as num).toInt(),
              format: (m['format'] ?? '').toString(),
              name: (m['name'] ?? '').toString(),
              url: (m['url'] ?? '').toString(),
            ),
          )
          .toList();
}
