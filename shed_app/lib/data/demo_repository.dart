import 'dart:math';

import '../app/config.dart';
import '../core/geo.dart';
import '../core/validators.dart';
import 'models.dart';
import 'repository.dart';

/// Stateful in-memory repository for developing and testing the UI end-to-end.
///
/// The quote & geofence maths stand in for the backend ONLY in demo mode:
/// in production, the server is the sole authority for prices, fees, roles, and payment status.
class DemoRepository implements ShedRepository {
  DemoRepository() {
    _vendors = [
      const Vendor(
        id: 'f1',
        ownerId: 'demo-vendor',
        type: VendorType.food,
        name: 'Sherghati Spice Dhaba',
        tagline: 'North Indian curries, tandoor & thalis',
        address: 'G.T. Road, near NH19 Chowk',
        lat: 24.5625,
        lng: 84.7946,
        isOpen: true,
        prepTimeMins: 20,
        distanceKm: 1.4,
        fssaiNo: '10426001000123',
        commissionBps: 1200,
      ),
      const Vendor(
        id: 'f2',
        ownerId: 'demo-vendor-2',
        type: VendorType.food,
        name: 'Gaya Sweets & Snacks',
        tagline: 'Fresh sweets, samosa & evening snacks',
        address: 'Main Bazaar, Sherghati',
        lat: 24.5648,
        lng: 84.8012,
        isOpen: true,
        prepTimeMins: 10,
        distanceKm: 2.8,
        fssaiNo: '10426001000456',
        commissionBps: 1250,
      ),
      const Vendor(
        id: 'f3',
        ownerId: 'demo-vendor-3',
        type: VendorType.food,
        name: 'Highway Chai & Roll Hub',
        tagline: 'Egg rolls, chowmein & masala chai',
        address: 'Near Bus Stand, Sherghati',
        lat: 24.5582,
        lng: 84.7875,
        isOpen: true,
        prepTimeMins: 15,
        distanceKm: 1.9,
        commissionBps: 1000,
      ),
      const Vendor(
        id: 'g1',
        ownerId: 'demo-vendor-4',
        type: VendorType.grocery,
        name: 'Gupta Kirana Store',
        tagline: 'Daily staples, oil, pulses & household items',
        address: 'Station Road, near Govt. Hospital',
        lat: 24.5602,
        lng: 84.7931,
        isOpen: true,
        prepTimeMins: 15,
        distanceKm: 1.6,
        commissionBps: 800,
      ),
      const Vendor(
        id: 'g2',
        ownerId: 'demo-vendor-5',
        type: VendorType.grocery,
        name: 'FreshBasket Mart',
        tagline: 'Packaged groceries, dairy & beverages',
        address: 'College More, Sherghati',
        lat: 24.5712,
        lng: 84.7824,
        isOpen: false,
        prepTimeMins: 15,
        distanceKm: 4.1,
        commissionBps: 800,
      ),
    ];

    _categories = [
      const Category(id: 'c1', vendorId: 'f1', name: 'Main Course', sortOrder: 1),
      const Category(id: 'c2', vendorId: 'f1', name: 'Breads', sortOrder: 2),
      const Category(id: 'c3', vendorId: 'f1', name: 'Thali & Rice', sortOrder: 3),
      const Category(id: 'c4', vendorId: 'f2', name: 'Sweets', sortOrder: 1),
      const Category(id: 'c5', vendorId: 'f2', name: 'Snacks', sortOrder: 2),
      const Category(id: 'c6', vendorId: 'f3', name: 'Rolls', sortOrder: 1),
      const Category(id: 'c7', vendorId: 'g1', name: 'Staples & Grains', sortOrder: 1),
      const Category(id: 'c8', vendorId: 'g1', name: 'Oil & Spices', sortOrder: 2),
      const Category(id: 'c9', vendorId: 'g2', name: 'Pantry', sortOrder: 1),
    ];

    _products = [
      const Product(
        id: 'p1',
        vendorId: 'f1',
        categoryId: 'c1',
        categoryName: 'Main Course',
        name: 'Paneer Butter Masala',
        description: 'Creamy tomato-cashew gravy cooked with butter',
        isVeg: true,
        variants: [Variant('v1', 'Half', 9000), Variant('v2', 'Full', 16000)],
      ),
      const Product(
        id: 'p2',
        vendorId: 'f1',
        categoryId: 'c1',
        categoryName: 'Main Course',
        name: 'Chicken Curry',
        description: 'Home-style Bihari masala curry',
        isVeg: false,
        variants: [Variant('v3', 'Half', 12000), Variant('v4', 'Full', 22000)],
      ),
      const Product(
        id: 'p3',
        vendorId: 'f1',
        categoryId: 'c2',
        categoryName: 'Breads',
        name: 'Tandoori Roti',
        description: 'Fresh whole-wheat roti from the clay oven',
        isVeg: true,
        variants: [Variant('v5', '1 pc', 1000), Variant('v5b', 'Butter 1 pc', 1500)],
      ),
      const Product(
        id: 'p3b',
        vendorId: 'f1',
        categoryId: 'c3',
        categoryName: 'Thali & Rice',
        name: 'Veg Deluxe Thali',
        description: 'Dal, paneer sabzi, jeera rice, 3 rotis, salad',
        isVeg: true,
        variants: [Variant('v5c', 'Regular', 14000)],
      ),
      const Product(
        id: 'p4',
        vendorId: 'f2',
        categoryId: 'c4',
        categoryName: 'Sweets',
        name: 'Rasgulla',
        description: 'Soft cottage cheese balls in light sugar syrup',
        isVeg: true,
        variants: [Variant('v6', '4 pcs', 6000), Variant('v6b', '1 kg box', 24000)],
      ),
      const Product(
        id: 'p4b',
        vendorId: 'f2',
        categoryId: 'c5',
        categoryName: 'Snacks',
        name: 'Hot Samosa',
        description: 'Crispy aloo samosa served with green chutney',
        isVeg: true,
        variants: [Variant('v6c', '2 pcs', 2400), Variant('v6d', '6 pcs', 7000)],
      ),
      const Product(
        id: 'p4c',
        vendorId: 'f3',
        categoryId: 'c6',
        categoryName: 'Rolls',
        name: 'Double Egg Roll',
        description: 'Flaky paratha wrapped with spiced double egg & onions',
        isVeg: false,
        variants: [Variant('v6e', 'Single', 6000)],
      ),
      const Product(
        id: 'p4d',
        vendorId: 'f3',
        categoryId: 'c6',
        categoryName: 'Rolls',
        name: 'Paneer Tikka Roll',
        description: 'Smoky paneer cubes with mint mayo',
        isVeg: true,
        variants: [Variant('v6f', 'Single', 8000)],
      ),
      const Product(
        id: 'p5',
        vendorId: 'g1',
        categoryId: 'c7',
        categoryName: 'Staples & Grains',
        name: 'Sonam Rice',
        description: 'Daily use steamed rice',
        variants: [Variant('v7', '1 kg', 6000), Variant('v8', '5 kg', 28000)],
      ),
      const Product(
        id: 'p5b',
        vendorId: 'g1',
        categoryId: 'c7',
        categoryName: 'Staples & Grains',
        name: 'Chakki Fresh Atta',
        description: 'Whole wheat flour',
        variants: [Variant('v8b', '5 kg', 21500), Variant('v8c', '10 kg', 42000)],
      ),
      const Product(
        id: 'p6',
        vendorId: 'g1',
        categoryId: 'c8',
        categoryName: 'Oil & Spices',
        name: 'Mustard Oil',
        description: 'Kachi ghani pure mustard oil',
        variants: [
          Variant('v9', '500 ml', 9500),
          Variant('v10', '1 L', 18000, inStock: false),
        ],
      ),
      const Product(
        id: 'p7',
        vendorId: 'g2',
        categoryId: 'c9',
        categoryName: 'Pantry',
        name: 'Refined Sugar',
        description: 'Sulphurless white crystal sugar',
        variants: [Variant('v11', '1 kg', 4800)],
      ),
    ];

    _addresses = [
      const Address(
        id: 'addr-1',
        label: 'Home',
        lat: 24.5608,
        lng: 84.7968,
        landmark: 'Near NH19 Chowk, behind SBI branch',
      ),
      const Address(
        id: 'addr-2',
        label: 'College',
        lat: 24.5665,
        lng: 84.7892,
        landmark: 'Opposite SMJ College main gate',
      ),
    ];

    final now = DateTime.now();
    _riders = [
      Rider(
        id: 'r1',
        userId: 'demo-rider',
        name: 'Demo Rider',
        contactPhone: '9876500002',
        vehicleNumber: 'BR02AB1234',
        dlNumber: 'BR02-2021-009876',
        aadhaarLast4: '4321',
        isVerified: true,
        verifiedAt: now.subtract(const Duration(days: 30)),
        isAvailable: true,
        lastAssignedAt: now.subtract(const Duration(minutes: 6)),
        lastLat: 24.5612,
        lastLng: 84.7960,
        locationAt: now.subtract(const Duration(minutes: 1)),
      ),
      const Rider(
        id: 'r2',
        userId: 'demo-rider-unverified',
        name: 'Pending Rider',
        contactPhone: '9876500009',
        vehicleNumber: 'BR02CD5678',
        dlNumber: 'BR02-2023-004411',
        aadhaarLast4: '7890',
        isVerified: false,
        isAvailable: false,
      ),
    ];

    _cashDeposits = [
      RiderCashDeposit(
        id: 'dep-1',
        riderId: 'r1',
        amountPaise: 10000,
        note: 'Morning cash handover',
        createdAt: now.subtract(const Duration(hours: 2)),
      ),
    ];

    _platformSettings = const PlatformSettings(
      centerLat: AppConfig.defaultCenterLat,
      centerLng: AppConfig.defaultCenterLng,
      radiusKm: AppConfig.defaultRadiusKm,
      roadFactor: AppConfig.defaultRoadFactor,
      codBasePaise: 500,
      codBaseKm: 2.0,
      codPerKmPaise: 125,
      codMaxPaise: 200000,
      feeTiers: [
        FeeTier(upToKm: 2, feePaise: 1500),
        FeeTier(upToKm: 4, feePaise: 2500),
        FeeTier(upToKm: 6, feePaise: 3500),
      ],
    );

    _payouts = [
      VendorPayout(
        id: 'pay-1',
        vendorId: 'f1',
        vendorName: 'Sherghati Spice Dhaba',
        amountPaise: 10000,
        periodFrom: now.subtract(const Duration(days: 7)),
        periodTo: now.subtract(const Duration(days: 1)),
        reference: 'UPI-TXN-20261228-001',
        createdAt: now.subtract(const Duration(days: 1)),
      ),
    ];

    _auditLogs = [
      AdminAuditEntry(
        id: 'aud-1',
        actorId: 'demo-admin',
        action: 'VERIFY_RIDER',
        entity: 'Rider',
        entityId: 'r1',
        summary: 'Verified rider Demo Rider (Aadhaar XXXX-4321)',
        createdAt: now.subtract(const Duration(days: 30)),
      ),
      AdminAuditEntry(
        id: 'aud-2',
        actorId: 'demo-admin',
        action: 'RECORD_PAYOUT',
        entity: 'VendorPayout',
        entityId: 'pay-1',
        summary: 'Paid ₹100 to Sherghati Spice Dhaba',
        createdAt: now.subtract(const Duration(days: 1)),
      ),
    ];

    _orders = [
      Order(
        id: 'ord-1007',
        orderNo: 1007,
        customerId: 'demo-user-6',
        customerPhone: '9876505555',
        vendorId: 'f2',
        vendorName: 'Gaya Sweets & Snacks',
        idempotencyKey: 'seed-1007',
        status: OrderStatus.cancelled,
        paymentMethod: PaymentMethod.upi,
        paymentStatus: PaymentStatus.refundPending,
        dropLat: 24.5612,
        dropLng: 84.7990,
        landmark: 'Near Main Bazaar mosque',
        distanceKm: 1.5,
        etaMinMins: 25,
        etaMaxMins: 35,
        deliveryOtp: '5512',
        itemTotalPaise: 12000,
        deliveryFeePaise: 1500,
        codFeePaise: 0,
        totalPaise: 13500,
        cancelReason: 'Customer changed mind before prep',
        createdAt: now.subtract(const Duration(hours: 1, minutes: 20)),
        items: const [
          OrderItemSnapshot(
            variantId: 'v6',
            nameSnapshot: 'Rasgulla',
            variantSnapshot: '4 pcs',
            priceSnapshot: 6000,
            quantity: 2,
          ),
        ],
        history: [
          OrderStatusEntry(
            status: OrderStatus.pending,
            createdAt: now.subtract(const Duration(hours: 1, minutes: 20)),
          ),
          OrderStatusEntry(
            status: OrderStatus.cancelled,
            createdAt: now.subtract(const Duration(hours: 1, minutes: 17)),
            note: 'Customer changed mind before prep',
          ),
        ],
      ),
      Order(
        id: 'ord-1006',
        orderNo: 1006,
        customerId: 'demo-user-7',
        customerPhone: '9876506666',
        vendorId: 'f2',
        vendorName: 'Gaya Sweets & Snacks',
        riderId: 'r1',
        riderName: 'Demo Rider',
        idempotencyKey: 'seed-1006',
        status: OrderStatus.delivered,
        paymentMethod: PaymentMethod.upi,
        paymentStatus: PaymentStatus.paid,
        dropLat: 24.5632,
        dropLng: 84.7931,
        landmark: 'Near G.T. Road Bus Stand',
        distanceKm: 1.8,
        etaMinMins: 25,
        etaMaxMins: 35,
        deliveryOtp: '8301',
        itemTotalPaise: 31000,
        deliveryFeePaise: 1500,
        codFeePaise: 0,
        totalPaise: 32500,
        createdAt: now.subtract(const Duration(hours: 5)),
        items: const [
          OrderItemSnapshot(
            variantId: 'v6b',
            nameSnapshot: 'Rasgulla',
            variantSnapshot: '1 kg box',
            priceSnapshot: 24000,
            quantity: 1,
          ),
          OrderItemSnapshot(
            variantId: 'v6d',
            nameSnapshot: 'Hot Samosa',
            variantSnapshot: '6 pcs',
            priceSnapshot: 7000,
            quantity: 1,
          ),
        ],
        history: [
          OrderStatusEntry(
            status: OrderStatus.pending,
            createdAt: now.subtract(const Duration(hours: 5)),
          ),
          OrderStatusEntry(
            status: OrderStatus.delivered,
            createdAt: now.subtract(const Duration(hours: 4, minutes: 25)),
          ),
        ],
      ),
      Order(
        id: 'ord-1004',
        orderNo: 1004,
        customerId: 'demo-user-4',
        customerPhone: '9876503333',
        vendorId: 'f2',
        vendorName: 'Gaya Sweets & Snacks',
        riderId: 'r1',
        riderName: 'Demo Rider',
        idempotencyKey: 'seed-1004',
        status: OrderStatus.ready,
        paymentMethod: PaymentMethod.cod,
        paymentStatus: PaymentStatus.pending,
        dropLat: 24.5665,
        dropLng: 84.7892,
        landmark: 'Near College More petrol pump',
        note: 'Call once outside gate',
        distanceKm: 2.1,
        etaMinMins: 25,
        etaMaxMins: 35,
        deliveryOtp: '6428',
        itemTotalPaise: 24000,
        deliveryFeePaise: 2500,
        codFeePaise: 500,
        totalPaise: 27000,
        createdAt: now.subtract(const Duration(minutes: 15)),
        items: const [
          OrderItemSnapshot(
            variantId: 'v6b',
            nameSnapshot: 'Rasgulla',
            variantSnapshot: '1 kg box',
            priceSnapshot: 24000,
            quantity: 1,
          ),
        ],
        history: [
          OrderStatusEntry(
            status: OrderStatus.pending,
            createdAt: now.subtract(const Duration(minutes: 15)),
          ),
          OrderStatusEntry(
            status: OrderStatus.accepted,
            createdAt: now.subtract(const Duration(minutes: 13)),
          ),
          OrderStatusEntry(
            status: OrderStatus.preparing,
            createdAt: now.subtract(const Duration(minutes: 11)),
          ),
          OrderStatusEntry(
            status: OrderStatus.ready,
            createdAt: now.subtract(const Duration(minutes: 3)),
            note: 'Packed and ready for pickup',
          ),
        ],
      ),
      Order(
        id: 'ord-1005',
        orderNo: 1005,
        customerId: 'demo-user-5',
        customerPhone: '9876504444',
        vendorId: 'g1',
        vendorName: 'Gupta Kirana Store',
        riderId: 'r1',
        riderName: 'Demo Rider',
        idempotencyKey: 'seed-1005',
        status: OrderStatus.delivered,
        paymentMethod: PaymentMethod.cod,
        paymentStatus: PaymentStatus.paid,
        dropLat: 24.5592,
        dropLng: 84.7942,
        landmark: 'Station Road, near post office',
        distanceKm: 1.3,
        etaMinMins: 25,
        etaMaxMins: 35,
        deliveryOtp: '9104',
        itemTotalPaise: 16000,
        deliveryFeePaise: 1500,
        codFeePaise: 500,
        totalPaise: 18000,
        cashCollectedAt: now.subtract(const Duration(hours: 3)),
        createdAt: now.subtract(const Duration(hours: 4)),
        items: const [
          OrderItemSnapshot(
            variantId: 'v7',
            nameSnapshot: 'Sonam Rice',
            variantSnapshot: '1 kg',
            priceSnapshot: 6000,
            quantity: 1,
          ),
          OrderItemSnapshot(
            variantId: 'v9',
            nameSnapshot: 'Mustard Oil',
            variantSnapshot: '500 ml',
            priceSnapshot: 9500,
            quantity: 1,
          ),
        ],
        history: [
          OrderStatusEntry(
            status: OrderStatus.pending,
            createdAt: now.subtract(const Duration(hours: 4)),
          ),
          OrderStatusEntry(
            status: OrderStatus.delivered,
            createdAt: now.subtract(const Duration(hours: 3)),
          ),
        ],
      ),
      Order(
        id: 'ord-1003',
        orderNo: 1003,
        customerId: 'demo-user-2',
        customerPhone: '9876501111',
        vendorId: 'f1',
        vendorName: 'Sherghati Spice Dhaba',
        idempotencyKey: 'seed-1003',
        status: OrderStatus.pending,
        paymentMethod: PaymentMethod.upi,
        paymentStatus: PaymentStatus.paid,
        dropLat: 24.5642,
        dropLng: 84.7985,
        landmark: 'Near Govt. Hospital emergency gate',
        note: 'Less spicy please',
        distanceKm: 1.1,
        etaMinMins: 30,
        etaMaxMins: 40,
        deliveryOtp: '7193',
        itemTotalPaise: 24000,
        deliveryFeePaise: 1500,
        codFeePaise: 0,
        totalPaise: 25500,
        createdAt: now.subtract(const Duration(minutes: 2)),
        items: const [
          OrderItemSnapshot(
            variantId: 'v4',
            nameSnapshot: 'Chicken Curry',
            variantSnapshot: 'Full',
            priceSnapshot: 22000,
            quantity: 1,
          ),
          OrderItemSnapshot(
            variantId: 'v5',
            nameSnapshot: 'Tandoori Roti',
            variantSnapshot: '1 pc',
            priceSnapshot: 1000,
            quantity: 2,
          ),
        ],
        history: [
          OrderStatusEntry(
            status: OrderStatus.pending,
            createdAt: now.subtract(const Duration(minutes: 2)),
            note: 'Paid via PhonePe UPI',
          ),
        ],
      ),
      Order(
        id: 'ord-1002',
        orderNo: 1002,
        customerId: 'demo-user-3',
        customerPhone: '9876502222',
        vendorId: 'f1',
        vendorName: 'Sherghati Spice Dhaba',
        idempotencyKey: 'seed-1002',
        status: OrderStatus.preparing,
        paymentMethod: PaymentMethod.cod,
        paymentStatus: PaymentStatus.pending,
        dropLat: 24.5588,
        dropLng: 84.7911,
        landmark: 'Opposite SMJ College main gate',
        distanceKm: 2.3,
        etaMinMins: 35,
        etaMaxMins: 45,
        deliveryOtp: '3056',
        itemTotalPaise: 14000,
        deliveryFeePaise: 2500,
        codFeePaise: 500,
        totalPaise: 17000,
        createdAt: now.subtract(const Duration(minutes: 12)),
        items: const [
          OrderItemSnapshot(
            variantId: 'v5c',
            nameSnapshot: 'Veg Deluxe Thali',
            variantSnapshot: 'Regular',
            priceSnapshot: 14000,
            quantity: 1,
          ),
        ],
        history: [
          OrderStatusEntry(
            status: OrderStatus.pending,
            createdAt: now.subtract(const Duration(minutes: 12)),
          ),
          OrderStatusEntry(
            status: OrderStatus.accepted,
            createdAt: now.subtract(const Duration(minutes: 10)),
          ),
          OrderStatusEntry(
            status: OrderStatus.preparing,
            createdAt: now.subtract(const Duration(minutes: 8)),
          ),
        ],
      ),
      Order(
        id: 'ord-1001',
        orderNo: 1001,
        customerId: 'demo-user',
        customerPhone: '9876543210',
        vendorId: 'f1',
        vendorName: 'Sherghati Spice Dhaba',
        riderId: 'r1',
        riderName: 'Demo Rider',
        idempotencyKey: 'seed-1001',
        status: OrderStatus.delivered,
        paymentMethod: PaymentMethod.upi,
        paymentStatus: PaymentStatus.paid,
        dropLat: 24.5608,
        dropLng: 84.7968,
        landmark: 'Near NH19 Chowk, behind SBI branch',
        distanceKm: 1.4,
        etaMinMins: 30,
        etaMaxMins: 40,
        deliveryOtp: '4821',
        itemTotalPaise: 18000,
        deliveryFeePaise: 1500,
        codFeePaise: 0,
        totalPaise: 19500,
        createdAt: now.subtract(const Duration(days: 2, hours: 3)),
        items: const [
          OrderItemSnapshot(
            variantId: 'v2',
            nameSnapshot: 'Paneer Butter Masala',
            variantSnapshot: 'Full',
            priceSnapshot: 16000,
            quantity: 1,
          ),
          OrderItemSnapshot(
            variantId: 'v5',
            nameSnapshot: 'Tandoori Roti',
            variantSnapshot: '1 pc',
            priceSnapshot: 1000,
            quantity: 2,
          ),
        ],
        history: [
          OrderStatusEntry(
            status: OrderStatus.pending,
            createdAt: now.subtract(const Duration(days: 2, hours: 3)),
          ),
          OrderStatusEntry(
            status: OrderStatus.accepted,
            createdAt: now.subtract(const Duration(days: 2, hours: 2, minutes: 58)),
          ),
          OrderStatusEntry(
            status: OrderStatus.preparing,
            createdAt: now.subtract(const Duration(days: 2, hours: 2, minutes: 55)),
          ),
          OrderStatusEntry(
            status: OrderStatus.ready,
            createdAt: now.subtract(const Duration(days: 2, hours: 2, minutes: 40)),
          ),
          OrderStatusEntry(
            status: OrderStatus.outForDelivery,
            createdAt: now.subtract(const Duration(days: 2, hours: 2, minutes: 35)),
          ),
          OrderStatusEntry(
            status: OrderStatus.delivered,
            createdAt: now.subtract(const Duration(days: 2, hours: 2, minutes: 24)),
          ),
        ],
      ),
    ];
  }

  PlatformSettings get _settings => _platformSettings;

  late PlatformSettings _platformSettings;
  late List<Vendor> _vendors;
  late List<Category> _categories;
  late List<Product> _products;
  late List<Address> _addresses;
  late List<Rider> _riders;
  late List<RiderCashDeposit> _cashDeposits;
  late List<VendorPayout> _payouts;
  late List<AdminAuditEntry> _auditLogs;
  late List<Order> _orders;
  int _nextOrderNo = 1008;
  int _vendorCounter = 10;
  int _riderCounter = 10;
  int _payoutCounter = 2;
  int _depositCounter = 2;
  int _auditCounter = 3;
  int _addressCounter = 3;
  int _catCounter = 20;
  int _itemCounter = 20;
  int _variantCounter = 40;
  final Map<String, int> _otpAttempts = {};
  final Map<String, DateTime> _otpCooldownUntil = {};
  final Random _rng = Random.secure();

  static const Map<OrderStatus, Set<OrderStatus>> _vendorAllowedTransitions = {
    OrderStatus.pending: {OrderStatus.accepted, OrderStatus.rejected},
    OrderStatus.accepted: {OrderStatus.preparing},
    OrderStatus.preparing: {OrderStatus.ready},
  };

  Vendor _requireOwnedVendor(String vendorId, String ownerId) {
    final found = _vendors.where((v) => v.id == vendorId);
    if (found.isEmpty) {
      throw const RepositoryException('Shop not found', code: 'NOT_FOUND');
    }
    final shop = found.first;
    if (shop.ownerId != ownerId) {
      throw const RepositoryException(
        'You do not have permission to manage this shop.',
        code: 'FORBIDDEN',
      );
    }
    return shop;
  }

  Vendor _withDistance(Vendor v, double? nearLat, double? nearLng) {
    if (nearLat == null || nearLng == null) return v;
    final km = deliveryDistanceKm(
      shopLat: v.lat,
      shopLng: v.lng,
      dropLat: nearLat,
      dropLng: nearLng,
      roadFactor: _settings.roadFactor,
    );
    return Vendor(
      id: v.id,
      ownerId: v.ownerId,
      type: v.type,
      name: v.name,
      address: v.address,
      tagline: v.tagline,
      lat: v.lat,
      lng: v.lng,
      isOpen: v.isOpen,
      isActive: v.isActive,
      prepTimeMins: v.prepTimeMins,
      distanceKm: km,
      fssaiNo: v.fssaiNo,
      commissionBps: v.commissionBps,
    );
  }

  @override
  Future<PlatformSettings> settings() async => _settings;

  @override
  Future<OtpSendResult> sendPhoneOtp(String phone10) async {
    final err = Validators.validatePhone(phone10);
    if (err != null) throw RepositoryException(err, code: 'INVALID_PHONE');
    final phone = Validators.normalizePhone(phone10);
    final until = _otpCooldownUntil[phone];
    if (until != null && DateTime.now().isBefore(until)) {
      final wait = until.difference(DateTime.now()).inSeconds + 1;
      throw RepositoryException(
        'Please wait ${wait}s before requesting another OTP.',
        code: 'RATE_LIMIT',
      );
    }
    _otpAttempts[phone] = 5;
    _otpCooldownUntil[phone] = DateTime.now().add(const Duration(seconds: 60));
    return const OtpSendResult(
      resendAfterSeconds: 60,
      expiresInSeconds: 300,
      attemptsRemaining: 5,
    );
  }

  @override
  Future<String> verifyPhoneOtp(String phone10, String code) async {
    final phoneErr = Validators.validatePhone(phone10);
    if (phoneErr != null) throw RepositoryException(phoneErr, code: 'INVALID_PHONE');
    final otpErr = Validators.validateOtp(code);
    if (otpErr != null) throw RepositoryException(otpErr, code: 'INVALID_OTP');

    final phone = Validators.normalizePhone(phone10);
    final remaining = _otpAttempts[phone] ?? 5;
    if (remaining <= 0) {
      throw const RepositoryException(
        'Too many invalid attempts. Please request a new OTP.',
        code: 'OTP_LOCKED',
      );
    }

    if (code.trim() == '000000') {
      final left = remaining - 1;
      _otpAttempts[phone] = left;
      throw RepositoryException(
        left > 0
            ? 'Invalid OTP. $left attempts left.'
            : 'Too many invalid attempts. Request a new OTP.',
        code: 'OTP_MISMATCH',
      );
    }

    _otpAttempts.remove(phone);
    _otpCooldownUntil.remove(phone);
    return phone;
  }

  @override
  Future<List<Address>> addresses() async => List.unmodifiable(_addresses);

  @override
  Future<Address> addAddress({
    required String label,
    required double lat,
    required double lng,
    required String landmark,
  }) async {
    if (!isDropInTownRadius(dropLat: lat, dropLng: lng, settings: _settings)) {
      throw RepositoryException(
        'This pin is outside our ${_settings.radiusKm.toStringAsFixed(0)} km Sherghati delivery zone.',
        code: 'OUT_OF_ZONE',
      );
    }
    final landmarkErr = Validators.validateLandmark(landmark);
    if (landmarkErr != null) {
      throw RepositoryException(landmarkErr, code: 'INVALID_LANDMARK');
    }

    final address = Address(
      id: 'addr-${_addressCounter++}',
      label: label.trim(),
      lat: lat,
      lng: lng,
      landmark: landmark.trim(),
    );
    _addresses = [address, ..._addresses];
    return address;
  }

  @override
  Future<void> deleteAddress(String id) async {
    _addresses = _addresses.where((a) => a.id != id).toList();
  }

  @override
  Future<List<Vendor>> vendors(
    VendorType type,
    String query, {
    double? nearLat,
    double? nearLng,
  }) async {
    final q = query.trim().toLowerCase();
    return _vendors
        .where((v) {
          if (!v.isActive || v.type != type) return false;
          if (q.isEmpty) return true;
          return v.name.toLowerCase().contains(q) ||
              v.tagline.toLowerCase().contains(q) ||
              _products.any(
                (p) => p.vendorId == v.id && p.name.toLowerCase().contains(q),
              );
        })
        .map((v) => _withDistance(v, nearLat, nearLng))
        .toList();
  }

  @override
  Future<Vendor> vendor(String id, {double? nearLat, double? nearLng}) async {
    final found = _vendors.where((v) => v.id == id);
    if (found.isEmpty) {
      throw const RepositoryException('Shop not found', code: 'NOT_FOUND');
    }
    return _withDistance(found.first, nearLat, nearLng);
  }

  @override
  Future<List<Product>> products(String vendorId) async =>
      _products.where((p) => p.vendorId == vendorId).toList();

  @override
  Future<Quote> quote(
    String vendorId,
    Map<String, int> qtyByVariant,
    PaymentMethod method, {
    double? dropLat,
    double? dropLng,
  }) async {
    final shop = await vendor(vendorId);
    if (!shop.isOpen) {
      throw const RepositoryException('This shop is currently closed.', code: 'SHOP_CLOSED');
    }

    final double km;
    if (dropLat != null && dropLng != null) {
      if (!isDropInTownRadius(dropLat: dropLat, dropLng: dropLng, settings: _settings)) {
        throw RepositoryException(
          'Drop pin is outside our ${_settings.radiusKm.toStringAsFixed(0)} km Sherghati town zone.',
          code: 'OUT_OF_TOWN_ZONE',
        );
      }
      km = deliveryDistanceKm(
        shopLat: shop.lat,
        shopLng: shop.lng,
        dropLat: dropLat,
        dropLng: dropLng,
        roadFactor: _settings.roadFactor,
      );
    } else {
      km = shop.distanceKm;
    }

    if (km > _settings.radiusKm) {
      throw RepositoryException(
        'Delivery distance (${km.toStringAsFixed(1)} km) exceeds our ${_settings.radiusKm.toStringAsFixed(0)} km limit.',
        code: 'OUT_OF_DELIVERY_RANGE',
      );
    }

    final variantMap = {
      for (final p in _products)
        if (p.vendorId == vendorId)
          for (final v in p.variants) v.id: (p, v),
    };

    var itemTotal = 0;
    for (final entry in qtyByVariant.entries) {
      if (entry.value <= 0) continue;
      final pair = variantMap[entry.key];
      if (pair == null) {
        throw const RepositoryException('One or more items are unavailable.', code: 'INVALID_ITEM');
      }
      if (!pair.$1.inStock || !pair.$2.inStock) {
        throw RepositoryException(
          '${pair.$1.name} (${pair.$2.label}) is out of stock.',
          code: 'OUT_OF_STOCK',
        );
      }
      itemTotal += pair.$2.pricePaise * entry.value;
    }
    if (itemTotal <= 0) {
      throw const RepositoryException('Your cart is empty.', code: 'EMPTY_CART');
    }

    final deliveryFee = computeDeliveryFeePaise(km, _settings.feeTiers);
    final codFee = method == PaymentMethod.cod ? computeCodFeePaise(km, _settings) : 0;

    if (method == PaymentMethod.cod &&
        (itemTotal + deliveryFee + codFee) > _settings.codMaxPaise) {
      throw const RepositoryException(
        'Order total exceeds the Cash on Delivery limit (₹2,000). Please pay by UPI.',
        code: 'COD_LIMIT',
      );
    }

    final (etaMin, etaMax) = computeEtaRange(shop.prepTimeMins, km);
    return Quote(
      vendorId: vendorId,
      distanceKm: km,
      itemTotalPaise: itemTotal,
      deliveryFeePaise: deliveryFee,
      codFeePaise: codFee,
      etaMin: etaMin,
      etaMax: etaMax,
    );
  }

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
  }) async {
    final existing = _orders.where((o) => o.idempotencyKey == idempotencyKey);
    if (existing.isNotEmpty) return existing.first;

    final landmarkErr = Validators.validateLandmark(landmark);
    if (landmarkErr != null) {
      throw RepositoryException(landmarkErr, code: 'INVALID_LANDMARK');
    }
    final phoneErr = Validators.validatePhone(customerPhone);
    if (phoneErr != null) {
      throw RepositoryException(phoneErr, code: 'PHONE_REQUIRED');
    }

    final q = await quote(
      vendorId,
      qtyByVariant,
      paymentMethod,
      dropLat: dropLat,
      dropLng: dropLng,
    );
    final shop = await vendor(vendorId);

    final variantMap = {
      for (final p in _products)
        if (p.vendorId == vendorId)
          for (final v in p.variants) v.id: (p, v),
    };
    final items = qtyByVariant.entries
        .where((e) => e.value > 0)
        .map((e) {
          final (p, v) = variantMap[e.key]!;
          return OrderItemSnapshot(
            variantId: v.id,
            nameSnapshot: p.name,
            variantSnapshot: v.label,
            priceSnapshot: v.pricePaise,
            quantity: e.value,
          );
        })
        .toList();

    final orderNo = _nextOrderNo++;
    final otp = (1000 + _rng.nextInt(9000)).toString();
    final now = DateTime.now();

    final order = Order(
      id: 'ord-$orderNo',
      orderNo: orderNo,
      customerId: 'demo-user',
      customerPhone: Validators.normalizePhone(customerPhone),
      vendorId: vendorId,
      vendorName: shop.name,
      idempotencyKey: idempotencyKey,
      status: OrderStatus.pending,
      paymentMethod: paymentMethod,
      paymentStatus: paymentMethod == PaymentMethod.upi
          ? PaymentStatus.paid
          : PaymentStatus.pending,
      dropLat: dropLat,
      dropLng: dropLng,
      landmark: landmark.trim(),
      note: note?.trim().isEmpty ?? true ? null : note!.trim(),
      distanceKm: q.distanceKm,
      etaMinMins: q.etaMin,
      etaMaxMins: q.etaMax,
      deliveryOtp: otp,
      itemTotalPaise: q.itemTotalPaise,
      deliveryFeePaise: q.deliveryFeePaise,
      codFeePaise: q.codFeePaise,
      totalPaise: q.totalPaise,
      createdAt: now,
      items: items,
      history: [
        OrderStatusEntry(
          status: OrderStatus.pending,
          createdAt: now,
          note: paymentMethod == PaymentMethod.upi
              ? 'Demo UPI payment marked paid'
              : 'Cash on delivery selected',
        ),
      ],
    );

    _platformSettings = const PlatformSettings(
      centerLat: AppConfig.defaultCenterLat,
      centerLng: AppConfig.defaultCenterLng,
      radiusKm: AppConfig.defaultRadiusKm,
      roadFactor: AppConfig.defaultRoadFactor,
      codBasePaise: 500,
      codBaseKm: 2.0,
      codPerKmPaise: 125,
      codMaxPaise: 200000,
      feeTiers: [
        FeeTier(upToKm: 2, feePaise: 1500),
        FeeTier(upToKm: 4, feePaise: 2500),
        FeeTier(upToKm: 6, feePaise: 3500),
      ],
    );

    _payouts = [
      VendorPayout(
        id: 'pay-1',
        vendorId: 'f1',
        vendorName: 'Sherghati Spice Dhaba',
        amountPaise: 10000,
        periodFrom: now.subtract(const Duration(days: 7)),
        periodTo: now.subtract(const Duration(days: 1)),
        reference: 'UPI-TXN-20261228-001',
        createdAt: now.subtract(const Duration(days: 1)),
      ),
    ];

    _auditLogs = [
      AdminAuditEntry(
        id: 'aud-1',
        actorId: 'demo-admin',
        action: 'VERIFY_RIDER',
        entity: 'Rider',
        entityId: 'r1',
        summary: 'Verified rider Demo Rider (Aadhaar XXXX-4321)',
        createdAt: now.subtract(const Duration(days: 30)),
      ),
      AdminAuditEntry(
        id: 'aud-2',
        actorId: 'demo-admin',
        action: 'RECORD_PAYOUT',
        entity: 'VendorPayout',
        entityId: 'pay-1',
        summary: 'Paid ₹100 to Sherghati Spice Dhaba',
        createdAt: now.subtract(const Duration(days: 1)),
      ),
    ];

    _orders = [
      Order(
        id: 'ord-1007',
        orderNo: 1007,
        customerId: 'demo-user-6',
        customerPhone: '9876505555',
        vendorId: 'f2',
        vendorName: 'Gaya Sweets & Snacks',
        idempotencyKey: 'seed-1007',
        status: OrderStatus.cancelled,
        paymentMethod: PaymentMethod.upi,
        paymentStatus: PaymentStatus.refundPending,
        dropLat: 24.5612,
        dropLng: 84.7990,
        landmark: 'Near Main Bazaar mosque',
        distanceKm: 1.5,
        etaMinMins: 25,
        etaMaxMins: 35,
        deliveryOtp: '5512',
        itemTotalPaise: 12000,
        deliveryFeePaise: 1500,
        codFeePaise: 0,
        totalPaise: 13500,
        cancelReason: 'Customer changed mind before prep',
        createdAt: now.subtract(const Duration(hours: 1, minutes: 20)),
        items: const [
          OrderItemSnapshot(
            variantId: 'v6',
            nameSnapshot: 'Rasgulla',
            variantSnapshot: '4 pcs',
            priceSnapshot: 6000,
            quantity: 2,
          ),
        ],
        history: [
          OrderStatusEntry(
            status: OrderStatus.pending,
            createdAt: now.subtract(const Duration(hours: 1, minutes: 20)),
          ),
          OrderStatusEntry(
            status: OrderStatus.cancelled,
            createdAt: now.subtract(const Duration(hours: 1, minutes: 17)),
            note: 'Customer changed mind before prep',
          ),
        ],
      ),
      Order(
        id: 'ord-1006',
        orderNo: 1006,
        customerId: 'demo-user-7',
        customerPhone: '9876506666',
        vendorId: 'f2',
        vendorName: 'Gaya Sweets & Snacks',
        riderId: 'r1',
        riderName: 'Demo Rider',
        idempotencyKey: 'seed-1006',
        status: OrderStatus.delivered,
        paymentMethod: PaymentMethod.upi,
        paymentStatus: PaymentStatus.paid,
        dropLat: 24.5632,
        dropLng: 84.7931,
        landmark: 'Near G.T. Road Bus Stand',
        distanceKm: 1.8,
        etaMinMins: 25,
        etaMaxMins: 35,
        deliveryOtp: '8301',
        itemTotalPaise: 31000,
        deliveryFeePaise: 1500,
        codFeePaise: 0,
        totalPaise: 32500,
        createdAt: now.subtract(const Duration(hours: 5)),
        items: const [
          OrderItemSnapshot(
            variantId: 'v6b',
            nameSnapshot: 'Rasgulla',
            variantSnapshot: '1 kg box',
            priceSnapshot: 24000,
            quantity: 1,
          ),
          OrderItemSnapshot(
            variantId: 'v6d',
            nameSnapshot: 'Hot Samosa',
            variantSnapshot: '6 pcs',
            priceSnapshot: 7000,
            quantity: 1,
          ),
        ],
        history: [
          OrderStatusEntry(
            status: OrderStatus.pending,
            createdAt: now.subtract(const Duration(hours: 5)),
          ),
          OrderStatusEntry(
            status: OrderStatus.delivered,
            createdAt: now.subtract(const Duration(hours: 4, minutes: 25)),
          ),
        ],
      ),order, ..._orders];
    return order;
  }

  @override
  Future<List<Order>> orders() async => List.unmodifiable(_orders);

  @override
  Future<Order> order(String id) async {
    final found = _orders.where((o) => o.id == id);
    if (found.isEmpty) {
      throw const RepositoryException('Order not found', code: 'NOT_FOUND');
    }
    return found.first;
  }

  @override
  Future<Order> cancelOrder(String id, {required String reason}) async {
    final current = await order(id);
    if (!current.status.canCustomerCancel) {
      throw const RepositoryException(
        'This order can no longer be cancelled because the shop has started preparing it.',
        code: 'CANCEL_NOT_ALLOWED',
      );
    }

    final trimmed = reason.trim().isEmpty ? 'Cancelled by customer' : reason.trim();
    final updated = _copyOrder(
      current,
      status: OrderStatus.cancelled,
      paymentStatus: current.paymentStatus == PaymentStatus.paid
          ? PaymentStatus.refundPending
          : current.paymentStatus,
      cancelReason: trimmed,
      noteEntry: OrderStatusEntry(
        status: OrderStatus.cancelled,
        createdAt: DateTime.now(),
        note: trimmed,
      ),
    );

    _orders = _orders.map((o) => o.id == id ? updated : o).toList();
    return updated;
  }

  // ---- Vendor operations ----

  @override
  Future<Vendor> vendorByOwner(String ownerId) async {
    final found = _vendors.where((v) => v.ownerId == ownerId);
    if (found.isEmpty) {
      throw const RepositoryException(
        'No shop is linked to this vendor account.',
        code: 'NOT_FOUND',
      );
    }
    return found.first;
  }

  @override
  Future<Vendor> setVendorOpen(
    String vendorId,
    bool isOpen, {
    required String ownerId,
  }) async {
    final shop = _requireOwnedVendor(vendorId, ownerId);
    final updated = Vendor(
      id: shop.id,
      ownerId: shop.ownerId,
      type: shop.type,
      name: shop.name,
      address: shop.address,
      tagline: shop.tagline,
      lat: shop.lat,
      lng: shop.lng,
      isOpen: isOpen,
      isActive: shop.isActive,
      prepTimeMins: shop.prepTimeMins,
      distanceKm: shop.distanceKm,
      fssaiNo: shop.fssaiNo,
      commissionBps: shop.commissionBps,
    );
    _vendors = _vendors.map((v) => v.id == vendorId ? updated : v).toList();
    return updated;
  }

  @override
  Future<List<Category>> vendorCategories(
    String vendorId, {
    required String ownerId,
  }) async {
    _requireOwnedVendor(vendorId, ownerId);
    final list = _categories.where((c) => c.vendorId == vendorId).toList()
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    return list;
  }

  @override
  Future<Category> addCategory(
    String vendorId,
    String name, {
    required String ownerId,
  }) async {
    _requireOwnedVendor(vendorId, ownerId);
    final trimmed = name.trim();
    if (trimmed.isEmpty || trimmed.length > 50) {
      throw const RepositoryException(
        'Category name must be between 1 and 50 characters.',
        code: 'INVALID_CATEGORY',
      );
    }
    final duplicate = _categories.any(
      (c) => c.vendorId == vendorId && c.name.toLowerCase() == trimmed.toLowerCase(),
    );
    if (duplicate) {
      throw const RepositoryException(
        'A category with that name already exists.',
        code: 'DUPLICATE_CATEGORY',
      );
    }
    final nextOrder = _categories.where((c) => c.vendorId == vendorId).length + 1;
    final category = Category(
      id: 'c-${_catCounter++}',
      vendorId: vendorId,
      name: trimmed,
      sortOrder: nextOrder,
    );
    _categories = [..._categories, category];
    return category;
  }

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
  }) async {
    final shop = _requireOwnedVendor(vendorId, ownerId);
    final trimmedName = name.trim();
    if (trimmedName.isEmpty || trimmedName.length > 80) {
      throw const RepositoryException(
        'Item name must be between 1 and 80 characters.',
        code: 'INVALID_ITEM_NAME',
      );
    }
    final catMatch = _categories.where((c) => c.id == categoryId && c.vendorId == vendorId);
    if (catMatch.isEmpty) {
      throw const RepositoryException('Category not found for this shop.', code: 'NOT_FOUND');
    }
    final category = catMatch.first;
    final vegFlag = shop.type == VendorType.grocery ? null : (isVeg ?? true);

    if (itemId == null) {
      final item = Product(
        id: 'p-${_itemCounter++}',
        vendorId: vendorId,
        categoryId: category.id,
        categoryName: category.name,
        name: trimmedName,
        description: description.trim(),
        isVeg: vegFlag,
        inStock: inStock,
        variants: const [],
      );
      _products = [..._products, item];
      return item;
    }

    final existingIdx = _products.indexWhere((p) => p.id == itemId && p.vendorId == vendorId);
    if (existingIdx == -1) {
      throw const RepositoryException('Menu item not found.', code: 'NOT_FOUND');
    }
    final existing = _products[existingIdx];
    final updated = Product(
      id: existing.id,
      vendorId: vendorId,
      categoryId: category.id,
      categoryName: category.name,
      name: trimmedName,
      description: description.trim(),
      isVeg: vegFlag,
      inStock: inStock,
      variants: existing.variants,
    );
    _products = [
      for (final p in _products) p.id == itemId ? updated : p,
    ];
    return updated;
  }

  @override
  Future<Product> toggleItemStock(
    String vendorId,
    String itemId,
    bool inStock, {
    required String ownerId,
  }) async {
    _requireOwnedVendor(vendorId, ownerId);
    final idx = _products.indexWhere((p) => p.id == itemId && p.vendorId == vendorId);
    if (idx == -1) {
      throw const RepositoryException('Menu item not found.', code: 'NOT_FOUND');
    }
    final existing = _products[idx];
    final updated = Product(
      id: existing.id,
      vendorId: existing.vendorId,
      categoryId: existing.categoryId,
      categoryName: existing.categoryName,
      name: existing.name,
      description: existing.description,
      isVeg: existing.isVeg,
      inStock: inStock,
      variants: existing.variants,
    );
    _products = [
      for (final p in _products) p.id == itemId ? updated : p,
    ];
    return updated;
  }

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
    _requireOwnedVendor(vendorId, ownerId);
    final trimmed = label.trim();
    if (trimmed.isEmpty || trimmed.length > 40) {
      throw const RepositoryException(
        'Variant label must be between 1 and 40 characters.',
        code: 'INVALID_VARIANT_LABEL',
      );
    }
    if (pricePaise <= 0) {
      throw const RepositoryException(
        'Price must be greater than ₹0.',
        code: 'INVALID_PRICE',
      );
    }

    final idx = _products.indexWhere((p) => p.id == itemId && p.vendorId == vendorId);
    if (idx == -1) {
      throw const RepositoryException('Menu item not found.', code: 'NOT_FOUND');
    }
    final existing = _products[idx];
    final List<Variant> nextVariants;
    if (variantId == null) {
      nextVariants = [
        ...existing.variants,
        Variant('v-${_variantCounter++}', trimmed, pricePaise, inStock: inStock),
      ];
    } else {
      final hasVariant = existing.variants.any((v) => v.id == variantId);
      if (!hasVariant) {
        throw const RepositoryException('Variant not found.', code: 'NOT_FOUND');
      }
      nextVariants = [
        for (final v in existing.variants)
          v.id == variantId
              ? Variant(v.id, trimmed, pricePaise, inStock: inStock)
              : v,
      ];
    }

    final updated = Product(
      id: existing.id,
      vendorId: existing.vendorId,
      categoryId: existing.categoryId,
      categoryName: existing.categoryName,
      name: existing.name,
      description: existing.description,
      isVeg: existing.isVeg,
      inStock: existing.inStock,
      variants: nextVariants,
    );
    _products = [
      for (final p in _products) p.id == itemId ? updated : p,
    ];
    return updated;
  }

  @override
  Future<Product> toggleVariantStock(
    String vendorId,
    String itemId,
    String variantId,
    bool inStock, {
    required String ownerId,
  }) async {
    _requireOwnedVendor(vendorId, ownerId);
    final idx = _products.indexWhere((p) => p.id == itemId && p.vendorId == vendorId);
    if (idx == -1) {
      throw const RepositoryException('Menu item not found.', code: 'NOT_FOUND');
    }
    final existing = _products[idx];
    final updated = Product(
      id: existing.id,
      vendorId: existing.vendorId,
      categoryId: existing.categoryId,
      categoryName: existing.categoryName,
      name: existing.name,
      description: existing.description,
      isVeg: existing.isVeg,
      inStock: existing.inStock,
      variants: [
        for (final v in existing.variants)
          v.id == variantId ? Variant(v.id, v.label, v.pricePaise, inStock: inStock) : v,
      ],
    );
    _products = [
      for (final p in _products) p.id == itemId ? updated : p,
    ];
    return updated;
  }

  @override
  Future<List<Order>> vendorOrders(
    String vendorId, {
    required String ownerId,
  }) async {
    _requireOwnedVendor(vendorId, ownerId);
    final list = _orders.where((o) => o.vendorId == vendorId).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  @override
  Future<Order> vendorTransitionOrder({
    required String vendorId,
    required String ownerId,
    required String orderId,
    required OrderStatus nextStatus,
    String? reason,
  }) async {
    _requireOwnedVendor(vendorId, ownerId);
    final idx = _orders.indexWhere((o) => o.id == orderId && o.vendorId == vendorId);
    if (idx == -1) {
      throw const RepositoryException('Order not found for this shop.', code: 'NOT_FOUND');
    }
    final current = _orders[idx];
    final allowed = _vendorAllowedTransitions[current.status] ?? const <OrderStatus>{};
    if (!allowed.contains(nextStatus)) {
      throw RepositoryException(
        'Cannot move order from ${current.status.label} to ${nextStatus.label}.',
        code: 'INVALID_TRANSITION',
      );
    }

    final noteText = (reason != null && reason.trim().isNotEmpty)
        ? reason.trim()
        : 'Updated by shop';
    final updated = _copyOrder(
      current,
      status: nextStatus,
      paymentStatus: (nextStatus == OrderStatus.rejected &&
              current.paymentStatus == PaymentStatus.paid)
          ? PaymentStatus.refundPending
          : current.paymentStatus,
      cancelReason: nextStatus == OrderStatus.rejected ? noteText : current.cancelReason,
      noteEntry: OrderStatusEntry(
        status: nextStatus,
        createdAt: DateTime.now(),
        note: noteText,
      ),
    );
    _orders = _orders.map((o) => o.id == orderId ? updated : o).toList();
    return updated;
  }

  // ---- Rider operations ----

  Rider _requireOwnedRider(String riderId, String userId) {
    final found = _riders.where((r) => r.id == riderId);
    if (found.isEmpty) {
      throw const RepositoryException('Rider profile not found.', code: 'NOT_FOUND');
    }
    final rider = found.first;
    if (rider.userId != userId) {
      throw const RepositoryException(
        'You do not have permission to access this rider account.',
        code: 'FORBIDDEN',
      );
    }
    return rider;
  }

  @override
  Future<Rider> riderByUser(String userId) async {
    final found = _riders.where((r) => r.userId == userId);
    if (found.isEmpty) {
      throw const RepositoryException(
        'No rider profile is linked to this account.',
        code: 'NOT_FOUND',
      );
    }
    return found.first;
  }

  @override
  Future<Rider> setRiderAvailable(
    String riderId,
    bool isAvailable, {
    required String userId,
  }) async {
    final rider = _requireOwnedRider(riderId, userId);
    if (isAvailable && !rider.isVerified) {
      throw const RepositoryException(
        'Admin must verify your account before you can go online.',
        code: 'UNVERIFIED_RIDER',
      );
    }
    final updated = Rider(
      id: rider.id,
      userId: rider.userId,
      name: rider.name,
      contactPhone: rider.contactPhone,
      vehicleNumber: rider.vehicleNumber,
      dlNumber: rider.dlNumber,
      aadhaarLast4: rider.aadhaarLast4,
      isVerified: rider.isVerified,
      verifiedAt: rider.verifiedAt,
      isAvailable: isAvailable,
      lastAssignedAt: rider.lastAssignedAt,
      lastLat: rider.lastLat,
      lastLng: rider.lastLng,
      locationAt: rider.locationAt,
    );
    _riders = _riders.map((r) => r.id == riderId ? updated : r).toList();
    return updated;
  }

  @override
  Future<Rider> updateRiderLocation(
    String riderId, {
    required String userId,
    required double lat,
    required double lng,
  }) async {
    final rider = _requireOwnedRider(riderId, userId);
    final updated = Rider(
      id: rider.id,
      userId: rider.userId,
      name: rider.name,
      contactPhone: rider.contactPhone,
      vehicleNumber: rider.vehicleNumber,
      dlNumber: rider.dlNumber,
      aadhaarLast4: rider.aadhaarLast4,
      isVerified: rider.isVerified,
      verifiedAt: rider.verifiedAt,
      isAvailable: rider.isAvailable,
      lastAssignedAt: rider.lastAssignedAt,
      lastLat: lat,
      lastLng: lng,
      locationAt: DateTime.now(),
    );
    _riders = _riders.map((r) => r.id == riderId ? updated : r).toList();
    return updated;
  }

  @override
  Future<List<Order>> riderOrders(
    String riderId, {
    required String userId,
  }) async {
    _requireOwnedRider(riderId, userId);
    final list = _orders.where((o) => o.riderId == riderId).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  @override
  Future<Order> riderPickUpOrder({
    required String riderId,
    required String userId,
    required String orderId,
  }) async {
    _requireOwnedRider(riderId, userId);
    final idx = _orders.indexWhere((o) => o.id == orderId && o.riderId == riderId);
    if (idx == -1) {
      throw const RepositoryException(
        'Assigned order not found for this rider.',
        code: 'NOT_FOUND',
      );
    }
    final current = _orders[idx];
    if (current.status != OrderStatus.ready) {
      throw RepositoryException(
        'Order must be Ready before pickup (currently ${current.status.label}).',
        code: 'INVALID_TRANSITION',
      );
    }
    final updated = _copyOrder(
      current,
      status: OrderStatus.outForDelivery,
      noteEntry: OrderStatusEntry(
        status: OrderStatus.outForDelivery,
        createdAt: DateTime.now(),
        note: 'Picked up by rider',
      ),
    );
    _orders = _orders.map((o) => o.id == orderId ? updated : o).toList();
    return updated;
  }

  @override
  Future<Order> riderDeliverOrder({
    required String riderId,
    required String userId,
    required String orderId,
    required String otp,
  }) async {
    _requireOwnedRider(riderId, userId);
    final otpErr = Validators.validateDeliveryOtp(otp);
    if (otpErr != null) {
      throw RepositoryException(otpErr, code: 'INVALID_OTP');
    }
    final idx = _orders.indexWhere((o) => o.id == orderId && o.riderId == riderId);
    if (idx == -1) {
      throw const RepositoryException(
        'Assigned order not found for this rider.',
        code: 'NOT_FOUND',
      );
    }
    final current = _orders[idx];
    if (current.status != OrderStatus.outForDelivery) {
      throw RepositoryException(
        'Order must be Out for delivery before completing (currently ${current.status.label}).',
        code: 'INVALID_TRANSITION',
      );
    }
    if (otp.trim() != current.deliveryOtp) {
      throw const RepositoryException(
        'Incorrect delivery OTP. Ask the customer for the 4-digit code.',
        code: 'OTP_MISMATCH',
      );
    }
    final now = DateTime.now();
    final isCod = current.paymentMethod == PaymentMethod.cod;
    final updated = _copyOrder(
      current,
      status: OrderStatus.delivered,
      paymentStatus: isCod ? PaymentStatus.paid : current.paymentStatus,
      cashCollectedAt: isCod ? now : current.cashCollectedAt,
      noteEntry: OrderStatusEntry(
        status: OrderStatus.delivered,
        createdAt: now,
        note: isCod ? 'Delivered and COD collected' : 'Delivered (UPI)',
      ),
    );
    _orders = _orders.map((o) => o.id == orderId ? updated : o).toList();
    return updated;
  }

  @override
  Future<RiderCashSummary> riderCashSummary(
    String riderId, {
    required String userId,
  }) async {
    _requireOwnedRider(riderId, userId);
    final collected = _orders
        .where((o) =>
            o.riderId == riderId &&
            o.status == OrderStatus.delivered &&
            o.paymentMethod == PaymentMethod.cod)
        .fold(0, (sum, o) => sum + o.totalPaise);
    final deposits = _cashDeposits.where((d) => d.riderId == riderId).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final deposited = deposits.fold(0, (sum, d) => sum + d.amountPaise);
    return RiderCashSummary(
      collectedCodPaise: collected,
      depositedPaise: deposited,
      deposits: deposits,
    );
  }

  // ---- Admin operations ----

  void _requireAdmin(Role callerRole) {
    if (callerRole != Role.admin) {
      throw const RepositoryException(
        'Admin privileges required for this action.',
        code: 'FORBIDDEN',
      );
    }
  }

  void _logAudit({
    required String actorId,
    required String action,
    required String entity,
    required String entityId,
    required String summary,
  }) {
    _auditLogs = [
      AdminAuditEntry(
        id: 'aud-${_auditCounter++}',
        actorId: actorId,
        action: action,
        entity: entity,
        entityId: entityId,
        summary: summary,
        createdAt: DateTime.now(),
      ),
      ..._auditLogs,
    ];
  }

  bool _inRange(DateTime dt, AdminDateRange range) {
    final now = DateTime.now();
    return switch (range) {
      AdminDateRange.today =>
        dt.year == now.year && dt.month == now.month && dt.day == now.day,
      AdminDateRange.last7Days => dt.isAfter(now.subtract(const Duration(days: 7))),
      AdminDateRange.last30Days => dt.isAfter(now.subtract(const Duration(days: 30))),
      AdminDateRange.allTime => true,
    };
  }

  int _commissionFor(Order order) {
    final vendor = _vendors.where((v) => v.id == order.vendorId).firstOrNull;
    final bps = vendor?.commissionBps ?? 1200;
    return (order.itemTotalPaise * bps / 10000).round();
  }

  @override
  Future<AdminOverviewMetrics> adminOverview({
    required Role callerRole,
    AdminDateRange range = AdminDateRange.allTime,
  }) async {
    _requireAdmin(callerRole);
    final scopedOrders = _orders.where((o) => _inRange(o.createdAt, range)).toList();

    int active = 0;
    int delivered = 0;
    int customerCancelled = 0;
    int vendorRejected = 0;
    int unassigned = 0;
    int pendingRefundCount = 0;
    int pendingRefundPaise = 0;
    int gmvPaise = 0;
    int itemGmvPaise = 0;
    int commissionProfitPaise = 0;
    int deliveryFeesPaise = 0;
    int codFeesPaise = 0;
    int netPayableTotal = 0;

    for (final o in scopedOrders) {
      if (o.status.isActive) active++;
      if (o.status.isActive &&
          o.riderId == null &&
          (o.status == OrderStatus.accepted ||
              o.status == OrderStatus.preparing ||
              o.status == OrderStatus.ready)) {
        unassigned++;
      }
      if (o.paymentStatus == PaymentStatus.refundPending) {
        pendingRefundCount++;
        pendingRefundPaise += o.totalPaise;
      }
      switch (o.status) {
        case OrderStatus.delivered:
          delivered++;
          final comm = _commissionFor(o);
          gmvPaise += o.totalPaise;
          itemGmvPaise += o.itemTotalPaise;
          commissionProfitPaise += comm;
          deliveryFeesPaise += o.deliveryFeePaise;
          codFeesPaise += o.codFeePaise;
          netPayableTotal += (o.itemTotalPaise - comm);
        case OrderStatus.cancelled:
          customerCancelled++;
        case OrderStatus.rejected:
          vendorRejected++;
        default:
          break;
      }
    }

    final breakdown = <VendorAnalytics>[];
    int allTimePendingPayouts = 0;
    for (final v in _vendors) {
      final vOrders = scopedOrders.where((o) => o.vendorId == v.id).toList();
      final vDelivered = vOrders.where((o) => o.status == OrderStatus.delivered).toList();
      final vItemGmv = vDelivered.fold(0, (sum, o) => sum + o.itemTotalPaise);
      final vComm = vDelivered.fold(0, (sum, o) => sum + _commissionFor(o));
      final vDelFee = vDelivered.fold(0, (sum, o) => sum + o.deliveryFeePaise);
      final vCodFee = vDelivered.fold(0, (sum, o) => sum + o.codFeePaise);
      final vNet = vItemGmv - vComm;
      final vPaidAllTime = _payouts
          .where((p) => p.vendorId == v.id)
          .fold(0, (sum, p) => sum + p.amountPaise);
      final vPaidScoped = _payouts
          .where((p) => p.vendorId == v.id && _inRange(p.createdAt, range))
          .fold(0, (sum, p) => sum + p.amountPaise);

      final vAllTimeDelivered = _orders
          .where((o) => o.vendorId == v.id && o.status == OrderStatus.delivered);
      final vAllTimeNet = vAllTimeDelivered.fold(
        0,
        (sum, o) => sum + (o.itemTotalPaise - _commissionFor(o)),
      );
      final dueAllTime = vAllTimeNet - vPaidAllTime;
      if (dueAllTime > 0) allTimePendingPayouts += dueAllTime;

      breakdown.add(
        VendorAnalytics(
          vendor: v,
          totalOrders: vOrders.length,
          deliveredOrders: vDelivered.length,
          cancelledOrders: vOrders.where((o) => o.status == OrderStatus.cancelled).length,
          rejectedOrders: vOrders.where((o) => o.status == OrderStatus.rejected).length,
          itemGmvPaise: vItemGmv,
          commissionProfitPaise: vComm,
          deliveryFeesPaise: vDelFee,
          codFeesPaise: vCodFee,
          netPayablePaise: vNet,
          paidOutPaise: vPaidScoped,
        ),
      );
    }
    breakdown.sort((a, b) => b.commissionProfitPaise.compareTo(a.commissionProfitPaise));

    int totalCashInHand = 0;
    for (final r in _riders) {
      final collected = _orders
          .where((o) =>
              o.riderId == r.id &&
              o.status == OrderStatus.delivered &&
              o.paymentMethod == PaymentMethod.cod)
          .fold(0, (sum, o) => sum + o.totalPaise);
      final deposited = _cashDeposits
          .where((d) => d.riderId == r.id)
          .fold(0, (sum, d) => sum + d.amountPaise);
      totalCashInHand += (collected - deposited);
    }

    return AdminOverviewMetrics(
      totalOrders: scopedOrders.length,
      activeOrders: active,
      deliveredOrders: delivered,
      customerCancelledOrders: customerCancelled,
      vendorRejectedOrders: vendorRejected,
      unassignedOrders: unassigned,
      pendingRefundOrders: pendingRefundCount,
      pendingRefundPaise: pendingRefundPaise,
      gmvPaise: gmvPaise,
      itemGmvPaise: itemGmvPaise,
      commissionProfitPaise: commissionProfitPaise,
      deliveryFeesPaise: deliveryFeesPaise,
      codFeesPaise: codFeesPaise,
      netPayableToVendorsPaise: netPayableTotal,
      pendingVendorPayoutsPaise: allTimePendingPayouts,
      totalRiderCashInHandPaise: totalCashInHand,
      openVendors: _vendors.where((v) => v.isActive && v.isOpen).length,
      totalVendors: _vendors.length,
      onlineVerifiedRiders: _riders.where((r) => r.isVerified && r.isAvailable).length,
      totalVerifiedRiders: _riders.where((r) => r.isVerified).length,
      pendingVerificationRiders: _riders.where((r) => !r.isVerified).length,
      vendorBreakdown: breakdown,
    );
  }

  @override
  Future<List<Order>> adminOrders({
    required Role callerRole,
    String? vendorId,
    AdminDateRange range = AdminDateRange.allTime,
  }) async {
    _requireAdmin(callerRole);
    final list = _orders.where((o) {
      if (vendorId != null && o.vendorId != vendorId) return false;
      return _inRange(o.createdAt, range);
    }).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  @override
  Future<Order> adminAssignRider({
    required Role callerRole,
    required String actorId,
    required String orderId,
    required String riderId,
  }) async {
    _requireAdmin(callerRole);
    final rFound = _riders.where((r) => r.id == riderId);
    if (rFound.isEmpty) {
      throw const RepositoryException('Rider not found.', code: 'NOT_FOUND');
    }
    final rider = rFound.first;
    if (!rider.isVerified) {
      throw const RepositoryException(
        'Cannot assign an unverified rider.',
        code: 'UNVERIFIED_RIDER',
      );
    }
    final oIdx = _orders.indexWhere((o) => o.id == orderId);
    if (oIdx == -1) {
      throw const RepositoryException('Order not found.', code: 'NOT_FOUND');
    }
    final current = _orders[oIdx];
    if (current.status.isTerminal) {
      throw const RepositoryException(
        'Cannot assign a rider to a completed or cancelled order.',
        code: 'INVALID_TRANSITION',
      );
    }
    final updated = _copyOrder(
      current,
      status: current.status,
      riderId: rider.id,
      riderName: rider.name,
      noteEntry: OrderStatusEntry(
        status: current.status,
        createdAt: DateTime.now(),
        note: 'Assigned to ${rider.name} by admin',
      ),
    );
    _orders = _orders.map((o) => o.id == orderId ? updated : o).toList();
    _riders = _riders
        .map((r) => r.id == rider.id
            ? Rider(
                id: r.id,
                userId: r.userId,
                name: r.name,
                contactPhone: r.contactPhone,
                vehicleNumber: r.vehicleNumber,
                dlNumber: r.dlNumber,
                aadhaarLast4: r.aadhaarLast4,
                isVerified: r.isVerified,
                verifiedAt: r.verifiedAt,
                isAvailable: r.isAvailable,
                lastAssignedAt: DateTime.now(),
                lastLat: r.lastLat,
                lastLng: r.lastLng,
                locationAt: r.locationAt,
              )
            : r)
        .toList();
    _logAudit(
      actorId: actorId,
      action: 'ASSIGN_RIDER',
      entity: 'Order',
      entityId: orderId,
      summary: 'Assigned order #${current.orderNo} to ${rider.name}',
    );
    return updated;
  }

  @override
  Future<Order> adminMarkRefunded({
    required Role callerRole,
    required String actorId,
    required String orderId,
  }) async {
    _requireAdmin(callerRole);
    final idx = _orders.indexWhere((o) => o.id == orderId);
    if (idx == -1) {
      throw const RepositoryException('Order not found.', code: 'NOT_FOUND');
    }
    final current = _orders[idx];
    if (current.paymentStatus != PaymentStatus.refundPending) {
      throw const RepositoryException(
        'This order is not awaiting a refund.',
        code: 'INVALID_PAYMENT_STATUS',
      );
    }
    final updated = _copyOrder(
      current,
      status: current.status,
      paymentStatus: PaymentStatus.refunded,
      noteEntry: OrderStatusEntry(
        status: current.status,
        createdAt: DateTime.now(),
        note: 'Refund marked processed by admin',
      ),
    );
    _orders = _orders.map((o) => o.id == orderId ? updated : o).toList();
    _logAudit(
      actorId: actorId,
      action: 'MARK_REFUNDED',
      entity: 'Order',
      entityId: orderId,
      summary: 'Marked refund processed for order #${current.orderNo}',
    );
    return updated;
  }

  @override
  Future<Order> adminCancelOrder({
    required Role callerRole,
    required String actorId,
    required String orderId,
    required String reason,
  }) async {
    _requireAdmin(callerRole);
    final idx = _orders.indexWhere((o) => o.id == orderId);
    if (idx == -1) {
      throw const RepositoryException('Order not found.', code: 'NOT_FOUND');
    }
    final current = _orders[idx];
    if (current.status.isTerminal) {
      throw const RepositoryException(
        'Order is already finished.',
        code: 'INVALID_TRANSITION',
      );
    }
    final cleanReason = reason.trim().isEmpty ? 'Cancelled by admin' : reason.trim();
    final updated = _copyOrder(
      current,
      status: OrderStatus.cancelled,
      paymentStatus: current.paymentStatus == PaymentStatus.paid
          ? PaymentStatus.refundPending
          : current.paymentStatus,
      cancelReason: cleanReason,
      noteEntry: OrderStatusEntry(
        status: OrderStatus.cancelled,
        createdAt: DateTime.now(),
        note: cleanReason,
      ),
    );
    _orders = _orders.map((o) => o.id == orderId ? updated : o).toList();
    _logAudit(
      actorId: actorId,
      action: 'CANCEL_ORDER',
      entity: 'Order',
      entityId: orderId,
      summary: 'Cancelled order #${current.orderNo}: $cleanReason',
    );
    return updated;
  }

  @override
  Future<List<Vendor>> adminVendors({required Role callerRole}) async {
    _requireAdmin(callerRole);
    return List.unmodifiable(_vendors);
  }

  @override
  Future<Vendor> adminCreateVendor({
    required Role callerRole,
    required String actorId,
    required VendorType type,
    required String name,
    required String ownerEmail,
    required String contactPhone,
    required String address,
    required int prepTimeMins,
    required int commissionBps,
    String? fssaiNo,
    String? tagline,
  }) async {
    _requireAdmin(callerRole);
    if (name.trim().isEmpty) {
      throw const RepositoryException('Shop name is required.', code: 'INVALID_NAME');
    }
    if (!ownerEmail.contains('@')) {
      throw const RepositoryException('Enter a valid owner email.', code: 'INVALID_EMAIL');
    }
    final phoneErr = Validators.validatePhone(contactPhone);
    if (phoneErr != null) {
      throw RepositoryException(phoneErr, code: 'INVALID_PHONE');
    }
    if (commissionBps < 0 || commissionBps > 10000) {
      throw const RepositoryException(
        'Commission must be between 0% and 100%.',
        code: 'INVALID_COMMISSION',
      );
    }
    if (prepTimeMins <= 0 || prepTimeMins > 180) {
      throw const RepositoryException(
        'Prep time must be between 1 and 180 minutes.',
        code: 'INVALID_PREP_TIME',
      );
    }

    final id = 'v-${_vendorCounter++}';
    final created = Vendor(
      id: id,
      ownerId: 'owner-$id',
      type: type,
      name: name.trim(),
      tagline: tagline?.trim() ?? '',
      address: address.trim(),
      lat: _platformSettings.centerLat,
      lng: _platformSettings.centerLng,
      isOpen: false,
      isActive: true,
      prepTimeMins: prepTimeMins,
      distanceKm: 1.0,
      fssaiNo: (fssaiNo?.trim().isEmpty ?? true) ? null : fssaiNo!.trim(),
      commissionBps: commissionBps,
    );
    _vendors = [created, ..._vendors];
    _logAudit(
      actorId: actorId,
      action: 'CREATE_VENDOR',
      entity: 'Vendor',
      entityId: id,
      summary: 'Added ${created.type.name} shop "${created.name}" (${(commissionBps / 100).toStringAsFixed(2)}%)',
    );
    return created;
  }

  @override
  Future<Vendor> adminUpdateVendor({
    required Role callerRole,
    required String actorId,
    required String vendorId,
    bool? isActive,
    int? commissionBps,
  }) async {
    _requireAdmin(callerRole);
    if (commissionBps != null && (commissionBps < 0 || commissionBps > 10000)) {
      throw const RepositoryException(
        'Commission must be between 0% and 100%.',
        code: 'INVALID_COMMISSION',
      );
    }
    final found = _vendors.where((v) => v.id == vendorId);
    if (found.isEmpty) {
      throw const RepositoryException('Shop not found.', code: 'NOT_FOUND');
    }
    final current = found.first;
    final updated = Vendor(
      id: current.id,
      ownerId: current.ownerId,
      type: current.type,
      name: current.name,
      address: current.address,
      tagline: current.tagline,
      lat: current.lat,
      lng: current.lng,
      isOpen: (isActive ?? current.isActive) ? current.isOpen : false,
      isActive: isActive ?? current.isActive,
      prepTimeMins: current.prepTimeMins,
      distanceKm: current.distanceKm,
      fssaiNo: current.fssaiNo,
      commissionBps: commissionBps ?? current.commissionBps,
    );
    _vendors = _vendors.map((v) => v.id == vendorId ? updated : v).toList();
    _logAudit(
      actorId: actorId,
      action: 'UPDATE_VENDOR',
      entity: 'Vendor',
      entityId: vendorId,
      summary: 'Updated ${updated.name} (active: ${updated.isActive}, comm: ${(updated.commissionBps / 100).toStringAsFixed(2)}%)',
    );
    return updated;
  }

  @override
  Future<List<AdminRiderSnapshot>> adminRiders({required Role callerRole}) async {
    _requireAdmin(callerRole);
    return _riders.map((r) {
      final rOrders = _orders.where((o) => o.riderId == r.id).toList();
      final collected = rOrders
          .where((o) =>
              o.status == OrderStatus.delivered &&
              o.paymentMethod == PaymentMethod.cod)
          .fold(0, (sum, o) => sum + o.totalPaise);
      final deposits = _cashDeposits.where((d) => d.riderId == r.id).toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      final deposited = deposits.fold(0, (sum, d) => sum + d.amountPaise);
      return AdminRiderSnapshot(
        rider: r,
        activeOrdersCount: rOrders.where((o) => o.status.isActive).length,
        deliveredOrdersCount: rOrders.where((o) => o.status == OrderStatus.delivered).length,
        cashSummary: RiderCashSummary(
          collectedCodPaise: collected,
          depositedPaise: deposited,
          deposits: deposits,
        ),
      );
    }).toList();
  }

  @override
  Future<Rider> adminCreateRider({
    required Role callerRole,
    required String actorId,
    required String name,
    required String contactPhone,
    required String vehicleNumber,
    required String dlNumber,
    required String aadhaarLast4,
  }) async {
    _requireAdmin(callerRole);
    if (name.trim().isEmpty) {
      throw const RepositoryException('Rider name is required.', code: 'INVALID_NAME');
    }
    final phoneErr = Validators.validatePhone(contactPhone);
    if (phoneErr != null) {
      throw RepositoryException(phoneErr, code: 'INVALID_PHONE');
    }
    final aadhaarErr = Validators.validateAadhaarLast4(aadhaarLast4);
    if (aadhaarErr != null) {
      throw RepositoryException(aadhaarErr, code: 'INVALID_AADHAAR');
    }
    if (vehicleNumber.trim().isEmpty || dlNumber.trim().isEmpty) {
      throw const RepositoryException(
        'Vehicle number and driving licence are required.',
        code: 'INVALID_DOCS',
      );
    }

    final id = 'r-${_riderCounter++}';
    final created = Rider(
      id: id,
      userId: 'rider-user-$id',
      name: name.trim(),
      contactPhone: Validators.normalizePhone(contactPhone),
      vehicleNumber: vehicleNumber.trim().toUpperCase(),
      dlNumber: dlNumber.trim().toUpperCase(),
      aadhaarLast4: aadhaarLast4.trim(),
      isVerified: false,
      isAvailable: false,
    );
    _riders = [created, ..._riders];
    _logAudit(
      actorId: actorId,
      action: 'CREATE_RIDER',
      entity: 'Rider',
      entityId: id,
      summary: 'Added rider ${created.name} (Aadhaar XXXX-${created.aadhaarLast4})',
    );
    return created;
  }

  @override
  Future<Rider> adminVerifyRider({
    required Role callerRole,
    required String actorId,
    required String riderId,
  }) async {
    _requireAdmin(callerRole);
    final found = _riders.where((r) => r.id == riderId);
    if (found.isEmpty) {
      throw const RepositoryException('Rider not found.', code: 'NOT_FOUND');
    }
    final r = found.first;
    final updated = Rider(
      id: r.id,
      userId: r.userId,
      name: r.name,
      contactPhone: r.contactPhone,
      vehicleNumber: r.vehicleNumber,
      dlNumber: r.dlNumber,
      aadhaarLast4: r.aadhaarLast4,
      isVerified: true,
      verifiedAt: DateTime.now(),
      isAvailable: r.isAvailable,
      lastAssignedAt: r.lastAssignedAt,
      lastLat: r.lastLat,
      lastLng: r.lastLng,
      locationAt: r.locationAt,
    );
    _riders = _riders.map((item) => item.id == riderId ? updated : item).toList();
    _logAudit(
      actorId: actorId,
      action: 'VERIFY_RIDER',
      entity: 'Rider',
      entityId: riderId,
      summary: 'Verified rider ${updated.name}',
    );
    return updated;
  }

  @override
  Future<List<VendorPayout>> adminPayouts({required Role callerRole}) async {
    _requireAdmin(callerRole);
    final list = [..._payouts]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  @override
  Future<VendorPayout> adminRecordPayout({
    required Role callerRole,
    required String actorId,
    required String vendorId,
    required int amountPaise,
    required String reference,
    required DateTime periodFrom,
    required DateTime periodTo,
  }) async {
    _requireAdmin(callerRole);
    if (amountPaise <= 0) {
      throw const RepositoryException(
        'Payout amount must be greater than ₹0.',
        code: 'INVALID_AMOUNT',
      );
    }
    if (reference.trim().isEmpty) {
      throw const RepositoryException(
        'Payment reference (UTR/Txn ID) is required.',
        code: 'INVALID_REFERENCE',
      );
    }
    final found = _vendors.where((v) => v.id == vendorId);
    if (found.isEmpty) {
      throw const RepositoryException('Shop not found.', code: 'NOT_FOUND');
    }
    final payout = VendorPayout(
      id: 'pay-${_payoutCounter++}',
      vendorId: vendorId,
      vendorName: found.first.name,
      amountPaise: amountPaise,
      periodFrom: periodFrom,
      periodTo: periodTo,
      reference: reference.trim(),
      createdAt: DateTime.now(),
    );
    _payouts = [payout, ..._payouts];
    _logAudit(
      actorId: actorId,
      action: 'RECORD_PAYOUT',
      entity: 'VendorPayout',
      entityId: payout.id,
      summary: 'Paid ₹${(amountPaise / 100).toStringAsFixed(0)} to ${found.first.name} (${payout.reference})',
    );
    return payout;
  }

  @override
  Future<RiderCashDeposit> adminRecordCashDeposit({
    required Role callerRole,
    required String actorId,
    required String riderId,
    required int amountPaise,
    String? note,
  }) async {
    _requireAdmin(callerRole);
    if (amountPaise <= 0) {
      throw const RepositoryException(
        'Deposit amount must be greater than ₹0.',
        code: 'INVALID_AMOUNT',
      );
    }
    final found = _riders.where((r) => r.id == riderId);
    if (found.isEmpty) {
      throw const RepositoryException('Rider not found.', code: 'NOT_FOUND');
    }
    final deposit = RiderCashDeposit(
      id: 'dep-${_depositCounter++}',
      riderId: riderId,
      amountPaise: amountPaise,
      note: (note?.trim().isEmpty ?? true) ? 'Admin-recorded deposit' : note!.trim(),
      createdAt: DateTime.now(),
    );
    _cashDeposits = [deposit, ..._cashDeposits];
    _logAudit(
      actorId: actorId,
      action: 'RECORD_DEPOSIT',
      entity: 'RiderCashDeposit',
      entityId: deposit.id,
      summary: 'Recorded ₹${(amountPaise / 100).toStringAsFixed(0)} cash deposit from ${found.first.name}',
    );
    return deposit;
  }

  @override
  Future<PlatformSettings> adminUpdateSettings({
    required Role callerRole,
    required String actorId,
    required PlatformSettings next,
  }) async {
    _requireAdmin(callerRole);
    if (next.radiusKm <= 0 || next.radiusKm > 30) {
      throw const RepositoryException(
        'Service radius must be between 0.5 and 30 km.',
        code: 'INVALID_SETTINGS',
      );
    }
    if (next.roadFactor < 1.0 || next.roadFactor > 3.0) {
      throw const RepositoryException(
        'Road factor must be between 1.0 and 3.0.',
        code: 'INVALID_SETTINGS',
      );
    }
    if (next.codMaxPaise < 0) {
      throw const RepositoryException('COD limit cannot be negative.', code: 'INVALID_SETTINGS');
    }
    _platformSettings = next;
    _logAudit(
      actorId: actorId,
      action: 'UPDATE_SETTINGS',
      entity: 'PlatformSetting',
      entityId: '1',
      summary: 'Updated settings (radius ${next.radiusKm} km, roadFactor ${next.roadFactor})',
    );
    return _platformSettings;
  }

  @override
  Future<List<AdminAuditEntry>> adminAuditLogs({required Role callerRole}) async {
    _requireAdmin(callerRole);
    return List.unmodifiable(_auditLogs);
  }

  Order _copyOrder(
    Order current, {
    required OrderStatus status,
    PaymentStatus? paymentStatus,
    String? riderId,
    String? riderName,
    String? cancelReason,
    DateTime? cashCollectedAt,
    required OrderStatusEntry noteEntry,
  }) {
    return Order(
      id: current.id,
      orderNo: current.orderNo,
      customerId: current.customerId,
      customerPhone: current.customerPhone,
      vendorId: current.vendorId,
      vendorName: current.vendorName,
      riderId: riderId ?? current.riderId,
      riderName: riderName ?? current.riderName,
      idempotencyKey: current.idempotencyKey,
      status: status,
      paymentMethod: current.paymentMethod,
      paymentStatus: paymentStatus ?? current.paymentStatus,
      dropLat: current.dropLat,
      dropLng: current.dropLng,
      landmark: current.landmark,
      note: current.note,
      distanceKm: current.distanceKm,
      etaMinMins: current.etaMinMins,
      etaMaxMins: current.etaMaxMins,
      deliveryOtp: current.deliveryOtp,
      itemTotalPaise: current.itemTotalPaise,
      deliveryFeePaise: current.deliveryFeePaise,
      codFeePaise: current.codFeePaise,
      totalPaise: current.totalPaise,
      cancelReason: cancelReason ?? current.cancelReason,
      cashCollectedAt: cashCollectedAt ?? current.cashCollectedAt,
      createdAt: current.createdAt,
      items: current.items,
      history: [...current.history, noteEntry],
    );
  }
}
