import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:pool_station_mobile/main.dart';

void main() {
  testWidgets('PoolStationApp renders AppBar title', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: PoolStationApp()));
    await tester.pump();
    expect(find.text('Pool Station'), findsOneWidget);
  });
}
