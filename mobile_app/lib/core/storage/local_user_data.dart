/// The records on the phone belong to one user: the one who last signed in
/// (`MetaKeys.dataOwner`). AuthController uses this when someone else signs in.
/// AppDatabase implements it with SQLite; tests use a small fake.
abstract class LocalUserData {
  /// Changes in the outbox the server has not confirmed (pending or failed).
  Future<int> unsentCount();

  /// Removes all records, the outbox, the conflicts to check and the pull
  /// cursor, so the next user starts with an empty phone and pulls from 0.
  /// Keeps the device id, language, server address and the sync log.
  Future<void> clearRecords();
}
