import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/config.dart';
import '../../core/geo.dart';
import '../../core/widgets/status_badge.dart';
import '../../data/models.dart';

/// Interactive Sherghati drop-pin picker using flutter_map.
/// Shows the town delivery geofence circle and optional vendor shop pin.
class MapPinPicker extends StatefulWidget {
  const MapPinPicker({
    super.key,
    required this.settings,
    required this.pinLat,
    required this.pinLng,
    required this.onChanged,
    this.shopLat,
    this.shopLng,
    this.shopName,
    this.height = 240,
    this.helpText = 'Tap the map to move your delivery pin',
  });

  final PlatformSettings settings;
  final double pinLat;
  final double pinLng;
  final void Function(double lat, double lng) onChanged;
  final double? shopLat;
  final double? shopLng;
  final String? shopName;
  final double height;
  final String helpText;

  @override
  State<MapPinPicker> createState() => _MapPinPickerState();
}

class _MapPinPickerState extends State<MapPinPicker> {
  final MapController _mapController = MapController();

  @override
  Widget build(BuildContext context) {
    final centre = LatLng(widget.settings.centerLat, widget.settings.centerLng);
    final pin = LatLng(widget.pinLat, widget.pinLng);
    final inTown = isDropInTownRadius(
      dropLat: widget.pinLat,
      dropLng: widget.pinLng,
      settings: widget.settings,
    );
    final double? roadKm = (widget.shopLat != null && widget.shopLng != null)
        ? deliveryDistanceKm(
            shopLat: widget.shopLat!,
            shopLng: widget.shopLng!,
            dropLat: widget.pinLat,
            dropLng: widget.pinLng,
            roadFactor: widget.settings.roadFactor,
          )
        : null;
    final bool inDeliveryRange =
        inTown && (roadKm == null || roadKm <= widget.settings.radiusKm);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: SizedBox(
            height: widget.height,
            child: Stack(
              children: [
                FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: pin,
                    initialZoom: 13.5,
                    onTap: (_, tapped) => widget.onChanged(tapped.latitude, tapped.longitude),
                  ),
                  children: [
                    TileLayer(
                      urlTemplate: AppConfig.mapTileUrl,
                      userAgentPackageName: AppConfig.mapUserAgent,
                    ),
                    CircleLayer(
                      circles: [
                        CircleMarker(
                          point: centre,
                          radius: widget.settings.radiusKm * 1000,
                          useRadiusInMeter: true,
                          color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.08),
                          borderColor: Theme.of(context).colorScheme.primary.withValues(alpha: 0.55),
                          borderStrokeWidth: 2,
                        ),
                      ],
                    ),
                    MarkerLayer(
                      markers: [
                        if (widget.shopLat != null && widget.shopLng != null)
                          Marker(
                            point: LatLng(widget.shopLat!, widget.shopLng!),
                            width: 36,
                            height: 36,
                            child: Tooltip(
                              message: widget.shopName ?? 'Shop',
                              child: const CircleAvatar(
                                backgroundColor: Colors.white,
                                child: Icon(Icons.storefront, size: 20, color: Colors.black87),
                              ),
                            ),
                          ),
                        Marker(
                          point: pin,
                          width: 42,
                          height: 42,
                          alignment: Alignment.topCenter,
                          child: Icon(
                            Icons.location_pin,
                            size: 42,
                            color: inDeliveryRange ? Colors.red.shade700 : Colors.grey.shade700,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                Positioned(
                  top: 8,
                  left: 8,
                  child: StatusBadge(
                    label: inDeliveryRange
                        ? (roadKm != null ? 'In zone · ${roadKm.toStringAsFixed(1)} km' : 'Inside Sherghati zone')
                        : 'Outside ${widget.settings.radiusKm.toStringAsFixed(0)} km zone',
                    color: inDeliveryRange ? const Color(0xFF1B8A3D) : const Color(0xFFC92A2A),
                    backgroundColor: Colors.white,
                    icon: inDeliveryRange ? Icons.check_circle : Icons.error_outline,
                  ),
                ),
                Positioned(
                  bottom: 8,
                  right: 8,
                  child: FloatingActionButton.small(
                    heroTag: null,
                    tooltip: 'Reset to Sherghati centre',
                    backgroundColor: Colors.white,
                    foregroundColor: Colors.black87,
                    onPressed: () {
                      _mapController.move(centre, 13.5);
                      widget.onChanged(centre.latitude, centre.longitude);
                    },
                    child: const Icon(Icons.my_location),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          '${widget.helpText} (${widget.pinLat.toStringAsFixed(4)}, ${widget.pinLng.toStringAsFixed(4)}).',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(color: const Color(0xFF5F6368)),
        ),
      ],
    );
  }
}

