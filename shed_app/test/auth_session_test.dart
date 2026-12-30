import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shed_app/data/api_client.dart';
import 'package:shed_app/data/auth_service.dart';
import 'package:shed_app/data/models.dart';
import 'package:shed_app/data/repository.dart';
import 'package:shed_app/features/auth/session.dart';
import 'package:shed_app/features/cart/cart_controller.dart';

class _FakeAuth implements AuthService {
  _FakeAuth({this.signedIn = false, this.picksAccount = true});

  bool signedIn;
  final bool picksAccount;

  @override
  bool get isConfigured => true;
  @override
  Future<bool> init() async => signedIn;
  @override
  Future<bool> signInWithGoogle() async => signedIn = picksAccount;
  @override
  Future<void> signOut() async => signedIn = false;
  @override
  Future<String?> idToken() async => signedIn ? 'token-1' : null;
}

class _Backend implements HttpClientAdapter {
  _Backend(this.status, this.body);

  final int status;
  final Map<String, dynamic>? body; // null = server unreachable
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? _, Future<void>? _) async {
    requests.add(o);
    if (body == null) throw DioException.connectionError(requestOptions: o, reason: 'down');
    return ResponseBody.fromString(jsonEncode(body), status, headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    });
  }

  @override
  void close({bool force = false}) {}
}

final _ok = {
  'success': true,
  'data': {'id': 'u1', 'role': 'RIDER', 'email': 'r@example.com', 'name': 'R', 'phone': null},
};

ProviderContainer _container(_FakeAuth auth, _Backend backend) {
  final c = ProviderContainer(overrides: [
    authServiceProvider.overrideWithValue(auth),
    apiClientProvider.overrideWithValue(
      ApiClient(baseUrl: 'http://test', tokenProvider: auth.idToken, adapter: backend),
    ),
  ]);
  addTearDown(c.dispose);
  return c;
}

void main() {
  test('Google sign-in sends the token and takes the role from the server', () async {
    final backend = _Backend(200, _ok);
    final c = _container(_FakeAuth(), backend);
    await c.read(sessionProvider.notifier).signInWithGoogle();

    expect(backend.requests.single.path, '/v1/auth/session');
    expect(backend.requests.single.headers['Authorization'], 'Bearer token-1');
    expect(c.read(sessionProvider)?.role, Role.rider);
    expect(c.read(authStatusProvider).busy, isFalse);
  });

  test('closing the Google window is not an error', () async {
    final backend = _Backend(200, _ok);
    final c = _container(_FakeAuth(picksAccount: false), backend);
    await c.read(sessionProvider.notifier).signInWithGoogle();

    expect(backend.requests, isEmpty);
    expect(c.read(sessionProvider), isNull);
    expect(c.read(authStatusProvider).error, isNull);
  });

  test('a disabled account is signed out and shown the reason', () async {
    final auth = _FakeAuth();
    final c = _container(auth, _Backend(403, {
      'success': false,
      'error': {'code': 'ACCOUNT_DISABLED', 'message': 'This account is disabled.'},
    }));
    await c.read(sessionProvider.notifier).signInWithGoogle();

    expect(c.read(sessionProvider), isNull);
    expect(auth.signedIn, isFalse);
    expect(c.read(authStatusProvider).error, 'This account is disabled.');
  });

  test('restore keeps the Google session when the server is unreachable', () async {
    final auth = _FakeAuth(signedIn: true);
    final c = _container(auth, _Backend(0, null));
    await c.read(sessionProvider.notifier).restore();

    expect(c.read(sessionProvider), isNull);
    expect(auth.signedIn, isTrue);
    expect(c.read(authStatusProvider).error, isNotNull);
  });

  test("signing out clears the user's cart", () async {
    final c = _container(_FakeAuth(signedIn: true), _Backend(200, _ok));
    await c.read(sessionProvider.notifier).restore();
    const v = Variant('v', '1kg', 1000);
    c.read(cartProvider.notifier).add(
          const Product(id: 'a', vendorId: 's', name: 'A', description: '', variants: [v]),
          v,
        );
    expect(c.read(cartProvider).count, 1);

    await c.read(sessionProvider.notifier).signOut();
    expect(c.read(sessionProvider), isNull);
    expect(c.read(cartProvider).count, 0);
  });
}
