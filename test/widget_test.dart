import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:projet/main.dart';

void main() {
  testWidgets('App renders without crashing', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 2.0;

    await tester.pumpWidget(const ProviderScope(child: RescueNowE6App()));
    await tester.pumpAndSettle();
    expect(find.byType(RescueNowE6App), findsOneWidget);

    addTearDown(tester.view.resetPhysicalSize);
  });
}
