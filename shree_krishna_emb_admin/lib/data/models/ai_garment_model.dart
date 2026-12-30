import 'package:shree_krishna_emb_admin/domain/entities/ai_garment.dart';

class AiGarmentModel extends AiGarment {
  const AiGarmentModel({required super.id, required super.name, super.details});

  AiGarmentModel.from(AiGarment g)
    : super(id: g.id, name: g.name, details: g.details);

  factory AiGarmentModel.fromFirebaseJson(Map<String, dynamic> json) =>
      AiGarmentModel(
        id: (json['id'] ?? '').toString(),
        name: (json['name'] ?? '').toString(),
        details: (json['details'] ?? '').toString(),
      );

  Map<String, dynamic> toFirebaseJson() => {
    'id': id,
    'name': name,
    'details': details,
  };

  factory AiGarmentModel.fromApiJson(Map<String, dynamic> json) =>
      AiGarmentModel.fromFirebaseJson(json);

  Map<String, dynamic> toApiJson() => toFirebaseJson();
}
