import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:image_picker/image_picker.dart' show XFile;
import 'models.dart';

/// Any failed call. [fields] holds Laravel validation messages by input name.
class ApiException implements Exception {
  ApiException(this.message, {this.status = 0, this.fields = const {}});
  final String message;
  final int status;
  final Map<String, String> fields;
  bool get offline => status == 0;
  @override
  String toString() => message;
}

/// One request in, JSON out. The live API and the sample backend both implement
/// this, so every screen and repository is identical in the two modes.
abstract class Transport {
  Future<Json> send(String method, String path, {Json? query, Json? body, XFile? file, Uint8List? bytes, String? token});
}

class ApiClient {
  ApiClient(this.transport);
  final Transport transport;
  String? token;

  /// Called when the server says the login is no longer valid.
  void Function()? onLoggedOut;

  Future<Json> _go(String m, String p, {Json? query, Json? body, XFile? file, Uint8List? bytes}) async {
    try {
      return await transport.send(m, p, query: query, body: body, file: file, bytes: bytes, token: token);
    } on ApiException catch (e) {
      if (e.status == 401 && token != null) onLoggedOut?.call();
      rethrow;
    }
  }

  Future<Json> get(String p, [Json? query]) => _go('GET', p, query: query);
  Future<Json> post(String p, [Json? body]) => _go('POST', p, body: body);
  Future<Json> put(String p, [Json? body]) => _go('PUT', p, body: body);
  Future<Json> patch(String p, [Json? body]) => _go('PATCH', p, body: body);
  Future<Json> delete(String p) => _go('DELETE', p);
  Future<Json> upload(String p, XFile f, [Json? body]) => _go('POST', p, body: body, file: f);
  Future<Json> putBytes(String p, Uint8List b, [Json? query]) => _go('PUT', p, query: query, bytes: b);
}

/// Talks to the Laravel API.
class HttpTransport implements Transport {
  HttpTransport(String baseUrl, {Dio? dio})
      : _dio = dio ?? Dio(BaseOptions(baseUrl: baseUrl, connectTimeout: const Duration(seconds: 20), receiveTimeout: const Duration(seconds: 40)));
  final Dio _dio;

  @override
  Future<Json> send(String method, String path, {Json? query, Json? body, XFile? file, Uint8List? bytes, String? token}) async {
    Object? data = body;
    if (bytes != null) {
      data = Stream.fromIterable([bytes]);
    } else if (file != null) {
      final length = await file.length();
      data = FormData.fromMap({...?body, 'file': MultipartFile.fromStream(file.openRead, length, filename: file.name)});
    }
    try {
      final r = await _dio.request<dynamic>(
        path,
        data: data,
        queryParameters: query?..removeWhere((_, v) => v == null || v == ''),
        options: Options(method: method, headers: {
          'Accept': 'application/json',
          if (token != null) 'Authorization': 'Bearer $token',
          if (bytes != null) 'Content-Length': bytes.length,
          if (bytes != null) 'Content-Type': 'application/octet-stream',
        }),
      );
      final d = r.data;
      return d is Map ? Map<String, dynamic>.from(d) : <String, dynamic>{};
    } on DioException catch (e) {
      final r = e.response;
      if (r == null) throw ApiException('No internet connection. Check it and try again.');
      final d = r.data;
      final errors = <String, String>{};
      if (d is Map && d['errors'] is Map) {
        (d['errors'] as Map).forEach((k, v) => errors['$k'] = v is List && v.isNotEmpty ? '${v.first}' : '$v');
      }
      final server = d is Map && d['message'] is String && r.statusCode! < 500 ? d['message'] as String : null;
      throw ApiException(server ?? 'Something went wrong. Please try again.', status: r.statusCode ?? 500, fields: errors);
    }
  }
}
