import 'package:flutter_test/flutter_test.dart';
import 'package:machine_test_id8nxt/main.dart';

void main() {
  test('visit JSON round trips with pending status', () {
    final original = Visit(
      id: '1',
      shop: 'Corner Market',
      outcome: 'Order placed',
      note: 'Two cases',
      createdAt: DateTime(2026, 12, 18),
      synced: false,
    );
    final restored = Visit.fromJson(original.toJson());
    expect(restored.shop, original.shop);
    expect(restored.outcome, original.outcome);
    expect(restored.note, original.note);
    expect(restored.synced, isFalse);
    expect(restored.createdAt, original.createdAt);
  });

  test(
    'sync stub succeeds normally and exposes deterministic failure case',
    () async {
      final stub = SyncStub();
      final good = Visit(
        id: '1',
        shop: 'Corner Market',
        outcome: 'Other',
        note: '',
        createdAt: DateTime.now(),
      );
      await expectLater(stub.send(good), completes);
      final failure = Visit(
        id: '2',
        shop: 'Shop [fail]',
        outcome: 'Other',
        note: '',
        createdAt: DateTime.now(),
      );
      await expectLater(stub.send(failure), throwsException);
    },
  );
}
