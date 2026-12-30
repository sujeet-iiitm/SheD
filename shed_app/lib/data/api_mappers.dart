import 'models.dart';

/// Strict JSON mappers aligned with `shed-backend/prisma/schema.prisma`.
/// All money fields are integer paise.
abstract final class ApiMappers {
  static Role roleFromJson(String value) => switch (value.toUpperCase()) {
        'VENDOR' => Role.vendor,
        'RIDER' => Role.rider,
        'ADMIN' => Role.admin,
        _ => Role.user,
      };

  static VendorType vendorTypeFromJson(String value) =>
      value.toUpperCase() == 'GROCERY' ? VendorType.grocery : VendorType.food;

  static PaymentMethod paymentMethodFromJson(String value) =>
      value.toUpperCase() == 'COD' ? PaymentMethod.cod : PaymentMethod.upi;

  static PaymentStatus paymentStatusFromJson(String value) =>
      switch (value.toUpperCase()) {
        'PAID' => PaymentStatus.paid,
        'FAILED' => PaymentStatus.failed,
        'REFUND_PENDING' => PaymentStatus.refundPending,
        'REFUNDED' => PaymentStatus.refunded,
        _ => PaymentStatus.pending,
      };

  static OrderStatus orderStatusFromJson(String value) =>
      switch (value.toUpperCase()) {
        'ACCEPTED' => OrderStatus.accepted,
        'PREPARING' => OrderStatus.preparing,
        'READY' => OrderStatus.ready,
        'OUT_FOR_DELIVERY' => OrderStatus.outForDelivery,
        'DELIVERED' => OrderStatus.delivered,
        'CANCELLED' => OrderStatus.cancelled,
        'REJECTED' => OrderStatus.rejected,
        _ => OrderStatus.pending,
      };

  static String orderStatusToJson(OrderStatus status) => switch (status) {
        OrderStatus.pending => 'PENDING',
        OrderStatus.accepted => 'ACCEPTED',
        OrderStatus.preparing => 'PREPARING',
        OrderStatus.ready => 'READY',
        OrderStatus.outForDelivery => 'OUT_FOR_DELIVERY',
        OrderStatus.delivered => 'DELIVERED',
        OrderStatus.cancelled => 'CANCELLED',
        OrderStatus.rejected => 'REJECTED',
      };

  static int _asInt(dynamic v, {String field = 'value'}) {
    if (v is int) return v;
    if (v is String) {
      final parsed = int.tryParse(v);
      if (parsed != null) return parsed;
    }
    throw RepositoryException('Invalid integer field: $field', code: 'PARSE_ERROR');
  }

  static double _asDouble(dynamic v, {String field = 'value'}) {
    if (v is num) return v.toDouble();
    if (v is String) {
      final parsed = double.tryParse(v);
      if (parsed != null) return parsed;
    }
    throw RepositoryException('Invalid number field: $field', code: 'PARSE_ERROR');
  }

  /// The server sends UTC; screens show local time.
  static DateTime _date(dynamic v) => DateTime.parse(v as String).toLocal();

  static AppUser userFromJson(Map<String, dynamic> json) => AppUser(
        id: json['id'] as String,
        role: roleFromJson(json['role'] as String? ?? 'USER'),
        email: json['email'] as String?,
        name: json['name'] as String?,
        phone: json['phone'] as String?,
        isActive: (json['isActive'] as bool?) ?? true,
        codBlocked: (json['codBlocked'] as bool?) ?? false,
      );

  static Address addressFromJson(Map<String, dynamic> json) => Address(
        id: json['id'] as String,
        label: json['label'] as String,
        lat: _asDouble(json['lat'], field: 'lat'),
        lng: _asDouble(json['lng'], field: 'lng'),
        landmark: json['landmark'] as String,
      );

  static PlatformSettings settingsFromJson(Map<String, dynamic> json) {
    final tiersRaw = (json['feeTiers'] as List<dynamic>? ?? const []);
    return PlatformSettings(
      centerLat: _asDouble(json['centerLat'], field: 'centerLat'),
      centerLng: _asDouble(json['centerLng'], field: 'centerLng'),
      radiusKm: _asDouble(json['radiusKm'], field: 'radiusKm'),
      roadFactor: _asDouble(json['roadFactor'], field: 'roadFactor'),
      codBasePaise: _asInt(json['codBasePaise'] ?? 500, field: 'codBasePaise'),
      codBaseKm: _asDouble(json['codBaseKm'] ?? 2, field: 'codBaseKm'),
      codPerKmPaise: _asInt(json['codPerKmPaise'] ?? 125, field: 'codPerKmPaise'),
      codMaxPaise: _asInt(json['codMaxPaise'], field: 'codMaxPaise'),
      upiEnabled: (json['upiEnabled'] as bool?) ?? false,
      feeTiers: tiersRaw
          .map((t) => FeeTier(
                upToKm: _asDouble((t as Map<String, dynamic>)['upToKm'], field: 'upToKm'),
                feePaise: _asInt(t['feePaise'], field: 'feePaise'),
              ))
          .toList(),
    );
  }

  static Map<String, dynamic> settingsToJson(PlatformSettings s) => {
        'centerLat': s.centerLat,
        'centerLng': s.centerLng,
        'radiusKm': s.radiusKm,
        'roadFactor': s.roadFactor,
        'codBasePaise': s.codBasePaise,
        'codBaseKm': s.codBaseKm,
        'codPerKmPaise': s.codPerKmPaise,
        'codMaxPaise': s.codMaxPaise,
        'feeTiers': [
          for (final t in s.feeTiers) {'upToKm': t.upToKm, 'feePaise': t.feePaise},
        ],
      };

  static Vendor vendorFromJson(Map<String, dynamic> json) => Vendor(
        id: json['id'] as String,
        ownerId: (json['ownerId'] as String?) ?? '',
        type: vendorTypeFromJson(json['type'] as String? ?? 'FOOD'),
        name: json['name'] as String,
        address: (json['address'] as String?) ?? '',
        tagline: (json['tagline'] as String?) ?? '',
        lat: _asDouble(json['lat'] ?? 24.56167, field: 'lat'),
        lng: _asDouble(json['lng'] ?? 84.79528, field: 'lng'),
        isOpen: (json['isOpen'] as bool?) ?? false,
        isActive: (json['isActive'] as bool?) ?? true,
        prepTimeMins: _asInt(json['prepTimeMins'] ?? 20, field: 'prepTimeMins'),
        distanceKm: _asDouble(json['distanceKm'] ?? 0, field: 'distanceKm'),
        fssaiNo: json['fssaiNo'] as String?,
        commissionBps: _asInt(json['commissionBps'] ?? 0, field: 'commissionBps'),
      );

  static Category categoryFromJson(Map<String, dynamic> json) => Category(
        id: json['id'] as String,
        vendorId: json['vendorId'] as String,
        name: json['name'] as String,
        sortOrder: _asInt(json['sortOrder'] ?? 0, field: 'sortOrder'),
      );

  static Variant variantFromJson(Map<String, dynamic> json) => Variant(
        json['id'] as String,
        json['label'] as String,
        _asInt(json['pricePaise'], field: 'pricePaise'),
        inStock: (json['inStock'] as bool?) ?? true,
      );

  static Product productFromJson(Map<String, dynamic> json) {
    final category = json['category'];
    return Product(
      id: json['id'] as String,
      vendorId: json['vendorId'] as String,
      categoryId: (json['categoryId'] as String?) ?? '',
      categoryName: category is Map<String, dynamic>
          ? (category['name'] as String? ?? 'Items')
          : ((json['categoryName'] as String?) ?? 'Items'),
      name: json['name'] as String,
      description: (json['description'] as String?) ?? '',
      isVeg: json['isVeg'] as bool?,
      inStock: (json['inStock'] as bool?) ?? true,
      variants: (json['variants'] as List<dynamic>? ?? const [])
          .map((v) => variantFromJson(v as Map<String, dynamic>))
          .toList(),
    );
  }

  static Quote quoteFromJson(Map<String, dynamic> json) => Quote(
        vendorId: (json['vendorId'] as String?) ?? '',
        distanceKm: _asDouble(json['distanceKm'] ?? 0, field: 'distanceKm'),
        itemTotalPaise: _asInt(json['itemTotalPaise'], field: 'itemTotalPaise'),
        deliveryFeePaise: _asInt(json['deliveryFeePaise'], field: 'deliveryFeePaise'),
        codFeePaise: _asInt(json['codFeePaise'] ?? 0, field: 'codFeePaise'),
        etaMin: _asInt(json['etaMinMins'] ?? json['etaMin'] ?? 30, field: 'etaMin'),
        etaMax: _asInt(json['etaMaxMins'] ?? json['etaMax'] ?? 40, field: 'etaMax'),
      );

  static Order orderFromJson(Map<String, dynamic> json) {
    final vendor = json['vendor'];
    final rider = json['rider'];
    return Order(
      id: json['id'] as String,
      orderNo: _asInt(json['orderNo'], field: 'orderNo'),
      customerId: (json['customerId'] as String?) ?? '',
      customerPhone: (json['customerPhone'] as String?) ?? '',
      vendorId: (json['vendorId'] as String?) ?? '',
      vendorName: vendor is Map<String, dynamic>
          ? (vendor['name'] as String? ?? '')
          : ((json['vendorName'] as String?) ?? ''),
      riderId: json['riderId'] as String?,
      riderName: rider is Map<String, dynamic>
          ? (rider['name'] as String?)
          : (json['riderName'] as String?),
      idempotencyKey: (json['idempotencyKey'] as String?) ?? '',
      status: orderStatusFromJson(json['status'] as String? ?? 'PENDING'),
      paymentMethod: paymentMethodFromJson(json['paymentMethod'] as String? ?? 'UPI'),
      paymentStatus: paymentStatusFromJson(json['paymentStatus'] as String? ?? 'PENDING'),
      dropLat: _asDouble(json['dropLat'], field: 'dropLat'),
      dropLng: _asDouble(json['dropLng'], field: 'dropLng'),
      landmark: json['landmark'] as String,
      note: json['note'] as String?,
      distanceKm: _asDouble(json['distanceKm'] ?? 0, field: 'distanceKm'),
      etaMinMins: _asInt(json['etaMinMins'] ?? 30, field: 'etaMinMins'),
      etaMaxMins: _asInt(json['etaMaxMins'] ?? 40, field: 'etaMaxMins'),
      deliveryOtp: (json['deliveryOtp'] as String?) ?? '',
      itemTotalPaise: _asInt(json['itemTotalPaise'], field: 'itemTotalPaise'),
      deliveryFeePaise: _asInt(json['deliveryFeePaise'], field: 'deliveryFeePaise'),
      codFeePaise: _asInt(json['codFeePaise'] ?? 0, field: 'codFeePaise'),
      totalPaise: _asInt(json['totalPaise'], field: 'totalPaise'),
      cancelReason: json['cancelReason'] as String?,
      commissionPaise: json['commissionPaise'] == null
          ? null
          : _asInt(json['commissionPaise'], field: 'commissionPaise'),
      vendorPhone: json['vendorPhone'] as String?,
      vendorAddress: json['vendorAddress'] as String?,
      vendorLat: json['vendorLat'] == null ? null : _asDouble(json['vendorLat'], field: 'vendorLat'),
      vendorLng: json['vendorLng'] == null ? null : _asDouble(json['vendorLng'], field: 'vendorLng'),
      cashCollectedAt: json['cashCollectedAt'] == null
          ? null
          : _date(json['cashCollectedAt']),
      createdAt: _date(json['createdAt']),
      items: (json['items'] as List<dynamic>? ?? const [])
          .map((i) {
            final m = i as Map<String, dynamic>;
            return OrderItemSnapshot(
              variantId: m['variantId'] as String,
              nameSnapshot: m['nameSnapshot'] as String,
              variantSnapshot: m['variantSnapshot'] as String,
              priceSnapshot: _asInt(m['priceSnapshot'], field: 'priceSnapshot'),
              quantity: _asInt(m['quantity'], field: 'quantity'),
            );
          })
          .toList(),
      history: (json['history'] as List<dynamic>? ?? const [])
          .map((h) {
            final m = h as Map<String, dynamic>;
            return OrderStatusEntry(
              status: orderStatusFromJson(m['status'] as String),
              createdAt: _date(m['createdAt']),
              note: m['note'] as String?,
            );
          })
          .toList(),
    );
  }

  static Rider riderFromJson(Map<String, dynamic> json) => Rider(
        id: json['id'] as String,
        userId: (json['userId'] as String?) ?? '',
        name: (json['name'] as String?) ?? 'Rider',
        contactPhone: (json['contactPhone'] as String?) ?? '',
        vehicleNumber: (json['vehicleNumber'] as String?) ?? '',
        dlNumber: (json['dlNumber'] as String?) ?? '',
        aadhaarLast4: (json['aadhaarLast4'] as String?) ?? '',
        isActive: (json['isActive'] as bool?) ?? true,
        isVerified: (json['isVerified'] as bool?) ?? false,
        verifiedAt: json['verifiedAt'] == null
            ? null
            : _date(json['verifiedAt']),
        isAvailable: (json['isAvailable'] as bool?) ?? false,
        lastAssignedAt: json['lastAssignedAt'] == null
            ? null
            : _date(json['lastAssignedAt']),
        lastLat: json['lastLat'] == null ? null : _asDouble(json['lastLat'], field: 'lastLat'),
        lastLng: json['lastLng'] == null ? null : _asDouble(json['lastLng'], field: 'lastLng'),
        locationAt: json['locationAt'] == null
            ? null
            : _date(json['locationAt']),
      );

  static RiderCashDeposit depositFromJson(Map<String, dynamic> json) => RiderCashDeposit(
        id: json['id'] as String,
        riderId: json['riderId'] as String,
        amountPaise: _asInt(json['amountPaise'], field: 'amountPaise'),
        note: json['note'] as String?,
        createdAt: _date(json['createdAt']),
      );

  static RiderCashSummary cashSummaryFromJson(Map<String, dynamic> json) => RiderCashSummary(
        collectedCodPaise: _asInt(json['collectedCodPaise'] ?? 0, field: 'collectedCodPaise'),
        depositedPaise: _asInt(json['depositedPaise'] ?? 0, field: 'depositedPaise'),
        deposits: (json['deposits'] as List<dynamic>? ?? const [])
            .map((d) => depositFromJson(d as Map<String, dynamic>))
            .toList(),
      );

  static AdminCustomer customerFromJson(Map<String, dynamic> json) => AdminCustomer(
        user: userFromJson(json),
        totalOrders: _asInt(json['totalOrders'], field: 'totalOrders'),
        deliveredOrders: _asInt(json['deliveredOrders'], field: 'deliveredOrders'),
        cancelledOrders: _asInt(json['cancelledOrders'], field: 'cancelledOrders'),
      );

  static AdminRiderSnapshot riderSnapshotFromJson(Map<String, dynamic> json) => AdminRiderSnapshot(
        rider: riderFromJson(json['rider'] as Map<String, dynamic>),
        activeOrdersCount: _asInt(json['activeOrdersCount'], field: 'activeOrdersCount'),
        deliveredOrdersCount: _asInt(json['deliveredOrdersCount'], field: 'deliveredOrdersCount'),
        cashSummary: cashSummaryFromJson(json['cashSummary'] as Map<String, dynamic>),
      );

  static AdminOverviewMetrics overviewFromJson(Map<String, dynamic> json) {
    int n(String field) => _asInt(json[field], field: field);
    return AdminOverviewMetrics(
      totalOrders: n('totalOrders'),
      activeOrders: n('activeOrders'),
      deliveredOrders: n('deliveredOrders'),
      customerCancelledOrders: n('customerCancelledOrders'),
      vendorRejectedOrders: n('vendorRejectedOrders'),
      unassignedOrders: n('unassignedOrders'),
      pendingRefundOrders: n('pendingRefundOrders'),
      pendingRefundPaise: n('pendingRefundPaise'),
      gmvPaise: n('gmvPaise'),
      itemGmvPaise: n('itemGmvPaise'),
      commissionProfitPaise: n('commissionProfitPaise'),
      deliveryFeesPaise: n('deliveryFeesPaise'),
      codFeesPaise: n('codFeesPaise'),
      netPayableToVendorsPaise: n('netPayableToVendorsPaise'),
      pendingVendorPayoutsPaise: n('pendingVendorPayoutsPaise'),
      totalRiderCashInHandPaise: n('totalRiderCashInHandPaise'),
      openVendors: n('openVendors'),
      totalVendors: n('totalVendors'),
      onlineVerifiedRiders: n('onlineVerifiedRiders'),
      totalVerifiedRiders: n('totalVerifiedRiders'),
      pendingVerificationRiders: n('pendingVerificationRiders'),
      vendorBreakdown: (json['vendorBreakdown'] as List<dynamic>)
          .map((v) => _vendorAnalyticsFromJson(v as Map<String, dynamic>))
          .toList(),
    );
  }

  static VendorAnalytics _vendorAnalyticsFromJson(Map<String, dynamic> json) {
    int n(String field) => _asInt(json[field], field: field);
    return VendorAnalytics(
      vendor: vendorFromJson(json['vendor'] as Map<String, dynamic>),
      totalOrders: n('totalOrders'),
      deliveredOrders: n('deliveredOrders'),
      cancelledOrders: n('cancelledOrders'),
      rejectedOrders: n('rejectedOrders'),
      itemGmvPaise: n('itemGmvPaise'),
      commissionProfitPaise: n('commissionProfitPaise'),
      deliveryFeesPaise: n('deliveryFeesPaise'),
      codFeesPaise: n('codFeesPaise'),
      netPayablePaise: n('netPayablePaise'),
      paidOutPaise: n('paidOutPaise'),
    );
  }

  static VendorPayout payoutFromJson(Map<String, dynamic> json) => VendorPayout(
        id: json['id'] as String,
        vendorId: json['vendorId'] as String,
        vendorName: (json['vendorName'] as String?) ?? '',
        amountPaise: _asInt(json['amountPaise'], field: 'amountPaise'),
        periodFrom: _date(json['periodFrom']),
        periodTo: _date(json['periodTo']),
        reference: json['reference'] as String,
        createdAt: _date(json['createdAt']),
      );

  static AdminAuditEntry auditFromJson(Map<String, dynamic> json) => AdminAuditEntry(
        id: json['id'] as String,
        actorId: json['actorId'] as String,
        action: json['action'] as String,
        entity: json['entity'] as String,
        entityId: json['entityId'] as String,
        summary: (json['summary'] as String?) ?? json['action'] as String,
        createdAt: _date(json['createdAt']),
      );
}

