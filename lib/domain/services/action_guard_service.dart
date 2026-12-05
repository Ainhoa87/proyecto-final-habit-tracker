enum GuardActionDecision { authorized, denied }

class ActionAuditEntry {
  const ActionAuditEntry({
    required this.action,
    required this.authorized,
    required this.timestamp,
  });

  final String action;
  final bool authorized;
  final DateTime timestamp;

  Map<String, Object> toMap() => {
        'action': action,
        'authorized': authorized,
        'timestamp': timestamp.toUtc().toIso8601String(),
      };

  @override
  String toString() => 'ActionAuditEntry(action: $action, authorized: $authorized)';
}

class ActionGuardResult {
  const ActionGuardResult({
    required this.authorized,
    required this.action,
  });

  final bool authorized;
  final String action;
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

  final List<ActionAuditEntry> _auditLog = [];
  List<ActionAuditEntry> get auditLog => List.unmodifiable(_auditLog);

  ActionGuardResult evaluate({
    required String action,
    required bool confirmed,
    String? impact,
  }) {
    if (!_allowedActions.contains(action)) {
      throw ArgumentError.value(action, 'action', 'Unknown destructive action');
    }

    final result = ActionGuardResult(
      action: action,
      authorized: confirmed == true,
    );
    _auditLog.add(
      ActionAuditEntry(
        action: action,
        authorized: result.authorized,
        timestamp: DateTime.now(),
      ),
    );
    return result;
  }

  bool authorize({
    required String action,
    required bool confirmed,
  }) =>
      evaluate(action: action, confirmed: confirmed).authorized;
}
