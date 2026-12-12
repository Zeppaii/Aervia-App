import 'dart:js_interop';

@JS('navigator.locks')
external _BrowserLocks get _locks;

extension type _BrowserLocks(JSObject _) implements JSObject {
  external JSPromise<JSAny?> request(String name, JSFunction callback);
}

// The browser holds this origin-wide lock until the callback's promise settles.
Future<T> withCheckoutLock<T>(Future<T> Function() transaction) async {
  late Future<T> result;
  await _locks
      .request(
        'aervia.demo.checkout.v1',
        ((JSAny? lock) {
          result = Future.sync(transaction);
          return result
              .then<JSAny?>(
                (_) => null,
                onError: (Object _, StackTrace _) => null,
              )
              .toJS;
        }).toJS,
      )
      .toDart;
  return result;
}
