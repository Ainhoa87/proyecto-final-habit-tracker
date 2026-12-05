class StorageException implements Exception {
  const StorageException(this.operation, this.cause);

  final String operation;
  final Object cause;

  @override
  String toString() => 'StorageException: $operation failed';
}

class RepositoryNotFoundException implements Exception {
  const RepositoryNotFoundException(this.entity, this.id);

  final String entity;
  final int id;

  @override
  String toString() => '$entity with id $id was not found';
}

class UnauthorizedDestructiveActionException implements Exception {
  const UnauthorizedDestructiveActionException(this.action);

  final String action;

  @override
  String toString() => 'Authorization is required for $action';
}
