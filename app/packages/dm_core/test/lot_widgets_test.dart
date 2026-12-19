import 'package:dm_core/dm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Map<String, Object?> type(int id, String name, {int? capacity, int occupied = 0, int baseline = 0}) => {
    'vehicleTypeId': id,
    'type': name,
    'category': 'Test Car',
    'capacity': capacity,
    'baselineOccupied': baseline,
    'occupied': occupied,
    'available': capacity == null ? null : capacity - occupied,
  };

  Map<String, Object?> vehicle(int id, String plate, int typeId, {String status = 'Available'}) => {
    'id': id,
    'registrationNumber': plate,
    'vehicleTypeId': typeId,
    'category': 'Test Car',
    'type': 'x',
    'brand': 'Toyota',
    'model': 'Camry',
    'colour': 'White',
    'status': status,
  };

  final lot = Lot.fromJson({
    'id': 1,
    'code': 'TEST-A',
    'name': 'Test Lot A',
    'address': 'Somewhere',
    'contactName': 'Test Contact',
    'contactNumber': '+971500000001',
    'opensAt': null,
    'closesAt': null,
    'lotType': 'Open',
    'isActive': true,
    'baselineOccupied': 0,
    'total': {'capacity': 30, 'occupied': 4, 'available': 26, 'isFull': false, 'isOverCapacity': false},
    'byType': [
      type(1, 'Test Sedan', capacity: 4, occupied: 3, baseline: 1),
      type(2, 'Test SUV', capacity: 2),
      type(3, 'Test Bus', occupied: 1),
    ],
    'rowVersion': 'AAAAAAAAB9E=',
  });

  testWidgets('a bar per type with its parked vehicles under it; vehicles open when tappable', (tester) async {
    final tapped = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: SingleChildScrollView(
            child: LotTypeBreakdown(
              lot: lot,
              vehicles: [
                LotVehicle.fromJson(vehicle(10, 'TEST-1001', 1)),
                LotVehicle.fromJson(vehicle(11, 'TEST-1002', 1, status: 'UnderMaintenance')),
                LotVehicle.fromJson(vehicle(12, 'TEST-1003', 3)),
              ],
              onVehicleTap: (v) => tapped.add(v.id),
            ),
          ),
        ),
      ),
    );

    expect(find.text('3 / 4'), findsOneWidget);
    expect(find.text('1 free'), findsOneWidget);
    expect(find.text('Includes 1 counted before the app, not listed.'), findsOneWidget);
    expect(find.text('0 / 2'), findsOneWidget);
    expect(find.text('No vehicles parked'), findsOneWidget); // the SUV row
    expect(find.textContaining('capacity'), findsNothing); // the bus row has no limit: only its count
    expect(find.textContaining(' free'), findsNWidgets(2)); // sedan and SUV
    expect(find.byType(LinearProgressIndicator), findsNothing); // counts only, no fill bars (D-085)
    expect(find.text('Maintenance'), findsOneWidget);
    expect(find.text('Toyota Camry · White'), findsNWidgets(3));

    final sedan = tester.getTopLeft(find.text('Test Sedan')).dy;
    final suv = tester.getTopLeft(find.text('Test SUV')).dy;
    expect(tester.getTopLeft(find.text('TEST-1001')).dy, inExclusiveRange(sedan, suv));

    await tester.tap(find.text('TEST-1003'));
    expect(tapped, [12]);
  });

  testWidgets('without a tap action rows are plain', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: SingleChildScrollView(
            child: LotTypeBreakdown(lot: lot, vehicles: [LotVehicle.fromJson(vehicle(10, 'TEST-1001', 1))]),
          ),
        ),
      ),
    );

    expect(find.byIcon(Icons.chevron_right_rounded), findsNothing);
  });
}
