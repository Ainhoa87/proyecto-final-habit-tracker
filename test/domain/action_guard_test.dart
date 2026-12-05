import 'package:flutter_test/flutter_test.dart';
import 'package:habit_tracker/domain/services/action_guard_service.dart';

void main() {
  group('ActionGuardService', () {
    late ActionGuardService guard;

    setUp(() {
      guard = ActionGuardService();
    });

    for (final action in [
      ActionGuardService.deleteDailyTrack,
      ActionGuardService.overwriteDailyTrack,
      ActionGuardService.archiveHabit,
    ]) {
      test('blocks $action when confirmed is false', () {
        final decision = guard.evaluate(
          action: action,
          confirmed: false,
        );

        expect(decision.authorized, isFalse);
        expect(guard.auditLog, hasLength(1));
        expect(guard.auditLog.single.action, action);
        expect(guard.auditLog.single.authorized, isFalse);
      });

      test('allows $action only with explicit confirmation', () {
        final decision = guard.evaluate(
          action: action,
          confirmed: true,
          impact: 'The selected record will be changed',
        );

        expect(decision.authorized, isTrue);
        expect(guard.auditLog.single.authorized, isTrue);
        expect(guard.auditLog.single.action, action);
      });
    }

    test('rejects unknown destructive actions', () {
      expect(
        () => guard.evaluate(action: 'UNKNOWN', confirmed: true),
        throwsArgumentError,
      );
    });

    test('audit log stores no sensitive text', () {
      guard.evaluate(
        action: ActionGuardService.deleteDailyTrack,
        confirmed: true,
        impact: 'Record 2025-03-08',
      );

      final log = guard.auditLog.single;
      expect(log.toMap().containsKey('impact'), isFalse);
      expect(log.toString(), contains('DELETE_DAILY_TRACK'));
    });
  });
}
