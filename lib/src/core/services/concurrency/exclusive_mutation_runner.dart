/// Minimal exclusive-runner contract exposed to UI components that must
/// serialize a platform mutation with storage transactions.
abstract interface class ExclusiveMutationRunner {
  Future<T> runExclusive<T>(Future<T> Function() action);
}
