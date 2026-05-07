import 'dart:convert';

import 'package:http/http.dart' as http;

const String kCurrentProfileId = 'avery-lin';

typedef AuthTokenProvider = String? Function();

class CircaApi {
  static const String _baseUrl = String.fromEnvironment(
    'CIRCA_API_BASE_URL',
    defaultValue: 'http://localhost:8787',
  );

  final http.Client _client;
  final AuthTokenProvider? _authTokenProvider;

  CircaApi({http.Client? client, AuthTokenProvider? authTokenProvider})
    : _client = client ?? http.Client(),
      _authTokenProvider = authTokenProvider;

  Map<String, String> _headers({bool json = false, bool auth = false}) {
    final headers = <String, String>{};
    if (json) headers['content-type'] = 'application/json';
    final token = _authTokenProvider?.call();
    if (auth && (token == null || token.isEmpty)) {
      throw const CircaApiException('Sign in to continue', 401);
    }
    if (token != null && token.isNotEmpty) {
      headers['authorization'] = 'Bearer $token';
    }
    return headers;
  }

  Uri _uri(String path, [Map<String, String?> query = const {}]) {
    final base = Uri.parse(_baseUrl);
    final cleanPath = path.startsWith('/') ? path.substring(1) : path;
    final normalizedBasePath = base.path.endsWith('/')
        ? base.path
        : '${base.path}/';
    final filteredQuery = <String, String>{};
    for (final entry in query.entries) {
      final value = entry.value;
      if (value != null && value.isNotEmpty) {
        filteredQuery[entry.key] = value;
      }
    }
    return base.replace(
      path: '$normalizedBasePath$cleanPath',
      queryParameters: filteredQuery.isEmpty ? null : filteredQuery,
    );
  }

  Future<List<CircaPost>> fetchPosts({
    String? type,
    String? query,
    double? lat,
    double? lng,
    double? radiusMiles,
    String? ownerId,
    String? likedBy,
  }) async {
    final response = await _client.get(
      _uri('/posts', {
        'type': type,
        'q': query,
        'lat': lat?.toString(),
        'lng': lng?.toString(),
        'radiusMiles': radiusMiles?.toString(),
        'ownerId': ownerId,
        'likedBy': likedBy,
      }),
    );
    final json = _decode(response);
    final items = json['items'];
    if (items is! List) return const [];
    return items
        .whereType<Map<String, dynamic>>()
        .map(CircaPost.fromJson)
        .toList();
  }

  Future<CircaPost> fetchPost(String id) async {
    final response = await _client.get(_uri('/posts/$id'));
    final json = _decode(response);
    return CircaPost.fromJson(json['item'] as Map<String, dynamic>);
  }

  Future<CircaPost> createPost({
    required String title,
    required String type,
    required String description,
    required int expiresInDays,
    String? address,
    String? location,
    double? lat,
    double? lng,
    String? displayTime,
    String? host,
    String? price,
    String? rateAmount,
    String? rateDetail,
    String? phone,
    String? email,
    String? chat,
    List<String> images = const [],
  }) async {
    final response = await _client.post(
      _uri('/posts'),
      headers: _headers(json: true, auth: true),
      body: jsonEncode({
        'title': title,
        'type': type,
        'description': description,
        'expiresInDays': expiresInDays,
        'address': address,
        'location': location,
        'lat': lat,
        'lng': lng,
        'displayTime': displayTime,
        'host': host,
        'price': price,
        'rateAmount': rateAmount,
        'rateDetail': rateDetail,
        'phone': phone,
        'email': email,
        'chat': chat,
        'images': images,
      }),
    );
    final json = _decode(response);
    return CircaPost.fromJson(json['item'] as Map<String, dynamic>);
  }

  Future<void> likePost(String postId, {String statusLabel = 'Liked'}) async {
    final response = await _client.post(
      _uri('/posts/$postId/like'),
      headers: _headers(json: true, auth: true),
      body: jsonEncode({'statusLabel': statusLabel}),
    );
    _decode(response);
  }

  Future<void> unlikePost(String postId) async {
    final response = await _client.delete(
      _uri('/posts/$postId/like'),
      headers: _headers(auth: true),
    );
    _decode(response);
  }

  Future<CircaPost> updatePost(
    String postId,
    Map<String, Object?> fields,
  ) async {
    final response = await _client.patch(
      _uri('/posts/$postId'),
      headers: _headers(json: true, auth: true),
      body: jsonEncode(fields),
    );
    final json = _decode(response);
    return CircaPost.fromJson(json['item'] as Map<String, dynamic>);
  }

  Future<void> deletePost(String postId) async {
    final response = await _client.delete(
      _uri('/posts/$postId'),
      headers: _headers(auth: true),
    );
    _decode(response);
  }

  Future<void> attachPostImage({
    required String postId,
    required String url,
    String? storagePath,
  }) async {
    final response = await _client.post(
      _uri('/posts/$postId/images'),
      headers: _headers(json: true, auth: true),
      body: jsonEncode({'url': url, 'storagePath': storagePath}),
    );
    _decode(response);
  }

  Future<CircaProfile> fetchMe() async {
    final response = await _client.get(
      _uri('/me'),
      headers: _headers(auth: true),
    );
    final json = _decode(response);
    return CircaProfile.fromJson(json['item'] as Map<String, dynamic>);
  }

  Future<CircaProfile> fetchProfile(String id) async {
    final response = await _client.get(_uri('/profiles/$id'));
    final json = _decode(response);
    return CircaProfile.fromJson(json['item'] as Map<String, dynamic>);
  }

  Future<List<CircaPost>> fetchProfilePosts(String id, {String? status}) async {
    final response = await _client.get(
      _uri('/profiles/$id/posts', {'status': status}),
    );
    final json = _decode(response);
    final items = json['items'];
    if (items is! List) return const [];
    return items
        .whereType<Map<String, dynamic>>()
        .map(CircaPost.fromJson)
        .toList();
  }

  Future<List<CircaLike>> fetchProfileLikes(String id, {String? status}) async {
    final response = await _client.get(
      _uri('/profiles/$id/likes', {'status': status}),
    );
    final json = _decode(response);
    final items = json['items'];
    if (items is! List) return const [];
    return items
        .whereType<Map<String, dynamic>>()
        .map(CircaLike.fromJson)
        .toList();
  }

  Map<String, dynamic> _decode(http.Response response) {
    final body = response.body.isEmpty
        ? <String, dynamic>{}
        : jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final message = body['error']?.toString() ?? 'API request failed';
      throw CircaApiException(message, response.statusCode);
    }
    return body;
  }
}

class CircaApiException implements Exception {
  final String message;
  final int statusCode;

  const CircaApiException(this.message, this.statusCode);

  @override
  String toString() => '$message ($statusCode)';
}

class CircaProfile {
  final String id;
  final String displayName;
  final String handle;
  final String? avatarUrl;
  final String? joinedLabel;
  final int? postCount;
  final int? likeCount;

  const CircaProfile({
    required this.id,
    required this.displayName,
    required this.handle,
    this.avatarUrl,
    this.joinedLabel,
    this.postCount,
    this.likeCount,
  });

  factory CircaProfile.fromJson(Map<String, dynamic> json) {
    return CircaProfile(
      id: json['id']?.toString() ?? '',
      displayName: json['displayName']?.toString() ?? 'Avery Lin',
      handle: json['handle']?.toString() ?? 'averylin',
      avatarUrl: json['avatarUrl']?.toString(),
      joinedLabel: json['joinedLabel']?.toString(),
      postCount: json['postCount'] is int ? json['postCount'] as int : null,
      likeCount: json['likeCount'] is int ? json['likeCount'] as int : null,
    );
  }
}

class CircaPost {
  final String id;
  final String title;
  final String type;
  final String description;
  final String address;
  final String? location;
  final double? lat;
  final double? lng;
  final String displayTime;
  final String host;
  final String? price;
  final String? rateAmount;
  final String? rateDetail;
  final String? phone;
  final String? email;
  final String? chat;
  final String status;
  final List<String> images;
  final CircaProfile? profile;

  const CircaPost({
    required this.id,
    required this.title,
    required this.type,
    required this.description,
    required this.address,
    this.location,
    this.lat,
    this.lng,
    required this.displayTime,
    required this.host,
    this.price,
    this.rateAmount,
    this.rateDetail,
    this.phone,
    this.email,
    this.chat,
    required this.status,
    required this.images,
    this.profile,
  });

  factory CircaPost.fromJson(Map<String, dynamic> json) {
    return CircaPost(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      type: json['type']?.toString() ?? 'General',
      description: json['description']?.toString() ?? '',
      address: json['address']?.toString() ?? 'Address shared in post',
      location: json['location']?.toString(),
      lat: _asDouble(json['lat']),
      lng: _asDouble(json['lng']),
      displayTime: json['displayTime']?.toString() ?? 'Active now',
      host: json['host']?.toString() ?? 'Circa Community',
      price: json['price']?.toString(),
      rateAmount: json['rateAmount']?.toString(),
      rateDetail: json['rateDetail']?.toString(),
      phone: json['phone']?.toString(),
      email: json['email']?.toString(),
      chat: json['chat']?.toString(),
      status: json['status']?.toString() ?? 'active',
      images: (json['images'] is List)
          ? (json['images'] as List).whereType<String>().toList()
          : const [],
      profile: json['profile'] is Map<String, dynamic>
          ? CircaProfile.fromJson(json['profile'] as Map<String, dynamic>)
          : null,
    );
  }
}

class CircaLike {
  final String status;
  final CircaPost post;

  const CircaLike({required this.status, required this.post});

  factory CircaLike.fromJson(Map<String, dynamic> json) {
    return CircaLike(
      status: json['status']?.toString() ?? 'Liked',
      post: CircaPost.fromJson(json['post'] as Map<String, dynamic>),
    );
  }
}

double? _asDouble(Object? value) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value);
  return null;
}
