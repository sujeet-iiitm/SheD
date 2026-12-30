import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/config.dart';
import 'api_client.dart';
import 'api_repository.dart';
import 'auth_service.dart';
import 'demo_repository.dart';
import 'models.dart';

/// Screens talk only to this contract. An API repository (Dio) replaces
/// DemoRepository once backend endpoints are available and configured.
abstract class ShedRepository {
  // Platform config
  Future<PlatformSettings> settings();

  // Phone OTP verification
  Future<OtpSendResult> sendPhoneOtp(String phone10);
  Future<String> verifyPhoneOtp(String phone10, String code);

  // Saved addresses
  Future<List<Address>> addresses();
  Future<Address> addAddress({
    required String label,
    required double lat,
    required double lng,
    required String landmark,
  });
  Future<void> deleteAddress(String id);

  // Discovery (customer)
  Future<List<Vendor>> vendors(
    VendorType type,
    String query, {
    double? nearLat,
    double? nearLng,
  });
  Future<Vendor> vendor(String id, {double? nearLat, double? nearLng});
  Future<List<Product>> products(String vendorId);

  // Quote & ordering (customer)
  Future<Quote> quote(
    String vendorId,
    Map<String, int> qtyByVariant,
    PaymentMethod method, {
    double? dropLat,
    double? dropLng,
  });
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
  });
  Future<List<Order>> orders();
  Future<Order> order(String id);
  Future<Order> cancelOrder(String id, {required String reason});

  // Vendor dashboard (strictly scoped by ownerId)
  Future<Vendor> vendorByOwner(String ownerId);
  Future<Vendor> setVendorOpen(
    String vendorId,
    bool isOpen, {
    required String ownerId,
  });
  Future<List<Category>> vendorCategories(String vendorId, {required String ownerId});
  Future<Category> addCategory(
    String vendorId,
    String name, {
    required String ownerId,
  });
  /// [price] is only used for a new item.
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
  });
  Future<Product> toggleItemStock(
    String vendorId,
    String itemId,
    bool inStock, {
    required String ownerId,
  });
  Future<Product> saveVariant({
    required String vendorId,
    required String ownerId,
    required String itemId,
    String? variantId,
    required String label,
    required int pricePaise,
    required bool inStock,
  });
  Future<Product> toggleVariantStock(
    String vendorId,
    String itemId,
    String variantId,
    bool inStock, {
    required String ownerId,
  });
  Future<List<Order>> vendorOrders(String vendorId, {required String ownerId});
  Future<Order> vendorTransitionOrder({
    required String vendorId,
    required String ownerId,
    required String orderId,
    required OrderStatus nextStatus,
    String? reason,
  });

  // Rider dashboard (strictly scoped by userId & assignment)
  Future<Rider> riderByUser(String userId);
  Future<Rider> setRiderAvailable(
    String riderId,
    bool isAvailable, {
    required String userId,
  });
  Future<Rider> updateRiderLocation(
    String riderId, {
    required String userId,
    required double lat,
    required double lng,
  });
  Future<List<Order>> riderOrders(String riderId, {required String userId});
  Future<Order> riderPickUpOrder({
    required String riderId,
    required String userId,
    required String orderId,
  });
  Future<Order> riderDeliverOrder({
    required String riderId,
    required String userId,
    required String orderId,
    required String otp,
  });
  Future<Order> riderFailDelivery({
    required String riderId,
    required String userId,
    required String orderId,
    required DeliveryFailReason reason,
  });
  Future<RiderCashSummary> riderCashSummary(String riderId, {required String userId});

  // Admin dashboard (strictly gated by callerRole == Role.admin)
  Future<AdminOverviewMetrics> adminOverview({
    required Role callerRole,
    AdminDateRange range = AdminDateRange.allTime,
  });
  Future<List<Order>> adminOrders({
    required Role callerRole,
    String? vendorId,
    AdminDateRange range = AdminDateRange.allTime,
  });
  Future<Order> adminAssignRider({
    required Role callerRole,
    required String actorId,
    required String orderId,
    required String riderId,
  });
  Future<Order> adminMarkRefunded({
    required Role callerRole,
    required String actorId,
    required String orderId,
  });
  Future<Order> adminCancelOrder({
    required Role callerRole,
    required String actorId,
    required String orderId,
    required String reason,
  });
  Future<List<Vendor>> adminVendors({required Role callerRole});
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
  });
  Future<Vendor> adminUpdateVendor({
    required Role callerRole,
    required String actorId,
    required String vendorId,
    bool? isActive,
    int? commissionBps,
  });
  Future<List<AdminCustomer>> adminCustomers({required Role callerRole, String query = ''});

  /// Blocks or unblocks a customer or rider. Leave a field out to keep it unchanged.
  Future<void> adminUpdateUser({
    required Role callerRole,
    required String actorId,
    required String userId,
    bool? isActive,
    bool? codBlocked,
  });
  Future<List<AdminRiderSnapshot>> adminRiders({required Role callerRole});
  Future<Rider> adminCreateRider({
    required Role callerRole,
    required String actorId,
    required String name,
    required String email,
    required String contactPhone,
    required String vehicleNumber,
    required String dlNumber,
    required String aadhaarLast4,
  });
  Future<Rider> adminVerifyRider({
    required Role callerRole,
    required String actorId,
    required String riderId,
  });
  Future<List<VendorPayout>> adminPayouts({required Role callerRole});
  Future<VendorPayout> adminRecordPayout({
    required Role callerRole,
    required String actorId,
    required String vendorId,
    required int amountPaise,
    required String reference,
    required DateTime periodFrom,
    required DateTime periodTo,
  });
  Future<RiderCashDeposit> adminRecordCashDeposit({
    required Role callerRole,
    required String actorId,
    required String riderId,
    required int amountPaise,
    String? note,
  });
  Future<PlatformSettings> adminUpdateSettings({
    required Role callerRole,
    required String actorId,
    required PlatformSettings next,
  });
  Future<List<AdminAuditEntry>> adminAuditLogs({required Role callerRole});
}

final apiClientProvider = Provider<ApiClient>(
  (ref) => ApiClient(tokenProvider: ref.watch(authServiceProvider).idToken),
);

final repositoryProvider = Provider<ShedRepository>((ref) {
  if (AppConfig.demoMode) return DemoRepository();
  return ApiRepository(ref.watch(apiClientProvider));
});
