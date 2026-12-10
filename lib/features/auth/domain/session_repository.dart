enum AccessState { localDemo, signedOut, signedIn }

abstract interface class SessionRepository {
  AccessState get current;
  Stream<AccessState> get changes;
}
