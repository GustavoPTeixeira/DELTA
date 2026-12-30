import 'package:cloud_firestore/cloud_firestore.dart';

/// A reading text: subjects/{subjectId}/texts/{id} (BL-08, RF4).
class TextModel {
  final String id;
  final String subjectId;
  final String title;

  /// Paragraphs separated by a blank line ("\n\n").
  final String body;

  // The TCC methodology requires crediting the author and the source.
  final String author;
  final String source;
  final int? year;
  final String? sourceUrl;

  final int readingTimeMin;
  final int order;

  /// 'draft', 'in_review' or 'published' (BL-12). Students only see
  /// published texts.
  final String status;

  // BL-12: who wrote the text and who approved it. The names are copied from
  // the profiles when saving, because teachers can't read other profiles.
  /// The author's uid, or 'seed' for the texts of the DELTA team.
  final String? createdBy;
  final String? createdByName;
  final DateTime? updatedAt;
  final String? reviewedBy;
  final String? reviewedByName;
  final DateTime? reviewedAt;

  /// "Pedir mudanças": what the reviewer asked the author to change.
  final String? reviewNote;

  const TextModel({
    required this.id,
    required this.subjectId,
    required this.title,
    required this.body,
    required this.author,
    required this.source,
    this.year,
    this.sourceUrl,
    required this.readingTimeMin,
    required this.order,
    required this.status,
    this.createdBy,
    this.createdByName,
    this.updatedAt,
    this.reviewedBy,
    this.reviewedByName,
    this.reviewedAt,
    this.reviewNote,
  });

  bool get isPublished => status == 'published';

  List<String> get paragraphs => body
      .split(RegExp(r'\n\s*\n'))
      .map((p) => p.trim())
      .where((p) => p.isNotEmpty)
      .toList();

  /// "Valentina Leite · Ciência Hoje das Crianças, 2015"
  String get credit =>
      year == null ? '$author · $source' : '$author · $source, $year';

  factory TextModel.fromMap(
    Map<String, dynamic> map,
    String documentId,
    String subjectId,
  ) {
    return TextModel(
      id: documentId,
      subjectId: subjectId,
      title: map['title'] as String? ?? '',
      body: map['body'] as String? ?? '',
      author: map['author'] as String? ?? '',
      source: map['source'] as String? ?? '',
      year: (map['year'] as num?)?.toInt(),
      sourceUrl: map['sourceUrl'] as String?,
      readingTimeMin: (map['readingTimeMin'] as num?)?.toInt() ?? 0,
      order: (map['order'] as num?)?.toInt() ?? 0,
      // A missing status counts as a draft: never show it to students by mistake.
      status: map['status'] as String? ?? 'draft',
      createdBy: map['createdBy'] as String?,
      createdByName: map['createdByName'] as String?,
      updatedAt: (map['updatedAt'] as Timestamp?)?.toDate(),
      reviewedBy: map['reviewedBy'] as String?,
      reviewedByName: map['reviewedByName'] as String?,
      reviewedAt: (map['reviewedAt'] as Timestamp?)?.toDate(),
      reviewNote: map['reviewNote'] as String?,
    );
  }

  /// The content the author edits. Who and when are left out: each action
  /// of the lifecycle writes them, with the server's time (BL-12).
  Map<String, dynamic> toMap() => {
    'title': title,
    'body': body,
    'author': author,
    'source': source,
    if (year != null) 'year': year,
    if (sourceUrl != null) 'sourceUrl': sourceUrl,
    'readingTimeMin': readingTimeMin,
    'order': order,
    'status': status,
  };
}
