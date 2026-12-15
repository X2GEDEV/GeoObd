import 'package:flutter_test/flutter_test.dart';

import 'package:apex_obd_scanner/app.dart';

void main() {
  testWidgets('GeoOBD app renders home hub, car showcase, and 4-tab navigation', (tester) async {
    await tester.pumpWidget(const ApexObdApp());
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('BMW 3 Series (F30)'), findsOneWidget);
    expect(find.text('დიაგნოსტიკა'), findsOneWidget);
    expect(find.text('Live მონაცემები'), findsOneWidget);
    expect(find.text('AI მექანიკოსი'), findsOneWidget);
    expect(find.text('მთავარი'), findsOneWidget);
  });
}
