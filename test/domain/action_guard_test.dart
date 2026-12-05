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
        final impact = _impactFor(action);
        final decision = guard.evaluate(
          action: action,
          confirmed: false,
          impact: impact,
        );

        expect(decision.authorized, isFalse);
        expect(guard.auditLog, hasLength(1));
        expect(guard.auditLog.single.action, action);
        expect(guard.auditLog.single.authorized, isFalse);
        expect(guard.auditLog.single.impact, impact);
      });

      test('allows $action only with explicit confirmation', () {
        final impact = _impactFor(action);
        final decision = guard.evaluate(
          action: action,
          confirmed: true,
          impact: impact,
        );

        expect(decision.authorized, isTrue);
        expect(guard.auditLog.single.authorized, isTrue);
        expect(guard.auditLog.single.action, action);
        expect(guard.auditLog.single.impact, impact);
      });
    }

    test('rejects unknown actions and mismatched impact codes', () {
      expect(
        () => guard.evaluate(
          action: 'UNKNOWN',
          confirmed: true,
          impact: ActionGuardImpact.dailyTrackAndRelatedRecordsDeleted,
        ),
        throwsArgumentError,
      );
      expect(
        () => guard.evaluate(
          action: ActionGuardService.deleteDailyTrack,
          confirmed: true,
          impact: ActionGuardImpact.habitArchivedHistoryRetained,
        ),
        throwsArgumentError,
      );
    });

    test('audit log includes a safe impact code without personal details', () {
      guard.evaluate(
        action: ActionGuardService.deleteDailyTrack,
        confirmed: true,
        impact: ActionGuardImpact.dailyTrackAndRelatedRecordsDeleted,
      );

      final log = guard.auditLog.single;
      expect(log.toMap()['impact'], 'daily_track_and_related_records_deleted');
      expect(log.toMap().values, isNot(contains('2025-03-08')));
      expect(log.toString(), contains('DELETE_DAILY_TRACK'));
      expect(log.toString(), isNot(contains('@')));
    });
  });
}

ActionGuardImpact _impactFor(String action) => switch (action) {
  ActionGuardService.deleteDailyTrack =>
    ActionGuardImpact.dailyTrackAndRelatedRecordsDeleted,
  ActionGuardService.overwriteDailyTrack =>
    ActionGuardImpact.dailyTrackAndRelatedRecordsReplaced,
  ActionGuardService.archiveHabit =>
    ActionGuardImpact.habitArchivedHistoryRetained,
  _ => throw ArgumentError.value(action, 'action'),
};
