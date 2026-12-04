import 'package:test/test.dart';
import 'package:vtt_engine_core/models/room_roll.dart';
import 'package:vtt_engine_core/ports/i_room_sync_payload_port.dart';

RoomRoll _sampleRoll(String id) {
  return RoomRoll(
    id: id,
    roomCode: 'ROOM-H1',
    playerName: 'Tester',
    timestamp: DateTime.fromMillisecondsSinceEpoch(1700000000000),
    formulaString: '1d20',
    total: 15,
    individualRolls: const [15],
    isCrit: false,
    isFumble: false,
  );
}

void main() {
  group('Fix 5.1 DiceRollHistorySyncMessage', () {
    test('stores an unmodifiable defensive copy of rolls', () {
      final source = <RoomRoll>[_sampleRoll('r1')];
      final msg = DiceRollHistorySyncMessage(
        originNodeId: 'node-a',
        originSeq: 7,
        timestamp: 1700000001234,
        rolls: source,
        refusedCount: 2,
      );

      // Mutating the source list must not affect msg.rolls.
      source.add(_sampleRoll('r2'));
      expect(msg.rolls.map((r) => r.id).toList(), equals(['r1']));

      // Mutating msg.rolls directly must throw UnsupportedError.
      expect(
        () => msg.rolls.add(_sampleRoll('r3')),
        throwsUnsupportedError,
      );
    });

    test('round-trips origin fields, rolls, and refusedCount', () {
      final r1 = _sampleRoll('r1');
      final r2 = _sampleRoll('r2');
      final msg = DiceRollHistorySyncMessage(
        originNodeId: 'node-origin',
        originSeq: 42,
        timestamp: 1700000099999,
        rolls: [r1, r2],
        refusedCount: 3,
      );

      expect(msg.originNodeId, equals('node-origin'));
      expect(msg.originSeq, equals(42));
      expect(msg.timestamp, equals(1700000099999));
      expect(msg.rolls, equals([r1, r2]));
      expect(msg.refusedCount, equals(3));
    });
  });
}
