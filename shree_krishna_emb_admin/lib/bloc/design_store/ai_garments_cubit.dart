import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shree_krishna_core/shree_krishna_core.dart';
import 'package:shree_krishna_emb_admin/domain/entities/ai_garment.dart';
import 'package:shree_krishna_emb_admin/domain/repositories/ai_garment_repository.dart';

class AiGarmentsState extends Equatable {
  final List<AiGarment> items;
  final bool isSaving;

  const AiGarmentsState({this.items = kBuiltInGarments, this.isSaving = false});

  @override
  List<Object?> get props => [items, isSaving];
}

/// The garment list. Starts with the built-in one, which also stays when the
/// saved list can't be loaded, so creating photos keeps working.
class AiGarmentsCubit extends Cubit<AiGarmentsState> {
  final AiGarmentRepository _repository;

  AiGarmentsCubit({required AiGarmentRepository repository})
    : _repository = repository,
      super(const AiGarmentsState());

  Future<void> load() async {
    final result = await _repository.list();
    if (isClosed) return;
    result.fold((_) {}, (items) => emit(AiGarmentsState(items: items)));
  }

  /// True when another garment already has this name.
  bool isNameTaken(String name, {String? exceptId}) => state.items.any(
    (g) =>
        g.id != exceptId && g.name.toLowerCase() == name.trim().toLowerCase(),
  );

  /// Adds or updates a garment. Returns an error message, or null when saved.
  Future<String?> save(AiGarment garment) =>
      _change(() => _repository.save(garment));

  Future<String?> delete(String id) => _change(() => _repository.delete(id));

  Future<String?> _change(
    Future<Either<Failure, List<AiGarment>>> Function() work,
  ) async {
    final before = state.items;
    emit(AiGarmentsState(items: before, isSaving: true));
    final result = await work();
    return result.fold(
      (f) {
        if (!isClosed) emit(AiGarmentsState(items: before));
        return f.message;
      },
      (items) {
        if (!isClosed) emit(AiGarmentsState(items: items));
        return null;
      },
    );
  }
}
