/// A subject card on the "Matérias" screen: subjects/{id} (BL-08).
///
/// The id follows the ticket (artes, ciencias, lingua-portuguesa…); the
/// subject color and icon come from the app (BL-07), not from the database.
class SubjectModel {
  final String id;
  final String name;
  final int order;

  const SubjectModel({
    required this.id,
    required this.name,
    required this.order,
  });

  factory SubjectModel.fromMap(Map<String, dynamic> map, String documentId) {
    return SubjectModel(
      id: documentId,
      name: map['name'] as String? ?? '',
      order: (map['order'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toMap() => {'name': name, 'order': order};
}
