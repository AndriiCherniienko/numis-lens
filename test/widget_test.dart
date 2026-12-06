import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:numis_lens/app.dart';
import 'package:numis_lens/services/collection_repository.dart';
import 'package:numis_lens/services/local_store.dart';
import 'package:numis_lens/state/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('app boots on the scan home screen', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final state = AppState(CollectionRepository(), LocalStore());
    await state.init();

    await tester.pumpWidget(NumisLensApp(state: state));
    await tester.pumpAndSettle();

    expect(find.text('NUMIS LENS'), findsOneWidget);
    expect(find.text('Почати скан'), findsOneWidget);
    expect(find.text('Скан'), findsOneWidget);
    expect(find.text('Ринок'), findsOneWidget);
    expect(find.text('Колекція'), findsWidgets);
  });

  testWidgets('all tabs render on a phone-sized screen', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    SharedPreferences.setMockInitialValues({});
    final state = AppState(CollectionRepository(), LocalStore());
    await state.init();

    await tester.pumpWidget(NumisLensApp(state: state));
    await tester.pumpAndSettle();

    for (final label in ['Ринок', 'Колекція', 'Ще', 'Скан']) {
      await tester.tap(find.text(label).last);
      await tester.pumpAndSettle();
    }

    await tester.tap(find.text('Ще').last);
    await tester.pumpAndSettle();
    await tester.fling(
      find.byType(ListView).last,
      const Offset(0, -1200),
      2000,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Довідник колекціонера'));
    await tester.pumpAndSettle();
    expect(
      find.text('Пошук: патина, вага, стан, солід…'),
      findsOneWidget,
    );
  });
}
