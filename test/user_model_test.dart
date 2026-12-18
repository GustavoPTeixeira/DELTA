import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:delta_app/models/user_model.dart';

void main() {
  group('UserModel Unit Tests', () {
    test('should instantiate UserModel correctly with all fields and default student role', () {
      final now = DateTime.now();
      final user = UserModel(
        uid: 'user123',
        name: 'Student Delta',
        username: 'delta_student',
        email: 'student@delta.edu',
        createdAt: now,
      );

      expect(user.uid, 'user123');
      expect(user.name, 'Student Delta');
      expect(user.username, 'delta_student');
      expect(user.email, 'student@delta.edu');
      expect(user.role, UserRole.student);
      expect(user.isTeacher, isFalse);
      expect(user.createdAt, now);
    });

    test(
      'should serialize UserModel to Map correctly including role (toMap)',
      () {
        final fixedDate = DateTime(2026, 10, 20, 10, 0);
        final user = UserModel(
          uid: 'user456',
          name: 'Maria Silva',
          username: 'mariasilva',
          email: 'maria@delta.edu',
          role: UserRole.teacher,
          createdAt: fixedDate,
        );

        final map = user.toMap();

        expect(map['uid'], 'user456');
        expect(map['name'], 'Maria Silva');
        expect(map['username'], 'mariasilva');
        expect(map['email'], 'maria@delta.edu');
        expect(map['role'], 'teacher');
        expect(map['createdAt'], isA<Timestamp>());
      },
    );

    test(
      'should deserialize Firestore Map to UserModel correctly (fromMap)',
      () {
        final now = DateTime(2026, 9, 15);
        final map = {
          'name': 'John Doe',
          'username': 'johndoe',
          'email': 'john@delta.edu',
          'role': 'teacher',
          'createdAt': Timestamp.fromDate(now),
        };

        final user = UserModel.fromMap(map, 'doc_abc_789');

        expect(user.uid, 'doc_abc_789');
        expect(user.name, 'John Doe');
        expect(user.username, 'johndoe');
        expect(user.email, 'john@delta.edu');
        expect(user.role, UserRole.teacher);
        expect(user.isTeacher, isTrue);
        expect(user.createdAt?.day, now.day);
        expect(user.createdAt?.month, now.month);
        expect(user.createdAt?.year, now.year);
      },
    );

    test('should fallback to student role for legacy users without role field (CT03)', () {
      final emptyMap = <String, dynamic>{};

      final user = UserModel.fromMap(emptyMap, 'fallback_id');

      expect(user.uid, 'fallback_id');
      expect(user.name, '');
      expect(user.username, '');
      expect(user.email, '');
      expect(user.role, UserRole.student);
      expect(user.isTeacher, isFalse);
      // A missing createdAt stays null instead of becoming "today" (BL-01).
      expect(user.createdAt, isNull);
    });

    test('keeps a real createdAt from Firestore (BL-01)', () {
      final signUp = DateTime(2026, 3, 15, 10, 30);

      final user = UserModel.fromMap({
        'createdAt': Timestamp.fromDate(signUp),
      }, 'u1');

      expect(user.createdAt, signUp);
    });

    test(
      'copyWith should update only specified fields and preserve existing ones',
      () {
        final original = UserModel(
          uid: 'uid_original',
          name: 'Original Name',
          username: 'original_username',
          email: 'original@delta.edu',
          createdAt: DateTime(2026, 1, 1),
        );

        final updated = original.copyWith(
          name: 'Updated Name',
          username: 'new_username',
          role: UserRole.teacher,
        );

        expect(updated.uid, 'uid_original');
        expect(updated.name, 'Updated Name');
        expect(updated.username, 'new_username');
        expect(updated.email, 'original@delta.edu');
        expect(updated.role, UserRole.teacher);
        expect(updated.isTeacher, isTrue);
        expect(updated.createdAt, original.createdAt);
      },
    );
  });

  group('weeklyGoal (BL-09)', () {
    test('defaults to 3 texts when the profile has no goal yet', () {
      final user = UserModel.fromMap({'name': 'Ana'}, 'ana');
      expect(user.weeklyGoal, 3);
    });

    test('reads the goal the student chose', () {
      final user = UserModel.fromMap({'name': 'Ana', 'weeklyGoal': 5}, 'ana');
      expect(user.weeklyGoal, 5);
    });
  });

  group('UserRole teacher_pending (BL-19)', () {
    test(
      'should parse teacher_pending from Firestore and expose isPendingTeacher',
      () {
        final user = UserModel.fromMap({
          'role': 'teacher_pending',
        }, 'pending_uid');

        expect(user.role, UserRole.teacherPending);
        expect(user.isPendingTeacher, isTrue);
        expect(user.isTeacher, isFalse);
      },
    );

    test('should serialize teacherPending as teacher_pending (snake case)', () {
      const user = UserModel(
        uid: 'pending_uid',
        name: 'Pending Teacher',
        username: 'pending',
        email: 'pending@delta.edu',
        role: UserRole.teacherPending,
      );

      expect(user.toMap()['role'], 'teacher_pending');
    });

    test('should fall back to student for unknown role values', () {
      expect(UserRole.fromString('admin'), UserRole.student);
      expect(UserRole.fromString(null), UserRole.student);
      expect(UserRole.fromString(' Teacher '), UserRole.teacher);
    });
  });
}
