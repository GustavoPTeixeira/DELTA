import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:delta_app/models/question_model.dart';
import 'package:delta_app/models/subject_model.dart';
import 'package:delta_app/models/text_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SubjectModel (BL-08)', () {
    test('reads name and order from Firestore', () {
      final subject = SubjectModel.fromMap({
        'name': 'Língua Portuguesa',
        'order': 7,
      }, 'lingua-portuguesa');

      expect(subject.id, 'lingua-portuguesa');
      expect(subject.name, 'Língua Portuguesa');
      expect(subject.order, 7);
      expect(subject.toMap(), {'name': 'Língua Portuguesa', 'order': 7});
    });
  });

  group('TextModel (BL-08)', () {
    final map = {
      'title': 'Nova língua brasileira',
      'body': 'Primeiro parágrafo.\n\nSegundo parágrafo.',
      'author': 'Valentina Leite',
      'source': 'Ciência Hoje das Crianças',
      'year': 2015,
      'sourceUrl': 'http://chc.org.br/nova-lingua-brasileira/',
      'readingTimeMin': 3,
      'order': 1,
      'status': 'published',
    };

    test('reads every field and knows its subject', () {
      final text = TextModel.fromMap(
        map,
        'nova-lingua-brasileira',
        'lingua-portuguesa',
      );

      expect(text.id, 'nova-lingua-brasileira');
      expect(text.subjectId, 'lingua-portuguesa');
      expect(text.title, 'Nova língua brasileira');
      expect(text.readingTimeMin, 3);
      expect(text.isPublished, isTrue);
      expect(text.paragraphs, ['Primeiro parágrafo.', 'Segundo parágrafo.']);
    });

    test('credit line: author · source, year (TCC methodology)', () {
      final text = TextModel.fromMap(
        map,
        'nova-lingua-brasileira',
        'lingua-portuguesa',
      );
      expect(text.credit, 'Valentina Leite · Ciência Hoje das Crianças, 2015');
    });

    test('credit line without a year', () {
      final text = TextModel.fromMap({...map}..remove('year'), 't', 's');
      expect(text.credit, 'Valentina Leite · Ciência Hoje das Crianças');
    });

    test('a missing status is treated as a draft, never as published', () {
      final text = TextModel.fromMap({...map}..remove('status'), 't', 's');
      expect(text.isPublished, isFalse);
    });

    test('toMap writes the Firestore fields, without id or subjectId', () {
      final text = TextModel.fromMap(
        map,
        'nova-lingua-brasileira',
        'lingua-portuguesa',
      );
      expect(text.toMap(), map);
    });

    test('BL-12: a text in review is not published', () {
      final text = TextModel.fromMap({...map, 'status': 'in_review'}, 't', 's');
      expect(text.isPublished, isFalse);
    });

    group('BL-12: who wrote it and who approved it', () {
      final updated = DateTime(2026, 12, 20, 10);
      final reviewed = DateTime(2026, 12, 21, 9);
      final reviewedMap = {
        ...map,
        'createdBy': 'uid-ana',
        'createdByName': 'Ana',
        'updatedAt': Timestamp.fromDate(updated),
        'reviewedBy': 'uid-bia',
        'reviewedByName': 'Bia',
        'reviewedAt': Timestamp.fromDate(reviewed),
      };

      test('reads the author, the reviewer and when', () {
        final text = TextModel.fromMap(reviewedMap, 't', 's');

        expect(text.createdBy, 'uid-ana');
        expect(text.createdByName, 'Ana');
        expect(text.updatedAt, updated);
        expect(text.reviewedBy, 'uid-bia');
        expect(text.reviewedByName, 'Bia');
        expect(text.reviewedAt, reviewed);
        expect(text.reviewNote, isNull);
      });

      test('reads the note of "Pedir mudanças"', () {
        final text = TextModel.fromMap(
          {...map, 'status': 'draft', 'reviewNote': 'Falta a fonte.'},
          't',
          's',
        );
        expect(text.reviewNote, 'Falta a fonte.');
      });

      test('toMap leaves them out: each action writes them', () {
        final text = TextModel.fromMap(reviewedMap, 't', 's');
        expect(text.toMap(), map);
      });
    });
  });

  group('QuestionModel (BL-08)', () {
    test('reads order and the 5 alternatives; toMap has no id', () {
      final map = {
        'order': 2,
        'statement': 'Por que ainda não se pode dizer...?',
        'options': ['A', 'B', 'C', 'D', 'E'],
        'correctOptionIndex': 3,
        'explanation': 'Segundo José Simões...',
      };

      final question = QuestionModel.fromMap(map, 'q2');

      expect(question.id, 'q2');
      expect(question.order, 2);
      expect(question.options, hasLength(5));
      expect(question.toMap(), map);
    });

    test('BL-20 TC03: withOptionOrder shuffles and the answer follows', () {
      const question = QuestionModel(
        id: 'q1',
        order: 1,
        statement: 'Por quê?',
        options: ['Escrita', 'Pronúncia', 'Semelhante', 'Parecida', 'Vocábulo'],
        correctOptionIndex: 1, // "Pronúncia" is the B
      );

      // A shows the original 2, B the original 0, C the 4, D the 1, E the 3.
      final shown = question.withOptionOrder([2, 0, 4, 1, 3]);

      expect(shown.options, [
        'Semelhante',
        'Escrita',
        'Vocábulo',
        'Pronúncia',
        'Parecida',
      ]);
      expect(shown.correctOptionIndex, 3); // "Pronúncia" is now the D
      expect(shown.id, 'q1');
      expect(shown.statement, 'Por quê?');
    });

    group('BL-12: a teacher may save a question halfway', () {
      QuestionModel question({
        String statement = 'Por quê?',
        List<String> options = const ['A', 'B', 'C', 'D', 'E'],
        int correct = 4,
      }) => QuestionModel(
        id: 'q1',
        statement: statement,
        options: options,
        correctOptionIndex: correct,
      );

      test('complete: statement, 5 alternatives and a marked answer', () {
        expect(question().isComplete, isTrue);
      });

      test('incomplete: anything missing', () {
        expect(question(statement: '  ').isComplete, isFalse);
        expect(question(options: ['A', 'B', '', 'D', 'E']).isComplete, isFalse);
        final four = question(options: ['A', 'B', 'C', 'D'], correct: 0);
        expect(four.isComplete, isFalse);
        expect(question(correct: -1).isComplete, isFalse);
        expect(question(correct: 5).isComplete, isFalse);
      });

      test('a missing answer means "not marked", never A', () {
        final question = QuestionModel.fromMap({
          'order': 1,
          'statement': 'Por quê?',
          'options': ['A', 'B', 'C', 'D', 'E'],
        }, 'q1');

        expect(question.correctOptionIndex, -1);
        expect(question.isComplete, isFalse);
      });
    });
  });
}
