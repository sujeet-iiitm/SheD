import 'dart:math' as math;

import '../data/models.dart';

/// Client-side geo & fee helpers used ONLY for map UX previews and DemoRepository.
/// In production, the backend is the sole source of truth for distances, fees, and ETAs.
const double _earthRadiusKm = 6371.0;

double _degToRad(double deg) => deg * (math.pi / 180.0);

/// Straight-line great-circle distance in km between two WGS84 points.
double haversineKm(double lat1, double lng1, double lat2, double lng2) {
  final dLat = _degToRad(lat2 - lat1);
  final dLng = _degToRad(lng2 - lng1);
  final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(_degToRad(lat1)) *
          math.cos(_degToRad(lat2)) *
          math.sin(dLng / 2) *
          math.sin(dLng / 2);
  final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  return _earthRadiusKm * c;
}

/// Estimated road distance in km rounded to 2 decimals.
double deliveryDistanceKm({
  required double shopLat,
  required double shopLng,
  required double dropLat,
  required double dropLng,
  required double roadFactor,
}) {
  final km = haversineKm(shopLat, shopLng, dropLat, dropLng) * roadFactor;
  return (km * 100).round() / 100;
}

bool isDropInTownRadius({
  required double dropLat,
  required double dropLng,
  required PlatformSettings settings,
}) {
  return haversineKm(settings.centerLat, settings.centerLng, dropLat, dropLng) <=
      settings.radiusKm;
}

int computeDeliveryFeePaise(double distanceKm, List<FeeTier> tiers) {
  final sorted = [...tiers]..sort((a, b) => a.upToKm.compareTo(b.upToKm));
  for (final tier in sorted) {
    if (distanceKm <= tier.upToKm) return tier.feePaise;
  }
  return sorted.isNotEmpty ? sorted.last.feePaise : 3500;
}

int computeCodFeePaise(double distanceKm, PlatformSettings settings) {
  if (distanceKm <= settings.codBaseKm) return settings.codBasePaise;
  final extraRupees =
      (settings.codPerKmPaise / 100.0) * (distanceKm - settings.codBaseKm);
  final totalRupees = (settings.codBasePaise / 100.0) + extraRupees;
  return totalRupees.round() * 100;
}

(int minMins, int maxMins) computeEtaRange(int prepTimeMins, double distanceKm) {
  final raw = prepTimeMins + distanceKm * 4 + 5;
  final minMins = (raw / 5).ceil() * 5;
  final maxMins = ((raw + 10) / 5).ceil() * 5;
  return (minMins, maxMins);
}

