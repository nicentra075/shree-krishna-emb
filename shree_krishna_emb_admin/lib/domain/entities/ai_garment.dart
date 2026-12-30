import 'package:equatable/equatable.dart';

/// Something the AI model can wear. Admins manage the list.
class AiGarment extends Equatable {
  static const maxNameLength = 40;
  static const maxDetailsLength = 150;

  final String id;
  final String name;

  /// How it looks, for the AI, e.g. "floor-length, full sleeves". Optional.
  final String details;

  const AiGarment({required this.id, required this.name, this.details = ''});

  /// What the server is told. It knows good wording for the built-in names,
  /// so a name on its own is sent plainly.
  String get prompt => details.isEmpty ? name.toLowerCase() : '$name, $details';

  @override
  List<Object?> get props => [id, name, details];
}

/// Used until an admin changes the list.
const List<AiGarment> kBuiltInGarments = [
  AiGarment(id: 'saree', name: 'Saree'),
  AiGarment(id: 'kurti', name: 'Kurti'),
  AiGarment(id: 'lehenga', name: 'Lehenga'),
  AiGarment(id: 'blouse', name: 'Blouse'),
  AiGarment(id: 'gown', name: 'Gown'),
];
