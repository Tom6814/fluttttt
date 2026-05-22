class BiuState {
  const BiuState({
    required this.ready,
    required this.stage,
    required this.error,
    required this.proxy,
    required this.apiRoute,
    required this.userId,
    required this.tokenExists,
  });

  final bool ready;
  final String stage;
  final String error;
  final String proxy;
  final String apiRoute;
  final String userId;
  final bool tokenExists;

  factory BiuState.fromApi(Map<String, dynamic> json) {
    final msg = (json['msg'] as Map?)?.cast<String, dynamic>() ?? const {};
    return BiuState(
      ready: msg['ready'] == true,
      stage: (msg['stage'] ?? '').toString(),
      error: (msg['error'] ?? '').toString(),
      proxy: (msg['proxy'] ?? '').toString(),
      apiRoute: (msg['api_route'] ?? '').toString(),
      userId: (msg['user_id'] ?? '').toString(),
      tokenExists: msg['token_exists'] == true,
    );
  }
}

