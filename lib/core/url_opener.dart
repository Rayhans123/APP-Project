import 'url_opener_stub.dart'
    if (dart.library.js_interop) 'url_opener_web.dart' as impl;

Future<void> openUrl(String url) => impl.openUrl(url);
