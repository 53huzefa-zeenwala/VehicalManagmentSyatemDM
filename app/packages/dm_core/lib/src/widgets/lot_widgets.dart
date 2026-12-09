import 'package:flutter/material.dart';

import '../models/models.dart';
import '../theme/tokens.dart';
import 'flow.dart';
import 'widgets.dart';

/// Lot detail (D-077), both apps: a fill bar per vehicle type, with the vehicles of that type parked there now listed
/// under it. [onVehicleTap] is null where a vehicle has no page to open (DM Guard).
class LotTypeBreakdown extends StatelessWidget {
  const LotTypeBreakdown({super.key, required this.lot, required this.vehicles, this.onVehicleTap});

  final Lot lot;
  final List<LotVehicle> vehicles;
  final ValueChanged<LotVehicle>? onVehicleTap;

  @override
  Widget build(BuildContext context) {
    final byType = <int, List<LotVehicle>>{};
    for (final vehicle in vehicles) {
      (byType[vehicle.vehicleTypeId] ??= []).add(vehicle);
    }
    // A vehicle parked after the lot figures were read has no row yet: list it rather than drop it.
    final unlisted = vehicles.where((v) => !lot.byType.any((t) => t.vehicleTypeId == v.vehicleTypeId)).toList();
    if (lot.byType.isEmpty && unlisted.isEmpty) {
      return AppCard(child: Text('No vehicles parked and no capacity per type set.', style: context.text.bodyMedium));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final type in lot.byType) ...[
          _TypeSection(type: type, vehicles: byType[type.vehicleTypeId] ?? const [], onVehicleTap: onVehicleTap),
          const SizedBox(height: 10),
        ],
        if (unlisted.isNotEmpty)
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Other', style: context.text.titleMedium),
                for (final vehicle in unlisted) _VehicleRow(vehicle: vehicle, onTap: onVehicleTap),
              ],
            ),
          ),
      ],
    );
  }
}

class _TypeSection extends StatelessWidget {
  const _TypeSection({required this.type, required this.vehicles, required this.onVehicleTap});

  final LotTypeOccupancy type;
  final List<LotVehicle> vehicles;
  final ValueChanged<LotVehicle>? onVehicleTap;

  @override
  Widget build(BuildContext context) {
    final capacity = type.capacity;
    final available = type.available;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(type.type, style: context.text.titleMedium),
                    Text(type.category, style: context.text.bodySmall),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    capacity == null ? '${type.occupied}' : '${type.occupied} / $capacity',
                    style: context.text.titleMedium,
                  ),
                  Text(
                    capacity == null
                        ? 'parked · no capacity set'
                        : (available! < 0 ? '${-available} over capacity' : '$available free'),
                    style: context.text.labelSmall,
                  ),
                ],
              ),
            ],
          ),
          if (capacity != null) ...[
            const SizedBox(height: 10),
            CapacityBar(fill: capacity <= 0 ? 1 : type.occupied / capacity, isFull: available! <= 0),
          ],
          if (type.baselineOccupied > 0) ...[
            const SizedBox(height: 6),
            Text(
              'Includes ${type.baselineOccupied} counted before the app, not listed.',
              style: context.text.bodySmall,
            ),
          ],
          const SizedBox(height: 6),
          if (vehicles.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Text('No vehicles parked', style: context.text.bodySmall),
            )
          else
            for (final vehicle in vehicles) _VehicleRow(vehicle: vehicle, onTap: onVehicleTap),
        ],
      ),
    );
  }
}

class _VehicleRow extends StatelessWidget {
  const _VehicleRow({required this.vehicle, required this.onTap});

  final LotVehicle vehicle;
  final ValueChanged<LotVehicle>? onTap;

  @override
  Widget build(BuildContext context) {
    final details = [
      [vehicle.brand, vehicle.model].where((s) => s.isNotEmpty).join(' '),
      vehicle.colour,
    ].where((s) => s.isNotEmpty).join(' · ');
    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          PlateBadge(vehicle.registrationNumber),
          const SizedBox(width: 10),
          Expanded(
            child: Text(details, style: context.text.bodySmall, overflow: TextOverflow.ellipsis),
          ),
          if (vehicle.status != VehicleStatus.available) ...[
            const SizedBox(width: 8),
            vehicleStatusBadge(vehicle.status),
          ],
          if (onTap != null) Icon(Icons.chevron_right_rounded, color: context.dm.text3),
        ],
      ),
    );
    return onTap == null ? row : InkWell(onTap: () => onTap!(vehicle), child: row);
  }
}
