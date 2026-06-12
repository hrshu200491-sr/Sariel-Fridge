import 'package:flutter_test/flutter_test.dart';
import 'package:grocery_tracker/main.dart';

void main() {
  testWidgets('shows MVP app shell', (tester) async {
    await tester.pumpWidget(const FridgeKeeperApp());
    expect(find.text('Sariel与神之冰箱'), findsOneWidget);
    expect(find.text('首页概览'), findsOneWidget);
    expect(find.text('首页'), findsOneWidget);
    expect(find.text('库存'), findsOneWidget);
    expect(find.text('添加'), findsOneWidget);
    expect(find.text('账本'), findsOneWidget);
    expect(find.text('我的'), findsOneWidget);
  });
}
