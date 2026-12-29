import 'package:flutter_test/flutter_test.dart';
import 'package:shed_app/core/geo.dart';
import 'package:shed_app/core/idempotency.dart';
import 'package:shed_app/core/money.dart';
import 'package:shed_app/core/validators.dart';
import 'package:shed_app/data/models.dart';

void main() {
  const settings = PlatformSettings(
    centerLat: 24.56167,
    centerLng: 84.79528,
    radiusKm: 6.0,
    roadFactor: 1.3,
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

  test('money formatting handles whole and fractional rupees', () {
    expect(rupees(1500), '₹15');
    expect(rupees(1550), '₹15.50');
    expect(rupees(0), '₹0');
  });

  test('delivery fee tiers match business rules', () {
    expect(computeDeliveryFeePaise(1.2, settings.feeTiers), 1500);
    expect(computeDeliveryFeePaise(2.0, settings.feeTiers), 1500);
    expect(computeDeliveryFeePaise(2.1, settings.feeTiers), 2500);
    expect(computeDeliveryFeePaise(4.0, settings.feeTiers), 2500);
    expect(computeDeliveryFeePaise(5.8, settings.feeTiers), 3500);
  });

  test('COD fee rounds to rupee per formula', () {
    expect(computeCodFeePaise(1.5, settings), 500);
    expect(computeCodFeePaise(2.0, settings), 500);
    // 5 + 1.25 * (4 - 2) = 7.5 -> rounds to ₹8 (800 paise)
    expect(computeCodFeePaise(4.0, settings), 800);
    // 5 + 1.25 * (6 - 2) = 10.0 -> ₹10 (1000 paise)
    expect(computeCodFeePaise(6.0, settings), 1000);
  });

  test('ETA range is rounded up to 5 minutes with a 10-minute window', () {
    // 20 + 1.4*4 + 5 = 30.6 -> ceil to 35, max 40.6 -> ceil to 45
    expect(computeEtaRange(20, 1.4), (35, 45));
    // 10 + 2*4 + 5 = 23 -> 25..35
    expect(computeEtaRange(10, 2.0), (25, 35));
  });

  test('geofence accepts town centre and rejects far coordinates', () {
    expect(
      isDropInTownRadius(dropLat: 24.56167, dropLng: 84.79528, settings: settings),
      isTrue,
    );
    expect(
      isDropInTownRadius(dropLat: 24.75, dropLng: 84.99, settings: settings),
      isFalse,
    );
  });

  test('validators enforce Indian mobile, OTP, landmark, and Aadhaar last-4', () {
    expect(Validators.normalizePhone('+91 98765-43210'), '9876543210');
    expect(Validators.validatePhone('+91 9876543210'), isNull);
    expect(Validators.validatePhone('1234567890'), isNotNull);
    expect(Validators.validateOtp('123456'), isNull);
    expect(Validators.validateOtp('1234'), isNotNull);
    expect(Validators.validateLandmark('Near Hospital'), isNull);
    expect(Validators.validateLandmark('NH'), isNotNull);
    expect(Validators.validateAadhaarLast4('4321'), isNull);
    expect(Validators.validateAadhaarLast4('123456789012'), isNotNull);
  });

  test('idempotency key is UUIDv4 shaped and unique', () {
    final a = generateIdempotencyKey();
    final b = generateIdempotencyKey();
    expect(a, isNot(equals(b)));
    expect(a.length, 36);
    expect(a[14], '4');
  });
}

