enum GuardActionDecision { authorized, denied }

enum ActionGuardImpact {
  dailyTrackAndRelatedRecordsDeleted('daily_track_and_related_records_deleted'),
  dailyTrackAndRelatedRecordsReplaced(
    'daily_track_and_related_records_replaced',
  ),
  habitArchivedHistoryRetained('habit_archived_history_retained');

  const ActionGuardImpact(this.auditValue);

  final String auditValue;
}

class ActionAuditEntry {
  const ActionAuditEntry({
    required this.action,
    required this.authorized,
    required this.impact,
    required this.timestamp,
  });

  final String action;
  final bool authorized;
  final ActionGuardImpact impact;
  final DateTime timestamp;

  Map<String, Object> toMap() => {
    'action': action,
    'authorized': authorized,
    'impact': impact.auditValue,
    'timestamp': timestamp.toUtc().toIso8601String(),
  };

  @override
  String toString() =>
      'ActionAuditEntry(action: $action, authorized: $authorized, '
      'impact: ${impact.auditValue})';
}

class ActionGuardResult {
  ActionGuardResult._({
    required this.authorized,
    required this.action,
    required Object serviceIdentity,
  }) : _issuer = serviceIdentity;

  final bool authorized;
  final String action;
  final Object _issuer;
}

class ActionGuardService {
  ActionGuardService();

  static const deleteDailyTrack = 'DELETE_DAILY_TRACK';
  static const overwriteDailyTrack = 'OVERWRITE_DAILY_TRACK';
  static const archiveHabit = 'ARCHIVE_HABIT';

  static const _allowedActions = {
    deleteDailyTrack,
    overwriteDailyTrack,
    archiveHabit,
  };

  static const _requiredImpactByAction = {
    deleteDailyTrack: ActionGuardImpact.dailyTrackAndRelatedRecordsDeleted,
    overwriteDailyTrack: ActionGuardImpact.dailyTrackAndRelatedRecordsReplaced,
    archiveHabit: ActionGuardImpact.habitArchivedHistoryRetained,
  };

  final Object _issuer = Object();
  final Set<ActionGuardResult> _consumedAuthorizations = {};
  final List<ActionAuditEntry> _auditLog = [];
  List<ActionAuditEntry> get auditLog => List.unmodifiable(_auditLog);

  ActionGuardResult evaluate({
    required String action,
    required bool confirmed,
    required ActionGuardImpact impact,
  }) {
    if (!_allowedActions.contains(action)) {
      throw ArgumentError.value(action, 'action', 'Unknown destructive action');
    }
    if (_requiredImpactByAction[action] != impact) {
      throw ArgumentError.value(
        impact,
        'impact',
        'Impact must match the destructive action',
      );
    }

    final result = ActionGuardResult._(
      action: action,
      authorized: confirmed,
      serviceIdentity: _issuer,
    );
    _auditLog.add(
      ActionAuditEntry(
        action: action,
        authorized: result.authorized,
        impact: impact,
        timestamp: DateTime.now(),
      ),
    );
    return result;
  }

  /// Accepts each affirmative decision once and only for the service that issued it.
  bool consumeAuthorization(
    ActionGuardResult authorization, {
    required String action,
  }) {
    if (!identical(authorization._issuer, _issuer) ||
        !authorization.authorized ||
        authorization.action != action ||
        !_consumedAuthorizations.add(authorization)) {
      return false;
    }
    return true;
  }

  bool authorize({
    required String action,
    required bool confirmed,
    required ActionGuardImpact impact,
  }) =>
      evaluate(action: action, confirmed: confirmed, impact: impact).authorized;
}
