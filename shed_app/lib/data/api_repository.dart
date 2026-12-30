import 'api_client.dart';
import 'api_mappers.dart';
import 'models.dart';
import 'repository.dart';

/// Production `ShedRepository` backed by the Fastify REST API.
///
/// Activated when building with `--dart-define=DEMO_MODE=false`.
/// The matching routes are in `shed-backend/src/routes/`.
class ApiRepository implements ShedRepository {
  ApiRepository(this._client);

  final ApiClient _client;

  List<Map<String, dynamic>> _listOfMaps(dynamic data) =>
      (data as List<dynamic>).cast<Map<String, dynamic>>();

  Map<String, dynamic> _map(dynamic data) => data as Map<String, dynamic>;

  @override
  Future<PlatformSettings> settings() async =>
      ApiMappers.settingsFromJson(_map(await _client.get('/v1/settings')));

  @override
  Future<OtpSendResult> sendPhoneOtp(String phone10) async {
    final data = _map(await _client.post('/v1/auth/otp/send', data: {'phone': phone10}));
    return OtpSendResult(
      resendAfterSeconds: (data['resendAfterSeconds'] as int?) ?? 60,
      expiresInSeconds: (data['expiresInSeconds'] as int?) ?? 300,
      attemptsRemaining: (data['attemptsRemaining'] as int?) ?? 5,
    );
  }

  @override
  Future<String> verifyPhoneOtp(String phone10, String code) async {
    final data = _map(await _client.post(
      '/v1/auth/otp/verify',
      data: {'phone': phone10, 'code': code},
    ));
    return data['phone'] as String;
  }

  @override
  Future<List<Address>> addresses() async =>
      _listOfMaps(await _client.get('/v1/addresses'))
          .map(ApiMappers.addressFromJson)
          .toList();

  @override
  Future<Address> addAddress({
    required String label,
    required double lat,
    required double lng,
    required String landmark,
  }) async =>
      ApiMappers.addressFromJson(
        _map(await _client.post('/v1/addresses', data: {
          'label': label,
          'lat': lat,
          'lng': lng,
          'landmark': landmark,
        })),
      );

  @override
  Future<void> deleteAddress(String id) => _client.delete('/v1/addresses/$id');

  @override
  Future<List<Vendor>> vendors(
    VendorType type,
    String query, {
    double? nearLat,
    double? nearLng,
  }) async =>
      _listOfMaps(await _client.get('/v1/vendors', queryParameters: {
        'type': type == VendorType.grocery ? 'GROCERY' : 'FOOD',
        if (query.trim().isNotEmpty) 'q': query.trim(),
        'lat': ?nearLat,
        'lng': ?nearLng,
      }))
          .map(ApiMappers.vendorFromJson)
          .toList();

  @override
  Future<Vendor> vendor(String id, {double? nearLat, double? nearLng}) async =>
      ApiMappers.vendorFromJson(
        _map(await _client.get('/v1/vendors/$id', queryParameters: {
          'lat': ?nearLat,
          'lng': ?nearLng,
        })),
      );

  @override
  Future<List<Product>> products(String vendorId) async =>
      _listOfMaps(await _client.get('/v1/vendors/$vendorId/menu'))
          .map(ApiMappers.productFromJson)
          .toList();

  @override
  Future<Quote> quote(
    String vendorId,
    Map<String, int> qtyByVariant,
    PaymentMethod method, {
    double? dropLat,
    double? dropLng,
  }) async =>
      ApiMappers.quoteFromJson(
        _map(await _client.post('/v1/orders/quote', data: {
          'vendorId': vendorId,
          'items': [
            for (final e in qtyByVariant.entries)
              {'variantId': e.key, 'quantity': e.value},
          ],
          'paymentMethod': method == PaymentMethod.cod ? 'COD' : 'UPI',
          'dropLat': ?dropLat,
          'dropLng': ?dropLng,
        })),
      );

  @override
  Future<Order> placeOrder({
    required String vendorId,
    required Map<String, int> qtyByVariant,
    required PaymentMethod paymentMethod,
    required double dropLat,
    required double dropLng,
    required String landmark,
    required String customerPhone,
    required String idempotencyKey,
    String? note,
  }) async =>
      ApiMappers.orderFromJson(
        _map(await _client.post(
          '/v1/orders',
          headers: {'Idempotency-Key': idempotencyKey},
          data: {
            'vendorId': vendorId,
            'items': [
              for (final e in qtyByVariant.entries)
                {'variantId': e.key, 'quantity': e.value},
            ],
            'paymentMethod': paymentMethod == PaymentMethod.cod ? 'COD' : 'UPI',
            'dropLat': dropLat,
            'dropLng': dropLng,
            'landmark': landmark,
            if (note != null && note.isNotEmpty) 'note': note,
          },
        )),
      );

  @override
  Future<List<Order>> orders() async =>
      _listOfMaps(await _client.get('/v1/orders'))
          .map(ApiMappers.orderFromJson)
          .toList();

  @override
  Future<Order> order(String id) async =>
      ApiMappers.orderFromJson(_map(await _client.get('/v1/orders/$id')));

  @override
  Future<Order> cancelOrder(String id, {required String reason}) async =>
      ApiMappers.orderFromJson(
        _map(await _client.post('/v1/orders/$id/cancel', data: {'reason': reason})),
      );

  @override
  Future<Vendor> vendorByOwner(String ownerId) async =>
      ApiMappers.vendorFromJson(_map(await _client.get('/v1/vendor/me')));

  @override
  Future<Vendor> setVendorOpen(
    String vendorId,
    bool isOpen, {
    required String ownerId,
  }) async =>
      ApiMappers.vendorFromJson(
        _map(await _client.patch('/v1/vendor/me/status', data: {'isOpen': isOpen})),
      );

  @override
  Future<List<Category>> vendorCategories(String vendorId, {required String ownerId}) async =>
      _listOfMaps(await _client.get('/v1/vendor/categories'))
          .map(ApiMappers.categoryFromJson)
          .toList();

  @override
  Future<Category> addCategory(
    String vendorId,
    String name, {
    required String ownerId,
  }) async =>
      ApiMappers.categoryFromJson(
        _map(await _client.post('/v1/vendor/categories', data: {'name': name})),
      );

  @override
  Future<Product> saveMenuItem({
    required String vendorId,
    required String ownerId,
    String? itemId,
    required String categoryId,
    required String name,
    required String description,
    bool? isVeg,
    required bool inStock,
    NewPrice? price,
  }) async {
    final payload = {
      'categoryId': categoryId,
      'name': name,
      'description': description,
      'isVeg': isVeg,
      'inStock': inStock,
    };
    final res = itemId == null
        ? await _client.post('/v1/vendor/items', data: {
            ...payload,
            if (price != null) 'variant': {'label': price.label, 'pricePaise': price.pricePaise},
          })
        : await _client.patch('/v1/vendor/items/$itemId', data: payload);
    return ApiMappers.productFromJson(_map(res));
  }

  @override
  Future<Product> toggleItemStock(
    String vendorId,
    String itemId,
    bool inStock, {
    required String ownerId,
  }) async =>
      ApiMappers.productFromJson(
        _map(await _client.patch('/v1/vendor/items/$itemId', data: {'inStock': inStock})),
      );

  @override
  Future<Product> saveVariant({
    required String vendorId,
    required String ownerId,
    required String itemId,
    String? variantId,
    required String label,
    required int pricePaise,
    required bool inStock,
  }) async {
    final payload = {'label': label, 'pricePaise': pricePaise, 'inStock': inStock};
    final res = variantId == null
        ? await _client.post('/v1/vendor/items/$itemId/variants', data: payload)
        : await _client.patch('/v1/vendor/items/$itemId/variants/$variantId', data: payload);
    return ApiMappers.productFromJson(_map(res));
  }

  @override
  Future<Product> toggleVariantStock(
    String vendorId,
    String itemId,
    String variantId,
    bool inStock, {
    required String ownerId,
  }) async =>
      ApiMappers.productFromJson(
        _map(await _client.patch(
          '/v1/vendor/items/$itemId/variants/$variantId',
          data: {'inStock': inStock},
        )),
      );

  @override
  Future<List<Order>> vendorOrders(String vendorId, {required String ownerId}) async =>
      _listOfMaps(await _client.get('/v1/vendor/orders'))
          .map(ApiMappers.orderFromJson)
          .toList();

  @override
  Future<Order> vendorTransitionOrder({
    required String vendorId,
    required String ownerId,
    required String orderId,
    required OrderStatus nextStatus,
    String? reason,
  }) async =>
      ApiMappers.orderFromJson(
        _map(await _client.post('/v1/vendor/orders/$orderId/status', data: {
          'status': ApiMappers.orderStatusToJson(nextStatus),
          if (reason != null && reason.isNotEmpty) 'reason': reason,
        })),
      );

  @override
  Future<Rider> riderByUser(String userId) async =>
      ApiMappers.riderFromJson(_map(await _client.get('/v1/rider/me')));

  @override
  Future<Rider> setRiderAvailable(
    String riderId,
    bool isAvailable, {
    required String userId,
  }) async =>
      ApiMappers.riderFromJson(
        _map(await _client.patch('/v1/rider/me/availability', data: {'isAvailable': isAvailable})),
      );

  @override
  Future<Rider> updateRiderLocation(
    String riderId, {
    required String userId,
    required double lat,
    required double lng,
  }) async =>
      ApiMappers.riderFromJson(
        _map(await _client.post('/v1/rider/me/location', data: {'lat': lat, 'lng': lng})),
      );

  @override
  Future<List<Order>> riderOrders(String riderId, {required String userId}) async =>
      _listOfMaps(await _client.get('/v1/rider/orders'))
          .map(ApiMappers.orderFromJson)
          .toList();

  @override
  Future<Order> riderPickUpOrder({
    required String riderId,
    required String userId,
    required String orderId,
  }) async =>
      ApiMappers.orderFromJson(
        _map(await _client.post('/v1/rider/orders/$orderId/pickup')),
      );

  @override
  Future<Order> riderDeliverOrder({
    required String riderId,
    required String userId,
    required String orderId,
    required String otp,
  }) async =>
      ApiMappers.orderFromJson(
        _map(await _client.post('/v1/rider/orders/$orderId/deliver', data: {'otp': otp})),
      );

  @override
  Future<Order> riderFailDelivery({
    required String riderId,
    required String userId,
    required String orderId,
    required DeliveryFailReason reason,
  }) async =>
      ApiMappers.orderFromJson(
        _map(await _client.post('/v1/rider/orders/$orderId/fail', data: {'reason': reason.code})),
      );

  @override
  Future<RiderCashSummary> riderCashSummary(String riderId, {required String userId}) async =>
      ApiMappers.cashSummaryFromJson(_map(await _client.get('/v1/rider/cash')));

  @override
  Future<AdminOverviewMetrics> adminOverview({
    required Role callerRole,
    AdminDateRange range = AdminDateRange.allTime,
  }) async =>
      ApiMappers.overviewFromJson(
        _map(await _client.get('/v1/admin/overview', queryParameters: {'range': range.name})),
      );

  @override
  Future<List<Order>> adminOrders({
    required Role callerRole,
    String? vendorId,
    AdminDateRange range = AdminDateRange.allTime,
  }) async =>
      _listOfMaps(await _client.get('/v1/admin/orders', queryParameters: {
        'vendorId': ?vendorId,
        'range': range.name,
      }))
          .map(ApiMappers.orderFromJson)
          .toList();

  @override
  Future<Order> adminAssignRider({
    required Role callerRole,
    required String actorId,
    required String orderId,
    required String riderId,
  }) async =>
      ApiMappers.orderFromJson(
        _map(await _client.post('/v1/admin/orders/$orderId/assign', data: {'riderId': riderId})),
      );

  @override
  Future<Order> adminMarkRefunded({
    required Role callerRole,
    required String actorId,
    required String orderId,
  }) async =>
      ApiMappers.orderFromJson(
        _map(await _client.post('/v1/admin/orders/$orderId/refund-processed')),
      );

  @override
  Future<Order> adminCancelOrder({
    required Role callerRole,
    required String actorId,
    required String orderId,
    required String reason,
  }) async =>
      ApiMappers.orderFromJson(
        _map(await _client.post('/v1/admin/orders/$orderId/cancel', data: {'reason': reason})),
      );

  @override
  Future<List<Vendor>> adminVendors({required Role callerRole}) async =>
      _listOfMaps(await _client.get('/v1/admin/vendors'))
          .map(ApiMappers.vendorFromJson)
          .toList();

  @override
  Future<Vendor> adminCreateVendor({
    required Role callerRole,
    required String actorId,
    required VendorType type,
    required String name,
    required String ownerEmail,
    required String contactPhone,
    required String address,
    double? lat,
    double? lng,
    required int prepTimeMins,
    required int commissionBps,
    String? fssaiNo,
    String? tagline,
  }) async =>
      ApiMappers.vendorFromJson(
        _map(await _client.post('/v1/admin/vendors', data: {
          'type': type == VendorType.grocery ? 'GROCERY' : 'FOOD',
          'name': name,
          'ownerEmail': ownerEmail,
          'contactPhone': contactPhone,
          'address': address,
          'lat': ?lat,
          'lng': ?lng,
          'prepTimeMins': prepTimeMins,
          'commissionBps': commissionBps,
          if (fssaiNo != null && fssaiNo.isNotEmpty) 'fssaiNo': fssaiNo,
          if (tagline != null && tagline.isNotEmpty) 'tagline': tagline,
        })),
      );

  @override
  Future<Vendor> adminUpdateVendor({
    required Role callerRole,
    required String actorId,
    required String vendorId,
    bool? isActive,
    int? commissionBps,
  }) async =>
      ApiMappers.vendorFromJson(
        _map(await _client.patch('/v1/admin/vendors/$vendorId', data: {
          'isActive': ?isActive,
          'commissionBps': ?commissionBps,
        })),
      );

  @override
  Future<List<AdminCustomer>> adminCustomers({required Role callerRole, String query = ''}) async =>
      _listOfMaps(await _client.get('/v1/admin/customers', queryParameters: {
        if (query.isNotEmpty) 'q': query,
      }))
          .map(ApiMappers.customerFromJson)
          .toList();

  @override
  Future<void> adminUpdateUser({
    required Role callerRole,
    required String actorId,
    required String userId,
    bool? isActive,
    bool? codBlocked,
  }) async {
    await _client.patch('/v1/admin/users/$userId', data: {
      'isActive': ?isActive,
      'codBlocked': ?codBlocked,
    });
  }

  @override
  Future<List<AdminRiderSnapshot>> adminRiders({required Role callerRole}) async =>
      _listOfMaps(await _client.get('/v1/admin/riders'))
          .map(ApiMappers.riderSnapshotFromJson)
          .toList();

  @override
  Future<Rider> adminCreateRider({
    required Role callerRole,
    required String actorId,
    required String name,
    required String email,
    required String contactPhone,
    required String vehicleNumber,
    required String dlNumber,
    required String aadhaarLast4,
  }) async =>
      ApiMappers.riderFromJson(
        _map(await _client.post('/v1/admin/riders', data: {
          'name': name,
          'email': email,
          'contactPhone': contactPhone,
          'vehicleNumber': vehicleNumber,
          'dlNumber': dlNumber,
          'aadhaarLast4': aadhaarLast4,
        })),
      );

  @override
  Future<Rider> adminVerifyRider({
    required Role callerRole,
    required String actorId,
    required String riderId,
  }) async =>
      ApiMappers.riderFromJson(
        _map(await _client.post('/v1/admin/riders/$riderId/verify')),
      );

  @override
  Future<List<VendorPayout>> adminPayouts({required Role callerRole}) async =>
      _listOfMaps(await _client.get('/v1/admin/payouts'))
          .map(ApiMappers.payoutFromJson)
          .toList();

  @override
  Future<VendorPayout> adminRecordPayout({
    required Role callerRole,
    required String actorId,
    required String vendorId,
    required int amountPaise,
    required String reference,
    required DateTime periodFrom,
    required DateTime periodTo,
  }) async =>
      ApiMappers.payoutFromJson(
        _map(await _client.post('/v1/admin/payouts', data: {
          'vendorId': vendorId,
          'amountPaise': amountPaise,
          'reference': reference,
          'periodFrom': periodFrom.toUtc().toIso8601String(),
          'periodTo': periodTo.toUtc().toIso8601String(),
        })),
      );

  @override
  Future<RiderCashDeposit> adminRecordCashDeposit({
    required Role callerRole,
    required String actorId,
    required String riderId,
    required int amountPaise,
    String? note,
  }) async =>
      ApiMappers.depositFromJson(
        _map(await _client.post('/v1/admin/riders/$riderId/deposits', data: {
          'amountPaise': amountPaise,
          if (note != null && note.isNotEmpty) 'note': note,
        })),
      );

  @override
  Future<PlatformSettings> adminUpdateSettings({
    required Role callerRole,
    required String actorId,
    required PlatformSettings next,
  }) async =>
      ApiMappers.settingsFromJson(
        _map(await _client.patch('/v1/admin/settings', data: ApiMappers.settingsToJson(next))),
      );

  @override
  Future<List<AdminAuditEntry>> adminAuditLogs({required Role callerRole}) async =>
      _listOfMaps(await _client.get('/v1/admin/audit-logs'))
          .map(ApiMappers.auditFromJson)
          .toList();
}
