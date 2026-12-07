import 'package:test/test.dart';
import 'package:vtt_engine_core/vtt_engine_core.dart';

void main() {
  group('CampaignProfile partyStatus (Fix 3.1)', () {
    CampaignProfile makeBase() => CampaignProfile.initial(
          id: 'camp_status_1',
          name: 'Status Test Campaign',
          nodeId: 'node_a',
        );

    const hlcOld = HybridLogicalClock(
      physicalTime: 1000,
      logicalCounter: 1,
      nodeId: 'node_a',
    );
    const hlcNew = HybridLogicalClock(
      physicalTime: 2000,
      logicalCounter: 1,
      nodeId: 'node_b',
    );
    const hlcNewer = HybridLogicalClock(
      physicalTime: 3000,
      logicalCounter: 1,
      nodeId: 'node_c',
    );

    test('newer status wins in both merge orders and older never overwrites newer', () {
      final base = makeBase();
      final pOld = base.withPartyStatus('char-1', '{"v":1}', hlcOld);
      final pNew = base.withPartyStatus('char-1', '{"v":2}', hlcNew);

      final ab = CampaignProfile.join(pOld, pNew);
      final ba = CampaignProfile.join(pNew, pOld);

      expect(ab, equals(ba));
      expect(ab.partyStatusOf('char-1'), equals('{"v":2}'));
      expect(ba.partyStatusOf('char-1'), equals('{"v":2}'));

      // Applying older status directly onto newer does not overwrite.
      final staleApply = pNew.withPartyStatus('char-1', '{"v":1}', hlcOld);
      expect(staleApply.partyStatusOf('char-1'), equals('{"v":2}'));
    });

    test('removal with newer HLC hides status and survives merge with older add in both orders', () {
      final base = makeBase();
      final pAdded = base.withPartyStatus('char-1', '{"v":1}', hlcOld);
      final pRemoved = pAdded.withoutPartyStatus('char-1', hlcNew);

      expect(pRemoved.partyStatusOf('char-1'), isNull);

      final ab = CampaignProfile.join(pAdded, pRemoved);
      final ba = CampaignProfile.join(pRemoved, pAdded);

      expect(ab, equals(ba));
      expect(ab.partyStatusOf('char-1'), isNull);
      expect(ba.partyStatusOf('char-1'), isNull);
    });

    test('re-add after removal with newer HLC shows again', () {
      final base = makeBase();
      final pAdded = base.withPartyStatus('char-1', '{"v":1}', hlcOld);
      final pRemoved = pAdded.withoutPartyStatus('char-1', hlcNew);
      final pReadded = pRemoved.withPartyStatus('char-1', '{"v":3}', hlcNewer);

      final ab = CampaignProfile.join(pRemoved, pReadded);
      final ba = CampaignProfile.join(pReadded, pRemoved);

      expect(ab, equals(ba));
      expect(ab.partyStatusOf('char-1'), equals('{"v":3}'));
      expect(ba.partyStatusOf('char-1'), equals('{"v":3}'));
    });

    test('withPartyStatus and withoutPartyStatus enforce slug, payload, and timestamp limits', () {
      final base = makeBase();
      final maxSlug = 's' * CampaignProfile.maxPartyStatusSlugLength;
      final overSlug = 's' * (CampaignProfile.maxPartyStatusSlugLength + 1);
      final maxPayload = 'p' * CampaignProfile.maxPartyStatusLength;
      final overPayload = 'p' * (CampaignProfile.maxPartyStatusLength + 1);

      // Accepted at exact limits
      final atLimits = base.withPartyStatus(maxSlug, maxPayload, hlcOld);
      expect(atLimits.partyStatusOf(maxSlug), equals(maxPayload));
      final removedAtLimit = atLimits.withoutPartyStatus(maxSlug, hlcNew);
      expect(removedAtLimit.partyStatusOf(maxSlug), isNull);

      // Refused: empty slug or over slug limit
      expect(
        () => base.withPartyStatus('', '{"v":1}', hlcOld),
        throwsA(isA<ArgumentError>().having((e) => e.name, 'name', 'characterSlug')),
      );
      expect(
        () => base.withPartyStatus(overSlug, '{"v":1}', hlcOld),
        throwsA(isA<ArgumentError>().having((e) => e.name, 'name', 'characterSlug')),
      );
      expect(
        () => base.withoutPartyStatus('', hlcOld),
        throwsA(isA<ArgumentError>().having((e) => e.name, 'name', 'characterSlug')),
      );
      expect(
        () => base.withoutPartyStatus(overSlug, hlcOld),
        throwsA(isA<ArgumentError>().having((e) => e.name, 'name', 'characterSlug')),
      );

      // Refused: empty payload or over payload limit
      expect(
        () => base.withPartyStatus('char-1', '', hlcOld),
        throwsA(isA<ArgumentError>().having((e) => e.name, 'name', 'statusJson')),
      );
      expect(
        () => base.withPartyStatus('char-1', overPayload, hlcOld),
        throwsA(isA<ArgumentError>().having((e) => e.name, 'name', 'statusJson')),
      );

      // Refused: genesis timestamp
      expect(
        () => base.withPartyStatus('char-1', '{"v":1}', HybridLogicalClock.genesis),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => base.withoutPartyStatus('char-1', HybridLogicalClock.genesis),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('extractCampaignProfileTimestamps includes partyStatus add and tombstone timestamps', () {
      final base = makeBase();
      final withAdd = base.withPartyStatus('char-1', '{"v":1}', hlcOld);
      final withRemove = withAdd.withoutPartyStatus('char-2', hlcNew);

      final extracted = extractCampaignProfileTimestamps(withRemove);
      expect(extracted, contains(hlcOld));
      expect(extracted, contains(hlcNew));
    });
  });
}
