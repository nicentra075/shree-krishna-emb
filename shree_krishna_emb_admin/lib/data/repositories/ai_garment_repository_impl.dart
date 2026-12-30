import 'package:shree_krishna_core/shree_krishna_core.dart';
import 'package:shree_krishna_emb_admin/data/datasources/firebase_ai_garment_datasource.dart';
import 'package:shree_krishna_emb_admin/domain/entities/ai_garment.dart';
import 'package:shree_krishna_emb_admin/domain/repositories/ai_garment_repository.dart';

class AiGarmentRepositoryImpl implements AiGarmentRepository {
  final AiGarmentDataSource _dataSource;

  AiGarmentRepositoryImpl({required AiGarmentDataSource dataSource})
    : _dataSource = dataSource;

  @override
  Future<Either<Failure, List<AiGarment>>> list() => _guard(_dataSource.list);

  @override
  Future<Either<Failure, List<AiGarment>>> save(AiGarment garment) =>
      _guard(() => _dataSource.save(garment));

  @override
  Future<Either<Failure, List<AiGarment>>> delete(String id) =>
      _guard(() => _dataSource.delete(id));

  Future<Either<Failure, T>> _guard<T>(Future<T> Function() work) async {
    try {
      return Right(await work());
    } on ServerException catch (e) {
      return Left(ServerFailure(e.message));
    } catch (e) {
      return Left(UnknownFailure(e.toString()));
    }
  }
}
