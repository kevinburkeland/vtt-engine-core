import 'package:test/test.dart';
import 'package:vtt_engine_core/crdt/hybrid_logical_clock.dart';
import 'package:vtt_engine_core/models/aggregate_hlc_extractor.dart';
import 'package:vtt_engine_core/models/campaign_profile.dart';

void main() {
  group('Fix 3.1: CampaignProfile.partyLoot', () {
    const ts1 = HybridLogicalClock(
      physicalTime: 1000,
      logicalCounter: 0,
      nodeId: 'node_a',
    );
    const ts2 = HybridLogicalClock(
      physicalTime: 2000,
      logicalCounter: 0,
      nodeId: 'node_b',
    );
    const ts3 = HybridLogicalClock(
      physicalTime: 3000,
      logicalCounter: 0,
      nodeId: 'node_a',
    );

    test('newer item wins in both merge orders and older never overwrites newer', () {
      final base = CampaignProfile.initial(
        id: 'camp_loot_1',
        name: 'Vault Test',
        nodeId: 'node_a',
      );
      final older = base.withPartyLootItem('loot_1', '{"n":"Old Ring"}', ts1);
      final newer = base.withPartyLootItem('loot_1', '{"n":"Silver Ring"}', ts2);

      final ab = CampaignProfile.join(older, newer);
      final ba = CampaignProfile.join(newer, older);

      expect(ab, equals(ba));
      expect(ab.hashCode, equals(ba.hashCode));
      expect(CampaignProfile.join(base, base), equals(base));
      expect(base.merge(older), equals(older));
      expect(ab.partyLootItemOf('loot_1'), equals('{"n":"Silver Ring"}'));
      expect(ba.partyLootItemOf('loot_1'), equals('{"n":"Silver Ring"}'));

      // Merging older back into newer keeps newer
      final afterOlder = CampaignProfile.join(newer, older);
      expect(afterOlder.partyLootItemOf('loot_1'), equals('{"n":"Silver Ring"}'));
    });

    test('removal with newer HLC hides item and survives merge with older add in both orders', () {
      final base = CampaignProfile.initial(
        id: 'camp_loot_2',
        name: 'Vault Tombstone',
        nodeId: 'node_a',
      );
      final added = base.withPartyLootItem('loot_1', '{"n":"Azurite"}', ts1);
      final removed = added.withoutPartyLootItem('loot_1', ts2);

      expect(removed.partyLootItemOf('loot_1'), isNull);

      final ab = CampaignProfile.join(added, removed);
      final ba = CampaignProfile.join(removed, added);

      expect(ab, equals(ba));
      expect(ab.partyLootItemOf('loot_1'), isNull);
      expect(ab.partyLoot.tombstones.containsKey('loot_1'), isTrue);

      // Re-add with even newer HLC restores it
      final reAdded = removed.withPartyLootItem('loot_1', '{"n":"Azurite II"}', ts3);
      expect(
        CampaignProfile.join(removed, reAdded).partyLootItemOf('loot_1'),
        equals('{"n":"Azurite II"}'),
      );
    });

    test('withPartyLootItem and withoutPartyLootItem enforce limits and authoritative HLC', () {
      final base = CampaignProfile.initial(
        id: 'camp_loot_3',
        name: 'Vault Limits',
        nodeId: 'node_a',
      );

      final maxId = 'l' * CampaignProfile.maxPartyLootIdLength;
      final overId = 'l' * (CampaignProfile.maxPartyLootIdLength + 1);
      final maxItem = 'v' * CampaignProfile.maxPartyLootItemLength;
      final overItem = 'v' * (CampaignProfile.maxPartyLootItemLength + 1);

      // At limit: accepted
      final ok = base.withPartyLootItem(maxId, maxItem, ts1);
      expect(ok.partyLootItemOf(maxId), equals(maxItem));
      final okRemoved = ok.withoutPartyLootItem(maxId, ts2);
      expect(okRemoved.partyLootItemOf(maxId), isNull);

      // Empty or over limit: ArgumentError naming the argument
      expect(
        () => base.withPartyLootItem('', '{"n":"x"}', ts1),
        throwsA(isA<ArgumentError>().having((e) => e.name, 'name', 'lootId')),
      );
      expect(
        () => base.withPartyLootItem(overId, '{"n":"x"}', ts1),
        throwsA(isA<ArgumentError>().having((e) => e.name, 'name', 'lootId')),
      );
      expect(
        () => base.withPartyLootItem('loot_1', '', ts1),
        throwsA(isA<ArgumentError>().having((e) => e.name, 'name', 'itemJson')),
      );
      expect(
        () => base.withPartyLootItem('loot_1', overItem, ts1),
        throwsA(isA<ArgumentError>().having((e) => e.name, 'name', 'itemJson')),
      );
      expect(
        () => base.withoutPartyLootItem('', ts1),
        throwsA(isA<ArgumentError>().having((e) => e.name, 'name', 'lootId')),
      );
      expect(
        () => base.withoutPartyLootItem(overId, ts1),
        throwsA(isA<ArgumentError>().having((e) => e.name, 'name', 'lootId')),
      );

      // Genesis timestamp rejected
      expect(
        () => base.withPartyLootItem('loot_1', '{"n":"x"}', HybridLogicalClock.genesis),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => base.withoutPartyLootItem('loot_1', HybridLogicalClock.genesis),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('extractCampaignProfileTimestamps includes partyLoot item and tombstone timestamps', () {
      final base = CampaignProfile.initial(
        id: 'camp_loot_4',
        name: 'Vault HLC',
        nodeId: 'node_a',
      );
      final withItems = base
          .withPartyLootItem('loot_a', '{"n":"Ring"}', ts1)
          .withPartyLootItem('loot_b', '{"n":"Gem"}', ts2)
          .withoutPartyLootItem('loot_b', ts3);

      final extracted = extractCampaignProfileTimestamps(withItems);
      expect(extracted, containsAll([ts1, ts3]));
    });
  });
}
