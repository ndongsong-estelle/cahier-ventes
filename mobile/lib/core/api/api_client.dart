import 'package:dio/dio.dart';
import 'package:uuid/uuid.dart';

/// Erreur réseau ou serveur, avec le code stable renvoyé par l'API.
class ApiException implements Exception {
  ApiException({
    this.status,
    this.code,
    this.message,
    this.data,
    this.requestId,
  });

  final int? status;
  final String? code;
  final String? message;
  final Map<String, dynamic>? data;

  /// Identifiant de la requête (X-Request-Id), le même que dans les journaux du serveur.
  final String? requestId;

  /// Pas de réseau ou serveur injoignable.
  bool get isNetwork => status == null;

  @override
  String toString() => 'ApiException($status, $code, $message)';
}

typedef TokenReader = Future<String?> Function();

/// Client HTTP unique. Ajoute le token, retient l'heure du serveur, signale les 401.
class ApiClient {
  ApiClient({
    required String baseUrl,
    required TokenReader token,
    this.onServerTime,
    this.onUnauthorized,
    this.onServerError,
    this.headers,
    HttpClientAdapter? adapter,
  }) : dio = Dio(
         BaseOptions(
           baseUrl: baseUrl,
           connectTimeout: const Duration(seconds: 15),
           receiveTimeout: const Duration(seconds: 30),
           headers: {'Accept': 'application/json'},
         ),
       ) {
    if (adapter != null) dio.httpClientAdapter = adapter;
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final t = await token();
          if (t != null) options.headers['Authorization'] = 'Bearer $t';
          // Relie la requête aux journaux du serveur et au rapport d'erreur éventuel.
          options.headers['X-Request-Id'] = const Uuid().v4();
          options.headers.addAll(headers?.call() ?? const {});
          handler.next(options);
        },
        onResponse: (response, handler) {
          _readServerTime(response.data);
          handler.next(response);
        },
        onError: (error, handler) {
          final r = error.response;
          if (r != null) _readServerTime(r.data);
          if (r?.statusCode == 401 &&
              error.requestOptions.headers.containsKey('Authorization')) {
            onUnauthorized?.call();
          }
          final status = r?.statusCode ?? 0;
          if (status >= 500 && error.requestOptions.path != clientErrorsPath) {
            onServerError?.call(
              ApiException(
                status: status,
                message:
                    '${error.requestOptions.method} ${error.requestOptions.path} → $status',
                requestId: _requestId(error.requestOptions, r),
              ),
              error.stackTrace,
            );
          }
          handler.next(error);
        },
      ),
    );
  }

  final Dio dio;
  void Function(DateTime serverTime)? onServerTime;
  void Function()? onUnauthorized;

  /// Route des rapports d'erreur : jamais signalée elle-même (pas de boucle).
  static const clientErrorsPath = '/client-errors';

  /// Erreur 5xx : signalée au rapporteur d'erreurs (jamais pour son propre envoi).
  void Function(ApiException error, StackTrace stack)? onServerError;

  /// En-têtes ajoutés à chaque requête (version de l'app, langue...).
  Map<String, String> Function()? headers;

  static String? _requestId(RequestOptions o, Response<Object?>? r) =>
      r?.headers.value('x-request-id') ?? o.headers['X-Request-Id'] as String?;

  void _readServerTime(Object? data) {
    if (data is Map && data['server_time'] is String) {
      final t = DateTime.tryParse(data['server_time'] as String);
      if (t != null) onServerTime?.call(t);
    }
  }

  Future<Map<String, dynamic>> get(String path) =>
      _send(() => dio.get<Object>(path));

  Future<Map<String, dynamic>> post(String path, [Object? body]) =>
      _send(() => dio.post<Object>(path, data: body));

  Future<Map<String, dynamic>> patch(String path, [Object? body]) =>
      _send(() => dio.patch<Object>(path, data: body));

  Future<Map<String, dynamic>> put(String path, [Object? body]) =>
      _send(() => dio.put<Object>(path, data: body));

  /// Envoi d'un fichier (photo, logo) en multipart.
  Future<Map<String, dynamic>> upload(
    String path, {
    required String field,
    required String filePath,
    Map<String, Object?> fields = const {},
  }) async {
    final form = FormData.fromMap({
      ...fields,
      field: await MultipartFile.fromFile(filePath),
    });
    return _send(() => dio.post<Object>(path, data: form));
  }

  Future<Map<String, dynamic>> delete(String path, [Object? body]) =>
      _send(() => dio.delete<Object>(path, data: body));

  Future<List<int>> getBytes(String path) async {
    try {
      final r = await dio.get<List<int>>(
        path,
        options: Options(responseType: ResponseType.bytes),
      );
      return r.data ?? const [];
    } on DioException catch (e) {
      throw ApiException(status: e.response?.statusCode);
    }
  }

  Future<Map<String, dynamic>> _send(
    Future<Response<Object>> Function() call,
  ) async {
    try {
      final r = await call();
      final data = r.data;
      return data is Map<String, dynamic> ? data : <String, dynamic>{};
    } on DioException catch (e) {
      final r = e.response;
      if (r == null) throw ApiException();
      final data = r.data is Map<String, dynamic>
          ? r.data as Map<String, dynamic>
          : null;
      throw ApiException(
        status: r.statusCode,
        code: data?['code'] as String?,
        message: data?['message'] as String?,
        data: data,
        requestId: _requestId(e.requestOptions, r),
      );
    }
  }
}
