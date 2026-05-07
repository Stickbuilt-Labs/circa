import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

const String kFirebaseWebApiKey = String.fromEnvironment(
  'FIREBASE_WEB_API_KEY',
);

class CircaAuthController extends ChangeNotifier {
  static const _sessionKey = 'circa_auth_session';

  CircaAuthSession? _session;
  bool _isLoading = true;

  CircaAuthSession? get session => _session;
  bool get isLoading => _isLoading;
  bool get isSignedIn => _session != null && !_session!.isExpired;
  String? get idToken => isSignedIn ? _session!.idToken : null;
  bool get isConfigured => kFirebaseWebApiKey.isNotEmpty;

  Future<void> restore() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_sessionKey);
    if (raw != null) {
      try {
        final json = jsonDecode(raw) as Map<String, dynamic>;
        final session = CircaAuthSession.fromJson(json);
        if (!session.isExpired) {
          _session = session;
        }
      } catch (_) {
        await prefs.remove(_sessionKey);
      }
    }
    _isLoading = false;
    notifyListeners();
  }

  Future<void> signIn({required String email, required String password}) async {
    await _authenticate(
      path: 'accounts:signInWithPassword',
      email: email,
      password: password,
    );
  }

  Future<void> createAccount({
    required String email,
    required String password,
  }) async {
    await _authenticate(
      path: 'accounts:signUp',
      email: email,
      password: password,
    );
  }

  Future<void> signOut() async {
    _session = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_sessionKey);
    notifyListeners();
  }

  Future<void> _authenticate({
    required String path,
    required String email,
    required String password,
  }) async {
    if (!isConfigured) {
      throw const CircaAuthException('Firebase Auth is not configured.');
    }
    final uri = Uri.https('identitytoolkit.googleapis.com', '/v1/$path', {
      'key': kFirebaseWebApiKey,
    });
    final response = await http.post(
      uri,
      headers: {'content-type': 'application/json'},
      body: jsonEncode({
        'email': email,
        'password': password,
        'returnSecureToken': true,
      }),
    );
    final json = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final message =
          (json['error'] is Map ? json['error']['message'] : null)
              ?.toString() ??
          'Authentication failed.';
      throw CircaAuthException(_friendlyAuthMessage(message));
    }
    final expiresIn = int.tryParse(json['expiresIn']?.toString() ?? '') ?? 3600;
    final session = CircaAuthSession(
      idToken: json['idToken']?.toString() ?? '',
      refreshToken: json['refreshToken']?.toString() ?? '',
      localId: json['localId']?.toString() ?? '',
      email: json['email']?.toString() ?? email,
      expiresAt: DateTime.now().add(Duration(seconds: expiresIn - 60)),
    );
    _session = session;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_sessionKey, jsonEncode(session.toJson()));
    notifyListeners();
  }
}

class CircaAuthSession {
  final String idToken;
  final String refreshToken;
  final String localId;
  final String email;
  final DateTime expiresAt;

  const CircaAuthSession({
    required this.idToken,
    required this.refreshToken,
    required this.localId,
    required this.email,
    required this.expiresAt,
  });

  bool get isExpired => DateTime.now().isAfter(expiresAt);

  Map<String, dynamic> toJson() {
    return {
      'idToken': idToken,
      'refreshToken': refreshToken,
      'localId': localId,
      'email': email,
      'expiresAt': expiresAt.toIso8601String(),
    };
  }

  factory CircaAuthSession.fromJson(Map<String, dynamic> json) {
    return CircaAuthSession(
      idToken: json['idToken']?.toString() ?? '',
      refreshToken: json['refreshToken']?.toString() ?? '',
      localId: json['localId']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      expiresAt:
          DateTime.tryParse(json['expiresAt']?.toString() ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
    );
  }
}

class CircaAuthException implements Exception {
  final String message;

  const CircaAuthException(this.message);

  @override
  String toString() => message;
}

String _friendlyAuthMessage(String message) {
  switch (message) {
    case 'EMAIL_EXISTS':
      return 'That email already has an account.';
    case 'EMAIL_NOT_FOUND':
    case 'INVALID_PASSWORD':
    case 'INVALID_LOGIN_CREDENTIALS':
      return 'Email or password is incorrect.';
    case 'WEAK_PASSWORD : Password should be at least 6 characters':
      return 'Password should be at least 6 characters.';
    default:
      return message.replaceAll('_', ' ').toLowerCase();
  }
}
