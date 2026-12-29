import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shed_app/data/api_client.dart';
import 'package:shed_app/data/api_mappers.dart';
import 'package:shed_app/data/models.dart';

class _StubAdapter implements HttpClientAdapter {
  _StubAdapter(this.handler);

  final ResponseBody Function(RequestOptions options) handler;
  RequestOptions? lastRequest;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    lastRequest = options;
    return handler(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _jsonBody(Object body, {int statusCode = 200}) {
  return ResponseBody.fromString(
    jsonEncode(body),
    statusCode,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

void main() {
  test('ApiClient injects Bearer token and unwraps {success, data} envelope', () async {
    final adapter = _StubAdapter((_) => _jsonBody({
          'success': true,
          'data': {'id': 'u1', 'role': 'ADMIN', 'name': 'SheD Admin'},
        }));

    final client = ApiClient(
      baseUrl: 'https://api.example.test',
      tokenProvider: () async => 'firebase-id-token-xyz',
      adapter: adapter,
    );

    final data = await client.get('/v1/me') as Map<String, dynamic>;
    expect(adapter.lastRequest?.headers['Authorization'], 'Bearer firebase-id-token-xyz');
    expect(ApiMappers.userFromJson(data).role, Role.admin);
  });

  test('ApiClient maps backend error envelope to RepositoryException', () async {
    final adapter = _StubAdapter((_) => _jsonBody(
          {
            'success': false,
            'error': {'code': 'OUT_OF_ZONE', 'message': 'Pin outside 6 km radius'},
          },
          statusCode: 400,
        ));

    final client = ApiClient(
      baseUrl: 'https://api.example.test',
      adapter: adapter,
    );

    await expectLater(
      () => client.post('/v1/orders/quote', data: {'dropLat': 25.0}),
      throwsA(
        isA<RepositoryException>()
            .having((e) => e.code, 'code', 'OUT_OF_ZONE')
            .having((e) => e.message, 'message', 'Pin outside 6 km radius'),
      ),
    );
  });

  test('ApiMappers parses Prisma-shaped order JSON with integer paise & Decimal string', () {
    final order = ApiMappers.orderFromJson({
      'id': 'ord-42',
      'orderNo': 42,
      'customerId': 'cust-1',
      'customerPhone': '9876543210',
      'vendorId': 'v-1',
      'vendor': {'name': 'Sherghati Spice Dhaba'},
      'idempotencyKey': 'idem-42',
      'status': 'OUT_FOR_DELIVERY',
      'paymentMethod': 'COD',
      'paymentStatus': 'PENDING',
      'dropLat': 24.5608,
      'dropLng': 84.7968,
      'landmark': 'Near NH19 Chowk',
      'distanceKm': '2.45', // Prisma Decimal serialized as string
      'etaMinMins': 30,
      'etaMaxMins': 40,
      'deliveryOtp': '4821',
      'itemTotalPaise': 18000,
      'deliveryFeePaise': 2500,
      'codFeePaise': 600,
      'totalPaise': 21100,
      'createdAt': '2026-12-29T10:00:00.000Z',
      'items': [
        {
          'variantId': 'var-1',
          'nameSnapshot': 'Paneer Butter Masala',
          'variantSnapshot': 'Full',
          'priceSnapshot': 18000,
          'quantity': 1,
        },
      ],
      'history': [
        {'status': 'PENDING', 'createdAt': '2026-12-29T10:00:00.000Z'},
        {'status': 'OUT_FOR_DELIVERY', 'createdAt': '2026-12-29T10:20:00.000Z'},
      ],
    });

    expect(order.vendorName, 'Sherghati Spice Dhaba');
    expect(order.status, OrderStatus.outForDelivery);
    expect(order.distanceKm, 2.45);
    expect(order.totalPaise, 21100);
    expect(order.items.single.lineTotalPaise, 18000);
    expect(order.history.length, 2);
  });

  test('ApiMappers rejects malformed integer paise fields', () {
    expect(
      () => ApiMappers.variantFromJson({
        'id': 'v1',
        'label': 'Full',
        'pricePaise': 19.5, // float must not silently pass as integer paise
      }),
      throwsA(isA<RepositoryException>()),
    );
  });
}

