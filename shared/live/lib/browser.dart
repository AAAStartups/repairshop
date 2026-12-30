import 'dart:js_interop';

@JS('fixilexPush')
external JSPromise<JSString> _push(JSString action, JSString key);
@JS('fixilexPosition')
external JSPromise<JSString> _position();
Future<String> push(String action, String key) async =>
    (await _push(action.toJS, key.toJS).toDart).toDart;
Future<String> position() async => (await _position().toDart).toDart;
