Future<T> withCheckoutLock<T>(Future<T> Function() transaction) =>
    transaction();
