class KvStore {
  static final Map<String, String> _mem = {};

  String? get(String key) => _mem[key];

  Future<void> set(String key, String value) async {
    _mem[key] = value;
  }

  Future<void> remove(String key) async {
    _mem.remove(key);
  }
}

