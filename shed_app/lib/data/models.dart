enum Role { user, vendor, rider, admin }

enum VendorType { food, grocery }

enum PaymentMethod { upi, cod }

enum PaymentStatus { pending, paid, failed, refundPending, refunded }

enum OrderStatus {
  pending,
  accepted,
  preparing,
  ready,
  outForDelivery,
  delivered,
  cancelled,
  rejected;

  String get label => switch (this) {
        OrderStatus.pending => 'Pending',
        OrderStatus.accepted => 'Accepted',
        OrderStatus.preparing => 'Preparing',
        OrderStatus.ready => 'Ready',
        OrderStatus.outForDelivery => 'Out for delivery',
        OrderStatus.delivered => 'Delivered',
        OrderStatus.cancelled => 'Cancelled',
        OrderStatus.rejected => 'Rejected',
      };

  bool get isTerminal =>
      this == OrderStatus.delivered ||
      this == OrderStatus.cancelled ||
      this == OrderStatus.rejected;

  bool get isActive => !isTerminal;

  /// Customers may only cancel before the vendor starts preparing.
  bool get canCustomerCancel =>
      this == OrderStatus.pending || this == OrderStatus.accepted;
}

class RepositoryException implements Exception {
  const RepositoryException(this.message, {this.code});

  final String message;
  final String? code;

  @override
  String toString() => message;
}

class AppUser {
  const AppUser({
    required this.id,
    required this.role,
    this.email,
    this.name,
    this.phone,
    this.isActive = true,
    this.codBlocked = false,
  });

  final String id;
  final String? email;
  final String? name;
  /// Only set by the server after OTP verification.
  final String? phone;
  final Role role;
  final bool isActive;
  final bool codBlocked;

  bool get isPhoneVerified => phone != null && phone!.isNotEmpty;

  AppUser copyWith({
    String? email,
    String? name,
    String? phone,
    bool? isActive,
    bool? codBlocked,
  }) =>
      AppUser(
        id: id,
        email: email ?? this.email,
        name: name ?? this.name,
        phone: phone ?? this.phone,
        role: role,
        isActive: isActive ?? this.isActive,
        codBlocked: codBlocked ?? this.codBlocked,
      );
}

class Address {
  const Address({
    required this.id,
    required this.label,
    required this.lat,
    required this.lng,
    required this.landmark,
  });

  final String id;
  final String label;
  final double lat;
  final double lng;
  final String landmark;
}

class FeeTier {
  const FeeTier({required this.upToKm, required this.feePaise});

  final double upToKm;
  final int feePaise;
}

class PlatformSettings {
  const PlatformSettings({
    required this.centerLat,
    required this.centerLng,
    required this.radiusKm,
    required this.roadFactor,
    required this.codBasePaise,
    required this.codBaseKm,
    required this.codPerKmPaise,
    required this.codMaxPaise,
    required this.feeTiers,
    this.upiEnabled = true,
  });

  final double centerLat;
  final double centerLng;
  final double radiusKm;
  final double roadFactor;
  final int codBasePaise;
  final double codBaseKm;
  final int codPerKmPaise;
  final int codMaxPaise;
  final List<FeeTier> feeTiers;

  /// False until the server can take UPI payments; checkout then offers COD only.
  final bool upiEnabled;
}

class Vendor {
  const Vendor({
    required this.id,
    required this.type,
    required this.name,
    required this.isOpen,
    required this.prepTimeMins,
    required this.distanceKm,
    this.address = '',
    this.lat = 24.56167,
    this.lng = 84.79528,
    this.isActive = true,
    this.tagline = '',
    this.fssaiNo,
    this.commissionBps = 1200,
    this.ownerId = '',
  });

  final String id;
  final String ownerId;
  final VendorType type;
  final String name;
  final String address;
  final String tagline;
  final double lat;
  final double lng;
  final bool isOpen;
  final bool isActive;
  final int prepTimeMins;
  final double distanceKm;
  final String? fssaiNo;
  final int commissionBps;
}

class Category {
  const Category({
    required this.id,
    required this.vendorId,
    required this.name,
    required this.sortOrder,
  });

  final String id;
  final String vendorId;
  final String name;
  final int sortOrder;
}

class Variant {
  const Variant(this.id, this.label, this.pricePaise, {this.inStock = true});

  final String id;
  final String label;
  final int pricePaise;
  final bool inStock;
}

/// The first size and price of a new menu item.
class NewPrice {
  const NewPrice(this.label, this.pricePaise);

  final String label;
  final int pricePaise;
}

class Product {
  const Product({
    required this.id,
    required this.vendorId,
    required this.name,
    required this.description,
    required this.variants,
    this.categoryId = '',
    this.categoryName = 'Items',
    this.isVeg,
    this.inStock = true,
  });

  final String id;
  final String vendorId;
  final String categoryId;
  final String categoryName;
  final String name;
  final String description;
  final bool? isVeg; // null for groceries
  final bool inStock;
  final List<Variant> variants;
}

class Quote {
  const Quote({
    required this.vendorId,
    required this.itemTotalPaise,
    required this.deliveryFeePaise,
    required this.codFeePaise,
    required this.etaMin,
    required this.etaMax,
    required this.distanceKm,
  });

  final String vendorId;
  final double distanceKm;
  final int itemTotalPaise;
  final int deliveryFeePaise;
  final int codFeePaise;
  final int etaMin;
  final int etaMax;

  int get totalPaise => itemTotalPaise + deliveryFeePaise + codFeePaise;
}

class OrderItemSnapshot {
  const OrderItemSnapshot({
    required this.variantId,
    required this.nameSnapshot,
    required this.variantSnapshot,
    required this.priceSnapshot,
    required this.quantity,
  });

  final String variantId;
  final String nameSnapshot;
  final String variantSnapshot;
  final int priceSnapshot; // paise, per unit
  final int quantity;

  int get lineTotalPaise => priceSnapshot * quantity;
}

class OrderStatusEntry {
  const OrderStatusEntry({
    required this.status,
    required this.createdAt,
    this.note,
  });

  final OrderStatus status;
  final DateTime createdAt;
  final String? note;
}

/// Why a rider could not hand over an order. [code] is what the server expects.
enum DeliveryFailReason {
  customerUnreachable('CUSTOMER_UNREACHABLE', 'Customer could not be reached'),
  customerRefused('CUSTOMER_REFUSED', 'Customer refused the order'),
  wrongAddress('WRONG_ADDRESS', 'Address was wrong or not found');

  const DeliveryFailReason(this.code, this.label);

  final String code;
  final String label;
}

class Order {
  const Order({
    required this.id,
    required this.orderNo,
    required this.customerId,
    required this.customerPhone,
    required this.vendorId,
    required this.vendorName,
    required this.idempotencyKey,
    required this.status,
    required this.paymentMethod,
    required this.paymentStatus,
    required this.dropLat,
    required this.dropLng,
    required this.landmark,
    required this.distanceKm,
    required this.etaMinMins,
    required this.etaMaxMins,
    required this.deliveryOtp,
    required this.itemTotalPaise,
    required this.deliveryFeePaise,
    required this.codFeePaise,
    required this.totalPaise,
    required this.createdAt,
    required this.items,
    required this.history,
    this.riderId,
    this.riderName,
    this.note,
    this.cancelReason,
    this.cashCollectedAt,
    this.commissionPaise,
    this.vendorPhone,
    this.vendorAddress,
    this.vendorLat,
    this.vendorLng,
  });

  final String id;
  final int orderNo;
  final String customerId;
  final String customerPhone;
  final String vendorId;
  final String vendorName;
  final String? riderId;
  final String? riderName;
  final String idempotencyKey;
  final OrderStatus status;
  final PaymentMethod paymentMethod;
  final PaymentStatus paymentStatus;
  final double dropLat;
  final double dropLng;
  final String landmark;
  final String? note;
  final double distanceKm;
  final int etaMinMins;
  final int etaMaxMins;
  final String deliveryOtp;
  final int itemTotalPaise;
  final int deliveryFeePaise;
  final int codFeePaise;
  final int totalPaise;
  final String? cancelReason;
  final DateTime? cashCollectedAt;

  /// Fixed when the order was placed. Only sent to the shop and the admin.
  final int? commissionPaise;

  /// Pickup details. Only sent to the assigned rider while the order is active.
  final String? vendorPhone;
  final String? vendorAddress;
  final double? vendorLat;
  final double? vendorLng;
  final DateTime createdAt;
  final List<OrderItemSnapshot> items;
  final List<OrderStatusEntry> history;
}

class Rider {
  const Rider({
    required this.id,
    required this.userId,
    required this.name,
    required this.contactPhone,
    required this.vehicleNumber,
    required this.dlNumber,
    required this.aadhaarLast4,
    required this.isVerified,
    required this.isAvailable,
    this.isActive = true,
    this.verifiedAt,
    this.lastAssignedAt,
    this.lastLat,
    this.lastLng,
    this.locationAt,
  });

  final String id;
  final String userId;
  final String name;
  final String contactPhone;
  final String vehicleNumber;
  final String dlNumber;
  /// Only the last 4 digits of Aadhaar are ever stored.
  final String aadhaarLast4;
  final bool isVerified;
  final DateTime? verifiedAt;
  final bool isAvailable;

  /// False when the admin has blocked this rider.
  final bool isActive;
  final DateTime? lastAssignedAt;
  final double? lastLat;
  final double? lastLng;
  final DateTime? locationAt;
}

class RiderCashDeposit {
  const RiderCashDeposit({
    required this.id,
    required this.riderId,
    required this.amountPaise,
    required this.createdAt,
    this.note,
  });

  final String id;
  final String riderId;
  final int amountPaise;
  final String? note;
  final DateTime createdAt;
}

class RiderCashSummary {
  const RiderCashSummary({
    required this.collectedCodPaise,
    required this.depositedPaise,
    required this.deposits,
  });

  final int collectedCodPaise;
  final int depositedPaise;
  final List<RiderCashDeposit> deposits;

  int get cashInHandPaise => collectedCodPaise - depositedPaise;
}

class VendorPayout {
  const VendorPayout({
    required this.id,
    required this.vendorId,
    required this.vendorName,
    required this.amountPaise,
    required this.periodFrom,
    required this.periodTo,
    required this.reference,
    required this.createdAt,
  });

  final String id;
  final String vendorId;
  final String vendorName;
  final int amountPaise;
  final DateTime periodFrom;
  final DateTime periodTo;
  final String reference;
  final DateTime createdAt;
}

class VendorAnalytics {
  const VendorAnalytics({
    required this.vendor,
    required this.totalOrders,
    required this.deliveredOrders,
    required this.cancelledOrders,
    required this.rejectedOrders,
    required this.itemGmvPaise,
    required this.commissionProfitPaise,
    required this.deliveryFeesPaise,
    required this.codFeesPaise,
    required this.netPayablePaise,
    required this.paidOutPaise,
  });

  final Vendor vendor;
  final int totalOrders;
  final int deliveredOrders;
  final int cancelledOrders;
  final int rejectedOrders;
  final int itemGmvPaise;
  final int commissionProfitPaise;
  final int deliveryFeesPaise;
  final int codFeesPaise;
  final int netPayablePaise;
  final int paidOutPaise;

  int get pendingPayoutPaise => netPayablePaise - paidOutPaise;
  int get totalPlatformRevenuePaise => commissionProfitPaise + deliveryFeesPaise + codFeesPaise;
}

class AdminOverviewMetrics {
  const AdminOverviewMetrics({
    required this.totalOrders,
    required this.activeOrders,
    required this.deliveredOrders,
    required this.customerCancelledOrders,
    required this.vendorRejectedOrders,
    required this.unassignedOrders,
    required this.pendingRefundOrders,
    required this.pendingRefundPaise,
    required this.gmvPaise,
    required this.itemGmvPaise,
    required this.commissionProfitPaise,
    required this.deliveryFeesPaise,
    required this.codFeesPaise,
    required this.netPayableToVendorsPaise,
    required this.pendingVendorPayoutsPaise,
    required this.totalRiderCashInHandPaise,
    required this.openVendors,
    required this.totalVendors,
    required this.onlineVerifiedRiders,
    required this.totalVerifiedRiders,
    required this.pendingVerificationRiders,
    required this.vendorBreakdown,
  });

  final int totalOrders;
  final int activeOrders;
  final int deliveredOrders;
  final int customerCancelledOrders;
  final int vendorRejectedOrders;
  final int unassignedOrders;
  final int pendingRefundOrders;
  final int pendingRefundPaise;
  final int gmvPaise;
  final int itemGmvPaise;
  final int commissionProfitPaise;
  final int deliveryFeesPaise;
  final int codFeesPaise;
  final int netPayableToVendorsPaise;
  final int pendingVendorPayoutsPaise;
  final int totalRiderCashInHandPaise;
  final int openVendors;
  final int totalVendors;
  final int onlineVerifiedRiders;
  final int totalVerifiedRiders;
  final int pendingVerificationRiders;
  final List<VendorAnalytics> vendorBreakdown;

  int get totalPlatformRevenuePaise => commissionProfitPaise + deliveryFeesPaise + codFeesPaise;
  int get aovPaise => deliveredOrders == 0 ? 0 : (gmvPaise / deliveredOrders).round();
  double get takeRatePercent => itemGmvPaise == 0 ? 0 : (commissionProfitPaise / itemGmvPaise) * 100;
  double get fulfillmentRatePercent => totalOrders == 0 ? 0 : (deliveredOrders / totalOrders) * 100;
  double get cancellationRatePercent =>
      totalOrders == 0 ? 0 : ((customerCancelledOrders + vendorRejectedOrders) / totalOrders) * 100;
}

class AdminAuditEntry {
  const AdminAuditEntry({
    required this.id,
    required this.actorId,
    required this.action,
    required this.entity,
    required this.entityId,
    required this.summary,
    required this.createdAt,
  });

  final String id;
  final String actorId;
  final String action;
  final String entity;
  final String entityId;
  final String summary;
  final DateTime createdAt;
}

class AdminCustomer {
  const AdminCustomer({
    required this.user,
    required this.totalOrders,
    required this.deliveredOrders,
    required this.cancelledOrders,
  });

  final AppUser user;
  final int totalOrders;
  final int deliveredOrders;
  final int cancelledOrders;
}

class AdminRiderSnapshot {
  const AdminRiderSnapshot({
    required this.rider,
    required this.activeOrdersCount,
    required this.deliveredOrdersCount,
    required this.cashSummary,
  });

  final Rider rider;
  final int activeOrdersCount;
  final int deliveredOrdersCount;
  final RiderCashSummary cashSummary;
}

enum AdminDateRange {
  today('Today'),
  last7Days('7 days'),
  last30Days('30 days'),
  allTime('All time');

  const AdminDateRange(this.label);
  final String label;
}

class OtpSendResult {
  const OtpSendResult({
    required this.resendAfterSeconds,
    required this.expiresInSeconds,
    required this.attemptsRemaining,
  });

  final int resendAfterSeconds;
  final int expiresInSeconds;
  final int attemptsRemaining;
}
