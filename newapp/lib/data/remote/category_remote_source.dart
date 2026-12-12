import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:newapp/core/config/api_config.dart';
import 'package:newapp/domain/models/category.dart';

class RemoteApiException implements Exception {
  final int? statusCode;
  final String message;

  const RemoteApiException({
    this.statusCode,
    required this.message,
  });

  bool get isClientError =>
      statusCode != null && statusCode! >= 400 && statusCode! < 500;

  bool get isNotFound => statusCode == 404;

  bool get isServerError => statusCode != null && statusCode! >= 500;

  @override
  String toString() =>
      'RemoteApiException(statusCode: $statusCode, message: $message)';
}

abstract class CategoryRemoteSource {
  Future<List<Category>> fetchAll();
  Future<Category?> fetchById(String id);
  Future<Category> create(Category category);
  Future<Category> update(Category category);
  Future<void> delete(String id);
}

class HttpCategoryRemoteSource implements CategoryRemoteSource {
  final http.Client _client;
  final String _baseUrl;
  final Duration _timeout;

  HttpCategoryRemoteSource({
    http.Client? client,
    String? baseUrl,
    Duration timeout = const Duration(seconds: 10),
  })  : _client = client ?? http.Client(),
        _baseUrl = baseUrl ?? ApiConfig.baseUrl,
        _timeout = timeout;

  Map<String, String> get _headers => const <String, String>{
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      };

  Uri _listUri() => Uri.parse('$_baseUrl${ApiConfig.categoriesEndpoint}');

  Uri _itemUri(String id) =>
      Uri.parse('$_baseUrl${ApiConfig.categoriesEndpoint}/$id');

  @override
  Future<List<Category>> fetchAll() async {
    final response = await _runRequest(
      () => _client.get(_listUri(), headers: _headers),
    );
    _ensureSuccess(response);

    if (response.body.trim().isEmpty) {
      return <Category>[];
    }

    final decoded = jsonDecode(response.body);
    final List<dynamic> items;
    if (decoded is List) {
      items = decoded;
    } else if (decoded is Map<String, dynamic> && decoded['data'] is List) {
      items = decoded['data'] as List<dynamic>;
    } else {
      throw const RemoteApiException(
        message: 'Unexpected response format while fetching categories.',
      );
    }

    return items
        .whereType<Map>()
        .map((raw) => Category.fromJson(Map<String, dynamic>.from(raw)))
        .map((c) => c.copyWith(syncStatus: SyncStatus.synced))
        .toList();
  }

  @override
  Future<Category?> fetchById(String id) async {
    final response = await _runRequest(
      () => _client.get(_itemUri(id), headers: _headers),
    );

    if (response.statusCode == 404) {
      return null;
    }
    _ensureSuccess(response);

    if (response.body.trim().isEmpty) {
      return null;
    }

    final decoded = jsonDecode(response.body);
    final Map<String, dynamic> map = _extractObjectMap(decoded);
    return Category.fromJson(map).copyWith(syncStatus: SyncStatus.synced);
  }

  @override
  Future<Category> create(Category category) async {
    final response = await _runRequest(
      () => _client.post(
        _listUri(),
        headers: _headers,
        body: jsonEncode(category.toRemoteJson()),
      ),
    );
    _ensureSuccess(response);

    if (response.body.trim().isEmpty) {
      return category.copyWith(syncStatus: SyncStatus.synced);
    }

    final decoded = jsonDecode(response.body);
    final map = _extractObjectMap(decoded);
    return Category.fromJson(map).copyWith(syncStatus: SyncStatus.synced);
  }

  @override
  Future<Category> update(Category category) async {
    final response = await _runRequest(
      () => _client.put(
        _itemUri(category.id),
        headers: _headers,
        body: jsonEncode(category.toRemoteJson()),
      ),
    );
    _ensureSuccess(response);

    if (response.body.trim().isEmpty) {
      return category.copyWith(syncStatus: SyncStatus.synced);
    }

    final decoded = jsonDecode(response.body);
    final map = _extractObjectMap(decoded);
    return Category.fromJson(map).copyWith(syncStatus: SyncStatus.synced);
  }

  @override
  Future<void> delete(String id) async {
    final response = await _runRequest(
      () => _client.delete(_itemUri(id), headers: _headers),
    );
    _ensureSuccess(response);
  }

  Future<http.Response> _runRequest(
    Future<http.Response> Function() request,
  ) async {
    try {
      return await request().timeout(_timeout);
    } on TimeoutException {
      throw const RemoteApiException(
        message: 'Request timed out while contacting server.',
      );
    } on SocketException catch (e) {
      throw RemoteApiException(
        message: 'Network unreachable: ${e.message}',
      );
    } on http.ClientException catch (e) {
      throw RemoteApiException(
        message: 'HTTP client error: ${e.message}',
      );
    }
  }

  void _ensureSuccess(http.Response response) {
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return;
    }
    throw RemoteApiException(
      statusCode: response.statusCode,
      message: _extractErrorMessage(response),
    );
  }

  Map<String, dynamic> _extractObjectMap(dynamic decoded) {
    if (decoded is Map<String, dynamic>) {
      if (decoded['data'] is Map) {
        return Map<String, dynamic>.from(decoded['data'] as Map);
      }
      return decoded;
    }
    if (decoded is Map) {
      return Map<String, dynamic>.from(decoded);
    }
    throw const RemoteApiException(
      message: 'Unexpected response payload format from server.',
    );
  }

  String _extractErrorMessage(http.Response response) {
    if (response.body.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(response.body);
        if (decoded is Map && decoded['message'] != null) {
          return decoded['message'].toString();
        }
        if (decoded is Map && decoded['error'] != null) {
          return decoded['error'].toString();
        }
      } catch (_) {
        // Ignore JSON parse issues on error bodies.
      }
    }
    return 'Server responded with HTTP ${response.statusCode}';
  }
}
