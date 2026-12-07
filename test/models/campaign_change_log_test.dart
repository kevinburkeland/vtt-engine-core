import 'dart:math';

import 'package:test/test.dart';
import 'package:vtt_engine_core/models/campaign_profile.dart';
import 'package:vtt_engine_core/models/party_event.dart';
import 'package:vtt_engine_core/utils/aggregate_join_utils.dart';

PartyEvent _makeEvent(
  int index, {
  int? secondsOffset,
  String? id,
  String roomCode = 'RM1',
  String type = 'info',
  String playerName = 'Lyra',
  String details = 'Detail',
  String? entityId,
}) {
  return PartyEvent(
    id: id ?? 'ev_${index.toString().padLeft(4, '0')}',
    roomCode: roomCode,
    type: type,
    playerName: playerName,
    details: details,
    entityId: entityId,
    timestamp: DateTime.utc(2026, 1, 1).add(
      Duration(seconds: secondsOffset ?? index),
    ),
  );
}

void main() {
  group('Fix 3.1: Bounded CampaignProfile.changeLog and withEvent', () {
    test('withEvent keeps (timestamp, id) ascending order regardless of arrival order', () {
      final base = CampaignProfile.initial(
        id: 'camp_ev_1',
        name: 'Event Order',
        nodeId: 'n1',
      );
      final e3 = _makeEvent(3, secondsOffset: 300, id: 'ev_b');
      final e1 = _makeEvent(1, secondsOffset: 100, id: 'ev_c');
      final e2a = _makeEvent(2, secondsOffset: 200, id: 'ev_a');
      final e2b = _makeEvent(2, secondsOffset: 200, id: 'ev_z');

      final p = base
          .withEvent(e3)
          .withEvent(e2b)
          .withEvent(e1)
          .withEvent(e2a);

      expect(p.changeLog, equals([e1, e2a, e2b, e3]));
    });

    test('withEvent is a no-op for the same event and throws StateError for divergent same id', () {
      final base = CampaignProfile.initial(
        id: 'camp_ev_2',
        name: 'Event Dedup',
        nodeId: 'n1',
      );
      final ev = _makeEvent(1);
      expect(ev.toString(), contains('ev_0001'));
      final once = base.withEvent(ev);
      final twice = once.withEvent(ev);
      expect(identical(twice, once), isTrue);

      final divergent = ev.copyWith(details: 'Different details');
      expect(() => once.withEvent(divergent), throwsA(isA<StateError>()));
      expect(
        () => joinChangeLog([ev, divergent], const []),
        throwsA(isA<StateError>()),
      );
      expect(
        () => joinChangeLog(const [], [ev, divergent]),
        throwsA(isA<StateError>()),
      );
    });

    test('withEvent enforces every PartyEvent field limit at limit and one over', () {
      final base = CampaignProfile.initial(
        id: 'camp_ev_3',
        name: 'Event Limits',
        nodeId: 'n1',
      );

      final atLimit = PartyEvent(
        id: 'i' * CampaignProfile.maxPartyEventIdLength,
        roomCode: 'r' * CampaignProfile.maxPartyEventRoomCodeLength,
        type: 't' * CampaignProfile.maxPartyEventTypeLength,
        playerName: 'p' * CampaignProfile.maxPartyEventPlayerNameLength,
        details: 'd' * CampaignProfile.maxPartyEventDetailsLength,
        entityId: 'e' * CampaignProfile.maxPartyEventEntityIdLength,
        timestamp: DateTime.utc(2026, 1, 1),
      );
      expect(base.withEvent(atLimit).changeLog, equals([atLimit]));

      expect(
        () => base.withEvent(atLimit.copyWith(id: '')),
        throwsA(isA<ArgumentError>().having((e) => e.name, 'name', 'id')),
      );
      expect(
        () => base.withEvent(
          atLimit.copyWith(id: 'i' * (CampaignProfile.maxPartyEventIdLength + 1)),
        ),
        throwsA(isA<ArgumentError>().having((e) => e.name, 'name', 'id')),
      );
      expect(
        () => base.withEvent(
          atLimit.copyWith(
            roomCode: 'r' * (CampaignProfile.maxPartyEventRoomCodeLength + 1),
          ),
        ),
        throwsA(isA<ArgumentError>().having((e) => e.name, 'name', 'roomCode')),
      );
      expect(
        () => base.withEvent(
          atLimit.copyWith(
            type: 't' * (CampaignProfile.maxPartyEventTypeLength + 1),
          ),
        ),
        throwsA(isA<ArgumentError>().having((e) => e.name, 'name', 'type')),
      );
      expect(
        () => base.withEvent(
          atLimit.copyWith(
            playerName: 'p' * (CampaignProfile.maxPartyEventPlayerNameLength + 1),
          ),
        ),
        throwsA(isA<ArgumentError>().having((e) => e.name, 'name', 'playerName')),
      );
      expect(
        () => base.withEvent(
          atLimit.copyWith(
            details: 'd' * (CampaignProfile.maxPartyEventDetailsLength + 1),
          ),
        ),
        throwsA(isA<ArgumentError>().having((e) => e.name, 'name', 'details')),
      );
      expect(
        () => base.withEvent(
          atLimit.copyWith(
            entityId: 'e' * (CampaignProfile.maxPartyEventEntityIdLength + 1),
          ),
        ),
        throwsA(isA<ArgumentError>().having((e) => e.name, 'name', 'entityId')),
      );
    });

    test('cap 200 keeps newest 200 and stored 250-event log loads as stored until first withEvent', () {
      final base = CampaignProfile.initial(
        id: 'camp_ev_4',
        name: 'Event Cap',
        nodeId: 'n1',
      );
      final initial200 = [for (var i = 0; i < 200; i++) _makeEvent(i)];
      final atCap = base.copyWith(changeLog: initial200);
      final added = atCap.withEvent(_makeEvent(200));

      expect(added.changeLog.length, equals(CampaignProfile.maxChangeLogEvents));
      expect(added.changeLog.first.id, equals('ev_0001'));
      expect(added.changeLog.last.id, equals('ev_0200'));

      // Stored 250-event log loads as stored (no constructor trim)
      final legacy250 = [for (var i = 0; i < 250; i++) _makeEvent(i)];
      final loaded = base.copyWith(changeLog: legacy250);
      expect(loaded.changeLog.length, equals(250));

      // First withEvent trims to newest 200
      final afterWrite = loaded.withEvent(_makeEvent(250));
      expect(afterWrite.changeLog.length, equals(CampaignProfile.maxChangeLogEvents));
      expect(afterWrite.changeLog.first.id, equals('ev_0051'));
      expect(afterWrite.changeLog.last.id, equals('ev_0250'));
    });

    test('Fix 3.1 cap law: joinChangeLog with cap=5 is commutative, associative, idempotent, sorted, and keeps exact newest cap across 330 seeds', () {
      const cap = 5;
      const totalSeeds = 330;

      List<PartyEvent> drawLog(Random rng, List<PartyEvent> pool) {
        final count = rng.nextInt(10);
        final picked = <PartyEvent>[];
        for (var i = 0; i < count; i++) {
          picked.add(pool[rng.nextInt(pool.length)]);
        }
        return picked;
      }

      for (var seed = 1; seed <= totalSeeds; seed++) {
        final rng = Random(seed * 4099 + 13);
        final pool = <PartyEvent>[
          for (var i = 0; i < 12; i++)
            _makeEvent(
              i,
              secondsOffset: rng.nextInt(6) * 10,
              id: 'pool_${seed}_${i.toString().padLeft(2, '0')}',
            ),
        ];

        final a = drawLog(rng, pool);
        final b = drawLog(rng, pool);
        final c = drawLog(rng, pool);

        final ab = joinChangeLog(a, b, maxEvents: cap);
        final ba = joinChangeLog(b, a, maxEvents: cap);
        expect(ab, equals(ba), reason: 'Commutativity failed at seed $seed');

        final aa = joinChangeLog(a, a, maxEvents: cap);
        final aaaa = joinChangeLog(aa, aa, maxEvents: cap);
        expect(aaaa, equals(aa), reason: 'Idempotence failed at seed $seed');

        final abThenC = joinChangeLog(ab, c, maxEvents: cap);
        final bc = joinChangeLog(b, c, maxEvents: cap);
        final aThenBc = joinChangeLog(a, bc, maxEvents: cap);
        expect(abThenC, equals(aThenBc), reason: 'Associativity failed at seed $seed');

        expect(abThenC.length, lessThanOrEqualTo(cap), reason: 'Exceeded cap at seed $seed');

        // Exact newest `cap` of the full union of a, b, c
        final unionById = <String, PartyEvent>{};
        for (final ev in [...a, ...b, ...c]) {
          unionById[ev.id] = ev;
        }
        final fullSorted = unionById.values.toList()
          ..sort((x, y) {
            final cmp = x.timestamp.compareTo(y.timestamp);
            return cmp != 0 ? cmp : x.id.compareTo(y.id);
          });
        final expectedNewest = fullSorted.length > cap
            ? fullSorted.sublist(fullSorted.length - cap)
            : fullSorted;

        expect(
          abThenC,
          equals(expectedNewest),
          reason: 'Result does not hold exact newest cap events at seed $seed',
        );
      }
    });
  });
}
