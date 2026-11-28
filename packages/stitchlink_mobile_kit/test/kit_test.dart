import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stitchlink_core/stitchlink_core.dart';
import 'package:stitchlink_mobile_kit/stitchlink_mobile_kit.dart';
import 'package:stitchlink_mobile_kit/testing.dart';

void main() {
  test('queries with equal content are the same request', () {
    const a = Query('/workshops', {
      'specialization': ['mens_wear'],
      'page': 1,
    });
    final b = Query('/workshops', {
      'page': 1,
      'specialization': ['mens_wear'],
    });
    expect(a, b);
    expect(a.hashCode, b.hashCode);
    expect(a, isNot(const Query('/workshops', {'page': 2})));
  });

  test('JSON helpers read nested values and decimal strings', () {
    final row = <String, dynamic>{
      'total': '1250.50',
      'workshop': {'name': 'Classic'},
    };
    expect(row.number('total'), 1250.5);
    expect(row.text('workshop.name'), 'Classic');
    expect(row.text('missing'), '—');
    expect(row.child('nothing'), isEmpty);
  });

  test('a command reloads data on success and reports the server message on failure', () async {
    final data = FakeData();
    final container = ProviderContainer(overrides: [dataRepositoryProvider.overrideWithValue(data)]);
    addTearDown(container.dispose);
    final actions = container.read(actionProvider.notifier);

    expect(await actions.run(const Command('POST', '/ok')), isA<ActionSuccess>());
    expect(container.read(dataVersionProvider), 1);

    data.failures['POST /no'] = const ApiException('Not allowed.');
    final failed = await actions.run(const Command('POST', '/no'));
    expect((failed as ActionFailure).message, 'Not allowed.');
    expect(container.read(dataVersionProvider), 1);
    expect(container.read(actionProvider), isFalse);
  });

  testWidgets('a failed read offers a retry, then shows the data', (tester) async {
    final data = FakeData({'/things': <Object>[]});
    data.failures['GET /things'] = const ApiException('Broken.');
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [dataRepositoryProvider.overrideWithValue(data)],
        child: MaterialApp(
          home: Scaffold(body: QueryView(const Query('/things'), builder: (_, value) => Text('loaded $value'))),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Broken.'), findsOneWidget);
    data.failures.clear();
    await tester.tap(find.text('Try Again'));
    await tester.pumpAndSettle();
    expect(find.text('loaded []'), findsOneWidget);
  });

  testWidgets('confirmation sheets answer only when the action is chosen', (tester) async {
    bool? answer;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async =>
                answer = await confirmSheet(context, title: 'Delete?', message: 'Gone.', action: 'Delete'),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(answer, isFalse);
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(answer, isTrue);
  });
}
