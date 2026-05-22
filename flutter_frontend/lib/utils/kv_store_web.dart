import 'dart:html' as html;

class KvStore {
  String? get(String key) => html.window.localStorage[key];

  Future<void> set(String key, String value) async {
    html.window.localStorage[key] = value;
  }

  Future<void> remove(String key) async {
    html.window.localStorage.remove(key);
  }
}

