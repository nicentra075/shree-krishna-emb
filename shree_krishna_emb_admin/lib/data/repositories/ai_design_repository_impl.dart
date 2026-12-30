import 'dart:typed_data';

import 'package:shree_krishna_core/shree_krishna_core.dart';
import 'package:shree_krishna_emb_admin/data/datasources/firebase_ai_design_datasource.dart';
import 'package:shree_krishna_emb_admin/domain/entities/ai_design.dart';
import 'package:shree_krishna_emb_admin/domain/entities/ai_garment.dart';
import 'package:shree_krishna_emb_admin/domain/repositories/ai_design_repository.dart';

class AiDesignRepositoryImpl implements AiDesignRepository {
  final AiDesignDataSource _dataSource;

  AiDesignRepositoryImpl({required AiDesignDataSource dataSource})
    : _dataSource = dataSource;

  @override
  Future<Either<Failure, DesignFileInfo>> readDesignFile({
    required String filePath,
    String? photoUrl,
  }) => _guard(
    () => _dataSource.readDesignFile(filePath: filePath, photoUrl: photoUrl),
  );

  @override
  Future<Either<Failure, Uint8List>> generateModelImage({
    required AiGarment garment,
    String? photoUrl,
    String? filePath,
    String notes = '',
  }) => _guard(
    () => _dataSource.generateModelImage(
      garment: garment.prompt,
      photoUrl: photoUrl,
      filePath: filePath,
      notes: notes,
    ),
  );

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
