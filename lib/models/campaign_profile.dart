import 'package:collection/collection.dart';
import 'package:meta/meta.dart';
import '../crdt/crdt_lww_register.dart';
import '../crdt/crdt_or_set.dart';
import '../crdt/hybrid_logical_clock.dart';
import '../crdt/stateful_hlc_clock.dart';
import '../rules/i_ruleset_module.dart';
import '../rules/ruleset_edition.dart';
import '../utils/aggregate_join_utils.dart';
import 'character_models.dart';
import 'session_graph_models.dart';
import 'value_objects/blob_ref.dart';
import 'value_objects/map_grid.dart';
import 'value_objects/map_token.dart';
import 'party_event.dart';
import 'party_purse.dart';

/// Immutable Campaign Profile representing an isolated campaign / DM workspace state.
/// This is a pure Domain Entity devoid of persistence and serialization concerns.
@immutable
class CampaignProfile {
  final String id;
  final CrdtLwwRegister<String> nameRegister;
  final RulesetRef edition;
  final DateTime createdAt;
  final DateTime lastPlayedAt;
  final RoomNodeState roomState;
  final CrdtOrSet<String> partyRoster;
  final CrdtOrSet<String> pinnedRules;
  final CrdtLwwRegister<String> notesRegister;
  final CrdtLwwRegister<BlobRef?> activeMapRegister;
  final CrdtLwwRegister<MapGrid?> mapGridRegister;
  final CrdtOrSet<MapToken> mapTokens;
  final CrdtOrSet<MapTokenCell> mapTokenCells;
  static const int maxPartyStatusSlugLength = 128;
  static const int maxPartyStatusLength = 262144;
  static const int maxPartyLootIdLength = 128;
  static const int maxPartyLootItemLength = 8192;
  static const int maxPartyLootItems = 200;
  static const int maxChangeLogEvents = 200;
  static const int maxPartyEventIdLength = 128;
  static const int maxPartyEventRoomCodeLength = 32;
  static const int maxPartyEventTypeLength = 64;
  static const int maxPartyEventPlayerNameLength = 256;
  static const int maxPartyEventDetailsLength = 5000;
  static const int maxPartyEventEntityIdLength = 128;

  final CrdtOrSet<String> minionOwners;
  final CrdtOrSet<String> partyStatus;
  final CrdtOrSet<String> partyLoot;
  final PartyPurse partyPurse;
  final Map<String, PartyPurse> memberPurses;
  final List<PartyEvent> changeLog;

  /// Identifier of the active ruleset module.
  String get rulesetId => edition.rulesetId;

  String get name => nameRegister.value;
  String get notesMarkdown => notesRegister.value;
  BlobRef? get activeMap => activeMapRegister.value;
  MapGrid? get mapGrid => mapGridRegister.value;

  static const CrdtLwwRegister<BlobRef?> noActiveMap = CrdtLwwRegister<BlobRef?>(
    value: null,
    timestamp: HybridLogicalClock.genesis,
  );

  static const CrdtLwwRegister<MapGrid?> noMapGrid = CrdtLwwRegister<MapGrid?>(
    value: null,
    timestamp: HybridLogicalClock.genesis,
  );

  /// Derived view of currently active pinned rule identifiers.
  Set<String> get pinnedRuleIds => Set.unmodifiable(pinnedRules.activeValues.toSet());

  /// Derived view of currently active party character identifiers, sorted deterministically.
  List<String> get partyCharacterIds =>
      List.unmodifiable(partyRoster.activeValues.toList()..sort());

  static const _listEventEquality = ListEquality<PartyEvent>();
  static const _mapPurseEquality = MapEquality<String, PartyPurse>();

  CampaignProfile.raw({
    required this.id,
    CrdtLwwRegister<String>? nameRegister,
    String? name,
    HybridLogicalClock? nameTimestamp,
    RulesetRef? edition = const RulesetIdentifier('generic_tabletop'),
    required this.createdAt,
    required this.lastPlayedAt,
    required this.roomState,
    CrdtOrSet<String>? partyRoster,
    List<String>? partyCharacterIds,
    Set<String>? pinnedRuleIds,
    CrdtOrSet<String>? pinnedRules,
    required this.notesRegister,
    CrdtLwwRegister<BlobRef?>? activeMapRegister,
    CrdtLwwRegister<MapGrid?>? mapGridRegister,
    CrdtOrSet<MapToken>? mapTokens,
    CrdtOrSet<MapTokenCell>? mapTokenCells,
    CrdtOrSet<String>? minionOwners,
    CrdtOrSet<String>? partyStatus,
    CrdtOrSet<String>? partyLoot,
    this.partyPurse = const PartyPurse.empty(),
    Map<String, PartyPurse> memberPurses = const {},
    List<PartyEvent> changeLog = const [],
  })  : edition = edition ?? const RulesetIdentifier('generic_tabletop'),
        memberPurses = Map.unmodifiable(memberPurses),
        nameRegister = nameRegister ??
            (nameTimestamp != null
                ? CrdtLwwRegister<String>(
                    value: name ?? '',
                    timestamp: nameTimestamp,
                  )
                : CrdtLwwRegister<String>(
                    value: name ?? '',
                    timestamp: const HybridLogicalClock(
                      physicalTime: 0,
                      logicalCounter: 0,
                      nodeId: 'genesis',
                    ),
                  )),
        partyRoster = partyRoster ??
            (partyCharacterIds != null && partyCharacterIds.isNotEmpty
                ? _buildInitialPartyRoster(partyCharacterIds)
                : const CrdtOrSet<String>.empty()),
        pinnedRules = pinnedRules ??
            (pinnedRuleIds != null && pinnedRuleIds.isNotEmpty
                ? _buildInitialPinnedRules(pinnedRuleIds)
                : const CrdtOrSet<String>.empty()),
        activeMapRegister = activeMapRegister ?? noActiveMap,
        mapGridRegister = mapGridRegister ?? noMapGrid,
        mapTokens = mapTokens ?? const CrdtOrSet<MapToken>.empty(),
        mapTokenCells = mapTokenCells ?? const CrdtOrSet<MapTokenCell>.empty(),
        minionOwners = minionOwners ?? const CrdtOrSet<String>.empty(),
        partyStatus = partyStatus ?? const CrdtOrSet<String>.empty(),
        partyLoot = partyLoot ?? const CrdtOrSet<String>.empty(),
        changeLog = List.unmodifiable(changeLog);

  static CrdtOrSet<String> _buildInitialPartyRoster(Iterable<String> ids) {
    final entries =
        <({String id, String item, HybridLogicalClock timestamp})>[];
    for (final id in ids) {
      entries.add((
        id: id,
        item: id,
        timestamp: const HybridLogicalClock(
          physicalTime: 0,
          logicalCounter: 0,
          nodeId: 'genesis',
        ),
      ));
    }
    return const CrdtOrSet<String>.empty().addBatch(entries);
  }

  static CrdtOrSet<String> _buildInitialPinnedRules(Set<String> ruleIds) {
    final entries =
        <({String id, String item, HybridLogicalClock timestamp})>[];
    for (final id in ruleIds) {
      entries.add((
        id: id,
        item: id,
        timestamp: const HybridLogicalClock(
          physicalTime: 0,
          logicalCounter: 0,
          nodeId: 'genesis',
        ),
      ));
    }
    return const CrdtOrSet<String>.empty().addBatch(entries);
  }

  factory CampaignProfile({
    required String id,
    String? name,
    CrdtLwwRegister<String>? nameRegister,
    RulesetRef? edition = const RulesetIdentifier('generic_tabletop'),
    String? rulesetId,
    required DateTime createdAt,
    required DateTime lastPlayedAt,
    required RoomNodeState roomState,
    CrdtOrSet<String>? partyRoster,
    List<String>? partyCharacterIds,
    Set<String>? pinnedRuleIds,
    CrdtOrSet<String>? pinnedRules,
    CrdtLwwRegister<String>? notesRegister,
    String? notesMarkdown,
    PartyPurse partyPurse = const PartyPurse.empty(),
    Map<String, PartyPurse> memberPurses = const {},
    List<PartyEvent> changeLog = const [],
    required String nodeId,
  }) {
    final effectiveEdition =
        (rulesetId != null ? RulesetIdentifier(rulesetId) : null) ??
            edition ??
            const RulesetIdentifier('generic_tabletop');
    final effectiveNameRegister = nameRegister ??
        (name != null
            ? CrdtLwwRegister<String>(
                value: name,
                timestamp: HybridLogicalClock(
                  physicalTime: 0,
                  logicalCounter: 0,
                  nodeId: nodeId,
                ),
              )
            : CrdtLwwRegister<String>(
                value: '',
                timestamp: HybridLogicalClock(
                  physicalTime: 0,
                  logicalCounter: 0,
                  nodeId: nodeId,
                ),
              ));
    final effectiveNotesRegister = notesRegister ??
        (notesMarkdown != null
            ? CrdtLwwRegister<String>(
                value: notesMarkdown,
                timestamp: HybridLogicalClock(
                  physicalTime: 0,
                  logicalCounter: 0,
                  nodeId: nodeId,
                ),
              )
            : CrdtLwwRegister<String>(
                value: '',
                timestamp: HybridLogicalClock(
                  physicalTime: 0,
                  logicalCounter: 0,
                  nodeId: nodeId,
                ),
              ));

    return CampaignProfile.raw(
      id: id,
      nameRegister: effectiveNameRegister,
      edition: effectiveEdition,
      createdAt: createdAt,
      lastPlayedAt: lastPlayedAt,
      roomState: roomState,
      partyRoster: partyRoster,
      partyCharacterIds: partyCharacterIds,
      pinnedRuleIds: pinnedRuleIds,
      pinnedRules: pinnedRules,
      notesRegister: effectiveNotesRegister,
      partyPurse: partyPurse,
      memberPurses: memberPurses,
      changeLog: changeLog,
    );
  }

  /// Factory creating an initial/blank campaign profile.
  factory CampaignProfile.initial({
    required String id,
    required String name,
    CrdtLwwRegister<String>? nameRegister,
    RulesetRef? edition,
    String? rulesetId,
    required String nodeId,
    DateTime? now,
  }) {
    final timestamp = now ?? DateTime.now().toUtc();
    return CampaignProfile(
      id: id,
      name: name,
      nameRegister: nameRegister,
      edition: (rulesetId != null ? RulesetIdentifier(rulesetId) : null) ??
          edition ??
          const RulesetIdentifier('generic_tabletop'),
      createdAt: timestamp,
      lastPlayedAt: timestamp,
      roomState: const RoomNodeState.empty(),
      partyCharacterIds: const [],
      pinnedRuleIds: const {},
      notesMarkdown: '',
      partyPurse: const PartyPurse.empty(),
      nodeId: nodeId,
    );
  }

  static RulesetRef defaultRulesetEdition =
      const RulesetIdentifier('generic_tabletop');
  static Set<String> defaultPinnedRulesFallback = const {};

  /// Factory creating a fresh default campaign profile.
  factory CampaignProfile.defaultProfile({
    String? id,
    String? name,
    CrdtLwwRegister<String>? nameRegister,
    RulesetRef? edition,
    String? rulesetId,
    Set<String> defaultPinnedRules = const {},
    IRulesetModule<TabletopCharacter>? rulesetModule,
    required String nodeId,
    HybridLogicalClock? timestamp,
    StatefulHlcClock? clock,
  }) {
    final authoritativeTimestamp = timestamp ?? clock?.nextTimestamp();
    if (authoritativeTimestamp == null) {
      throw ArgumentError(
        'CampaignProfile.defaultProfile requires an authoritative timestamp or StatefulHlcClock at active creation boundary.',
      );
    }
    if (authoritativeTimestamp.nodeId == 'genesis') {
      throw ArgumentError(
        'CampaignProfile.defaultProfile: "genesis" sentinel cannot be used for active creation causality.',
      );
    }
    if (nodeId.isNotEmpty && nodeId != authoritativeTimestamp.nodeId) {
      throw ArgumentError(
        'CampaignProfile.defaultProfile writer identity mismatch: '
        'nodeId ("$nodeId") does not match timestamp.nodeId ("${authoritativeTimestamp.nodeId}").',
      );
    }

    final now = DateTime.now();
    final profileId = id ?? 'campaign_${now.millisecondsSinceEpoch}';
    final campaignName = name ?? 'My Campaign';
    final effectiveEdition =
        (rulesetId != null ? RulesetIdentifier(rulesetId) : null) ??
            edition ??
            defaultRulesetEdition;
    final effectivePinned = defaultPinnedRules.isNotEmpty
        ? defaultPinnedRules
        : (rulesetModule?.defaultPinnedRules ?? defaultPinnedRulesFallback);

    final entries = <({String id, String item, HybridLogicalClock timestamp})>[];
    for (final ruleId in effectivePinned) {
      entries.add((
        id: ruleId,
        item: ruleId,
        timestamp: authoritativeTimestamp,
      ));
    }
    final initialPinned = const CrdtOrSet<String>.empty().addBatch(entries);

    final effectiveNameRegister = nameRegister ??
        CrdtLwwRegister<String>(
          value: campaignName,
          timestamp: authoritativeTimestamp,
        );

    final effectiveNotesRegister = CrdtLwwRegister<String>(
      value: '',
      timestamp: authoritativeTimestamp,
    );

    return CampaignProfile.raw(
      id: profileId,
      nameRegister: effectiveNameRegister,
      edition: effectiveEdition,
      createdAt: now,
      lastPlayedAt: now,
      roomState: const RoomNodeState.empty(),
      partyRoster: const CrdtOrSet<String>.empty(),
      partyCharacterIds: const [],
      pinnedRuleIds: effectivePinned,
      pinnedRules: initialPinned,
      notesRegister: effectiveNotesRegister,
      partyPurse: const PartyPurse.empty(),
      memberPurses: const {},
      changeLog: const [],
    );
  }

  /// Creates an unauthored placeholder profile for a joiner or unauthored room adoption.
  ///
  /// Invariant: All authored-text registers ([nameRegister], [roomState.titleRegister],
  /// [roomState.descriptionRegister], [notesRegister]) are stamped with
  /// [HybridLogicalClock.genesis] so they deterministically lose to any authored write.
  /// Description and notes are initialized to empty strings.
  /// This constructor intentionally accepts no clock or timestamp parameter.
  factory CampaignProfile.placeholder({
    required String id,
    required String roomCode,
    required String name,
    required String stagingTitle,
    RulesetRef? edition = const RulesetIdentifier('generic_tabletop'),
    String? rulesetId,
    DateTime? createdAt,
    DateTime? lastPlayedAt,
    CrdtOrSet<String>? partyRoster,
  }) {
    final now = DateTime.now().toUtc();
    final effectiveEdition =
        (rulesetId != null ? RulesetIdentifier(rulesetId) : null) ??
            edition ??
            const RulesetIdentifier('generic_tabletop');
    return CampaignProfile.raw(
      id: id,
      nameRegister: CrdtLwwRegister<String>(
        value: name,
        timestamp: HybridLogicalClock.genesis,
      ),
      edition: effectiveEdition,
      createdAt: createdAt ?? now,
      lastPlayedAt: lastPlayedAt ?? now,
      roomState: RoomNodeState(
        roomId: 'room_$roomCode',
        roomCode: roomCode,
        titleRegister: CrdtLwwRegister<String>(
          value: stagingTitle,
          timestamp: HybridLogicalClock.genesis,
        ),
        descriptionRegister: const CrdtLwwRegister<String>(
          value: '',
          timestamp: HybridLogicalClock.genesis,
        ),
      ),
      partyRoster: partyRoster ?? const CrdtOrSet<String>.empty(),
      partyCharacterIds: const [],
      pinnedRuleIds: const {},
      pinnedRules: const CrdtOrSet<String>.empty(),
      notesRegister: const CrdtLwwRegister<String>(
        value: '',
        timestamp: HybridLogicalClock.genesis,
      ),
      partyPurse: const PartyPurse.empty(),
      memberPurses: const {},
      changeLog: const [],
    );
  }

  CampaignProfile copyWith({
    String? id,
    String? name,
    CrdtLwwRegister<String>? nameRegister,
    HybridLogicalClock? nameTimestamp,
    RulesetRef? edition,
    String? rulesetId,
    DateTime? createdAt,
    DateTime? lastPlayedAt,
    RoomNodeState? roomState,
    CrdtOrSet<String>? partyRoster,
    List<String>? partyCharacterIds,
    Set<String>? pinnedRuleIds,
    CrdtOrSet<String>? pinnedRules,
    String? notesMarkdown,
    CrdtLwwRegister<String>? notesRegister,
    CrdtLwwRegister<BlobRef?>? activeMapRegister,
    CrdtLwwRegister<MapGrid?>? mapGridRegister,
    CrdtOrSet<MapToken>? mapTokens,
    CrdtOrSet<MapTokenCell>? mapTokenCells,
    CrdtOrSet<String>? minionOwners,
    CrdtOrSet<String>? partyStatus,
    CrdtOrSet<String>? partyLoot,
    PartyPurse? partyPurse,
    Map<String, PartyPurse>? memberPurses,
    List<PartyEvent>? changeLog,
    HybridLogicalClock? notesTimestamp,
  }) {
    final CrdtLwwRegister<String> resolvedNameRegister;
    if (nameRegister != null) {
      resolvedNameRegister = nameRegister;
    } else if (name != null) {
      if (nameTimestamp == null) {
        throw ArgumentError(
          'Updating name via copyWith requires an authoritative nameTimestamp stamped by StatefulHlcClock.',
        );
      }
      resolvedNameRegister = CrdtLwwRegister<String>(
        value: name,
        timestamp: nameTimestamp,
      );
    } else if (nameTimestamp != null) {
      throw ArgumentError(
        'Updating nameTimestamp via copyWith requires an authoritative name.',
      );
    } else {
      resolvedNameRegister = this.nameRegister;
    }

    final CrdtLwwRegister<String> resolvedNotesRegister;
    if (notesRegister != null) {
      resolvedNotesRegister = notesRegister;
    } else if (notesMarkdown != null) {
      if (notesTimestamp == null) {
        throw ArgumentError(
          'Updating notesMarkdown via copyWith requires an authoritative notesTimestamp stamped by StatefulHlcClock.',
        );
      }
      resolvedNotesRegister = CrdtLwwRegister<String>(
        value: notesMarkdown,
        timestamp: notesTimestamp,
      );
    } else if (notesTimestamp != null) {
      throw ArgumentError(
        'Updating notesTimestamp via copyWith requires an authoritative notesMarkdown.',
      );
    } else {
      resolvedNotesRegister = this.notesRegister;
    }

    final effectivePartyRoster = partyRoster ??
        (partyCharacterIds != null
            ? _buildInitialPartyRoster(partyCharacterIds)
            : this.partyRoster);

    final effectivePinnedRules = pinnedRules ??
        (pinnedRuleIds != null
            ? _buildInitialPinnedRules(pinnedRuleIds)
            : this.pinnedRules);

    return CampaignProfile.raw(
      id: id ?? this.id,
      nameRegister: resolvedNameRegister,
      edition: edition ??
          (rulesetId != null ? RulesetIdentifier(rulesetId) : null) ??
          this.edition,
      createdAt: createdAt ?? this.createdAt,
      lastPlayedAt: lastPlayedAt ?? this.lastPlayedAt,
      roomState: roomState ?? this.roomState,
      partyRoster: effectivePartyRoster,
      pinnedRules: effectivePinnedRules,
      notesRegister: resolvedNotesRegister,
      activeMapRegister: activeMapRegister ?? this.activeMapRegister,
      mapGridRegister: mapGridRegister ?? this.mapGridRegister,
      mapTokens: mapTokens ?? this.mapTokens,
      mapTokenCells: mapTokenCells ?? this.mapTokenCells,
      minionOwners: minionOwners ?? this.minionOwners,
      partyStatus: partyStatus ?? this.partyStatus,
      partyLoot: partyLoot ?? this.partyLoot,
      partyPurse: partyPurse ?? this.partyPurse,
      memberPurses: memberPurses != null ? Map<String, PartyPurse>.from(memberPurses) : this.memberPurses,
      changeLog:
          changeLog != null ? List<PartyEvent>.from(changeLog) : this.changeLog,
    );
  }

  CampaignProfile withActiveMap(BlobRef? map, HybridLogicalClock timestamp) {
    if (timestamp.physicalTime == 0 || timestamp.nodeId == 'genesis') {
      throw ArgumentError(
        'CampaignProfile.withActiveMap requires an authoritative timestamp '
        'with physicalTime > 0 and nodeId != "genesis".',
      );
    }
    return copyWith(
      activeMapRegister: CrdtLwwRegister<BlobRef?>(
        value: map,
        timestamp: timestamp,
      ),
    );
  }

  CampaignProfile withMapGrid(MapGrid? grid, HybridLogicalClock timestamp) {
    if (timestamp.physicalTime == 0 || timestamp.nodeId == 'genesis') {
      throw ArgumentError(
        'CampaignProfile.withMapGrid requires an authoritative timestamp '
        'with physicalTime > 0 and nodeId != "genesis".',
      );
    }
    return copyWith(
      mapGridRegister: CrdtLwwRegister<MapGrid?>(
        value: grid,
        timestamp: timestamp,
      ),
    );
  }

  CampaignProfile withTokenPlaced(MapToken token, MapTokenCell cell, HybridLogicalClock ts) {
    if (ts.physicalTime == 0 || ts.nodeId == 'genesis') {
      throw ArgumentError(
        'CampaignProfile.withTokenPlaced requires an authoritative timestamp '
        'with physicalTime > 0 and nodeId != "genesis".',
      );
    }
    if (mapTokens.items.containsKey(token.id) || mapTokens.tombstones.containsKey(token.id)) {
      throw StateError('Cannot place token: ID "${token.id}" has already been used.');
    }
    return copyWith(
      mapTokens: mapTokens.add(token.id, token, ts),
      mapTokenCells: mapTokenCells.add(token.id, cell, ts),
    );
  }

  CampaignProfile withTokenMoved(String tokenId, MapTokenCell cell, HybridLogicalClock ts) {
    if (ts.physicalTime == 0 || ts.nodeId == 'genesis') {
      throw ArgumentError(
        'CampaignProfile.withTokenMoved requires an authoritative timestamp '
        'with physicalTime > 0 and nodeId != "genesis".',
      );
    }
    if (!mapTokens.items.containsKey(tokenId)) {
      return this;
    }
    return copyWith(
      mapTokenCells: mapTokenCells.add(tokenId, cell, ts),
    );
  }

  CampaignProfile withTokenRemoved(String tokenId, HybridLogicalClock ts) {
    if (ts.physicalTime == 0 || ts.nodeId == 'genesis') {
      throw ArgumentError(
        'CampaignProfile.withTokenRemoved requires an authoritative timestamp '
        'with physicalTime > 0 and nodeId != "genesis".',
      );
    }
    return copyWith(
      mapTokens: mapTokens.remove(tokenId, ts),
    );
  }

  CampaignProfile withMinionOwner(String minionId, String? ownerSlug, HybridLogicalClock ts) {
    if (ts.physicalTime == 0 || ts.nodeId == 'genesis') {
      throw ArgumentError(
        'CampaignProfile.withMinionOwner requires an authoritative timestamp '
        'with physicalTime > 0 and nodeId != "genesis".',
      );
    }
    if (minionId.isEmpty) {
      throw ArgumentError('minionId cannot be empty');
    }
    if (ownerSlug != null && ownerSlug.isEmpty) {
      throw ArgumentError('ownerSlug cannot be empty');
    }
    return copyWith(
      minionOwners: ownerSlug != null
          ? minionOwners.add(minionId, ownerSlug, ts)
          : minionOwners.remove(minionId, ts),
    );
  }

  CampaignProfile withPartyStatus(
    String characterSlug,
    String statusJson,
    HybridLogicalClock ts,
  ) {
    if (ts.physicalTime == 0 || ts.nodeId == 'genesis') {
      throw ArgumentError(
        'CampaignProfile.withPartyStatus requires an authoritative timestamp '
        'with physicalTime > 0 and nodeId != "genesis".',
      );
    }
    if (characterSlug.isEmpty ||
        characterSlug.length > maxPartyStatusSlugLength) {
      throw ArgumentError.value(
        characterSlug,
        'characterSlug',
        'must be non-empty and at most $maxPartyStatusSlugLength characters',
      );
    }
    if (statusJson.isEmpty || statusJson.length > maxPartyStatusLength) {
      throw ArgumentError.value(
        statusJson,
        'statusJson',
        'must be non-empty and at most $maxPartyStatusLength characters',
      );
    }
    return copyWith(
      partyStatus: partyStatus.add(characterSlug, statusJson, ts),
    );
  }

  CampaignProfile withoutPartyStatus(
    String characterSlug,
    HybridLogicalClock ts,
  ) {
    if (ts.physicalTime == 0 || ts.nodeId == 'genesis') {
      throw ArgumentError(
        'CampaignProfile.withoutPartyStatus requires an authoritative timestamp '
        'with physicalTime > 0 and nodeId != "genesis".',
      );
    }
    if (characterSlug.isEmpty ||
        characterSlug.length > maxPartyStatusSlugLength) {
      throw ArgumentError.value(
        characterSlug,
        'characterSlug',
        'must be non-empty and at most $maxPartyStatusSlugLength characters',
      );
    }
    return copyWith(
      partyStatus: partyStatus.remove(characterSlug, ts),
    );
  }

  String? partyStatusOf(String characterSlug) =>
      partyStatus.items[characterSlug]?.value;

  CampaignProfile withPartyLootItem(
    String lootId,
    String itemJson,
    HybridLogicalClock ts,
  ) {
    if (ts.physicalTime == 0 || ts.nodeId == 'genesis') {
      throw ArgumentError(
        'CampaignProfile.withPartyLootItem requires an authoritative timestamp '
        'with physicalTime > 0 and nodeId != "genesis".',
      );
    }
    if (lootId.isEmpty || lootId.length > maxPartyLootIdLength) {
      throw ArgumentError.value(
        lootId,
        'lootId',
        'must be non-empty and at most $maxPartyLootIdLength characters',
      );
    }
    if (itemJson.isEmpty || itemJson.length > maxPartyLootItemLength) {
      throw ArgumentError.value(
        itemJson,
        'itemJson',
        'must be non-empty and at most $maxPartyLootItemLength characters',
      );
    }
    return copyWith(
      partyLoot: partyLoot.add(lootId, itemJson, ts),
    );
  }

  CampaignProfile withoutPartyLootItem(
    String lootId,
    HybridLogicalClock ts,
  ) {
    if (ts.physicalTime == 0 || ts.nodeId == 'genesis') {
      throw ArgumentError(
        'CampaignProfile.withoutPartyLootItem requires an authoritative timestamp '
        'with physicalTime > 0 and nodeId != "genesis".',
      );
    }
    if (lootId.isEmpty || lootId.length > maxPartyLootIdLength) {
      throw ArgumentError.value(
        lootId,
        'lootId',
        'must be non-empty and at most $maxPartyLootIdLength characters',
      );
    }
    return copyWith(
      partyLoot: partyLoot.remove(lootId, ts),
    );
  }

  String? partyLootItemOf(String lootId) => partyLoot.items[lootId]?.value;

  CampaignProfile withEvent(PartyEvent event) {
    if (event.id.isEmpty || event.id.length > maxPartyEventIdLength) {
      throw ArgumentError.value(
        event.id,
        'id',
        'must be non-empty and at most $maxPartyEventIdLength characters',
      );
    }
    if (event.roomCode.length > maxPartyEventRoomCodeLength) {
      throw ArgumentError.value(
        event.roomCode,
        'roomCode',
        'must be at most $maxPartyEventRoomCodeLength characters',
      );
    }
    if (event.type.length > maxPartyEventTypeLength) {
      throw ArgumentError.value(
        event.type,
        'type',
        'must be at most $maxPartyEventTypeLength characters',
      );
    }
    if (event.playerName.length > maxPartyEventPlayerNameLength) {
      throw ArgumentError.value(
        event.playerName,
        'playerName',
        'must be at most $maxPartyEventPlayerNameLength characters',
      );
    }
    if (event.details.length > maxPartyEventDetailsLength) {
      throw ArgumentError.value(
        event.details,
        'details',
        'must be at most $maxPartyEventDetailsLength characters',
      );
    }
    if (event.entityId != null &&
        event.entityId!.length > maxPartyEventEntityIdLength) {
      throw ArgumentError.value(
        event.entityId,
        'entityId',
        'must be at most $maxPartyEventEntityIdLength characters',
      );
    }
    for (final existing in changeLog) {
      if (existing.id == event.id) {
        if (existing == event) {
          return this;
        }
        throw StateError(
          'Divergent PartyEvent under same event id "${event.id}".',
        );
      }
    }
    return copyWith(
      changeLog: joinChangeLog(changeLog, [event]),
    );
  }

  List<PlacedMapToken> tokensOnMap(String mapSha256Hex) {
    final result = <({PlacedMapToken placed, HybridLogicalClock timestamp})>[];
    for (final reg in mapTokens.items.values) {
      final tok = reg.value;
      if (tok.mapSha256Hex == mapSha256Hex) {
        final cellReg = mapTokenCells.items[tok.id];
        if (cellReg != null) {
          result.add((
            placed: PlacedMapToken(token: tok, cell: cellReg.value),
            timestamp: reg.timestamp,
          ));
        }
      }
    }
    result.sort((a, b) {
      final cmp = a.timestamp.compareTo(b.timestamp);
      if (cmp != 0) return cmp;
      return a.placed.token.id.compareTo(b.placed.token.id);
    });
    return List.unmodifiable(result.map((e) => e.placed));
  }

  MapToken? activeToken(String tokenId) => mapTokens.items[tokenId]?.value;

  MapTokenCell? tokenCell(String tokenId) => mapTokenCells.items[tokenId]?.value;

  String? minionOwner(String minionId) => minionOwners.items[minionId]?.value;

  /// Pure canonical aggregate join of two [CampaignProfile] instances.
  ///
  /// Guarantees idempotence, commutativity, and associativity across all valid states.
  /// Divergent unversioned or incompatible immutable state fails loudly and symmetrically.
  static CampaignProfile join(CampaignProfile a, CampaignProfile b) {
    if (identical(a, b) && a.changeLog.length <= maxChangeLogEvents) return a;
    if (a == b && a.changeLog.length <= maxChangeLogEvents) return a;

    final mergedId = joinImmutableId(
      a.id,
      b.id,
      fieldName: 'CampaignProfile.id',
    );

    if (a.rulesetId != b.rulesetId) {
      throw StateError(
        'Incompatible ruleset edition: "${a.rulesetId}" vs "${b.rulesetId}".',
      );
    }

    final canonicalEdition = a.edition == b.edition
        ? a.edition
        : RulesetIdentifier(a.rulesetId);

    // Name: pure LWW CRDT register merge
    final mergedNameRegister = a.nameRegister.merge(b.nameRegister);

    // Derived metadata timestamps: earliest created, latest played
    final mergedCreatedAt =
        a.createdAt.isBefore(b.createdAt) ? a.createdAt : b.createdAt;
    final mergedLastPlayedAt =
        a.lastPlayedAt.isAfter(b.lastPlayedAt) ? a.lastPlayedAt : b.lastPlayedAt;

    // 1. Notes: pure LWW CRDT register merge
    final mergedNotes = a.notesRegister.merge(b.notesRegister);

    // 1b. Active Map: pure LWW CRDT register merge
    final mergedActiveMapRegister = a.activeMapRegister.merge(b.activeMapRegister);

    // 1c. Map Grid: pure LWW CRDT register merge
    final mergedMapGridRegister = a.mapGridRegister.merge(b.mapGridRegister);

    // 1d. Map Tokens: pure CRDT OR-Set join
    final mergedMapTokens = a.mapTokens.merge(b.mapTokens);

    // 1e. Map Token Cells: pure CRDT OR-Set join
    final mergedMapTokenCells = a.mapTokenCells.merge(b.mapTokenCells);

    // 1f. Minion Owners: pure CRDT OR-Set join
    final mergedMinionOwners = a.minionOwners.merge(b.minionOwners);

    // 1g. Party Status: pure CRDT OR-Set join
    final mergedPartyStatus = a.partyStatus.merge(b.partyStatus);

    // 1h. Party Loot: pure CRDT OR-Set join
    final mergedPartyLoot = a.partyLoot.merge(b.partyLoot);

    // 2. Party Purse: pure PN-counter CvRDT lattice join across denominations
    final mergedPurse = a.partyPurse.merge(b.partyPurse);

    // 2b. Member Purses: pure PN-counter CvRDT lattice join key by key
    final mergedMemberPurses = <String, PartyPurse>{};
    final allMemberKeys = {...a.memberPurses.keys, ...b.memberPurses.keys};
    for (final key in allMemberKeys) {
      final purseA = a.memberPurses[key];
      final purseB = b.memberPurses[key];
      if (purseA != null && purseB != null) {
        mergedMemberPurses[key] = purseA.merge(purseB);
      } else {
        mergedMemberPurses[key] = purseA ?? purseB!;
      }
    }

    // 3. Pinned Rules: pure CRDT OR-Set join
    final mergedPinnedRules = joinPinnedRules(a.pinnedRules, b.pinnedRules);

    // 4. Change Log: pure canonical changelog join
    final mergedEvents = joinChangeLog(a.changeLog, b.changeLog);

    // 5. Party Roster: pure CRDT OR-Set join
    final mergedPartyRoster = joinPartyRosterCrdt(a.partyRoster, b.partyRoster);

    // 6. Nested RoomNodeState: recursive canonical join
    final mergedRoomState = RoomNodeState.join(a.roomState, b.roomState);

    return CampaignProfile.raw(
      id: mergedId,
      nameRegister: mergedNameRegister,
      edition: canonicalEdition,
      createdAt: mergedCreatedAt,
      lastPlayedAt: mergedLastPlayedAt,
      roomState: mergedRoomState,
      partyRoster: mergedPartyRoster,
      pinnedRules: mergedPinnedRules,
      notesRegister: mergedNotes,
      activeMapRegister: mergedActiveMapRegister,
      mapGridRegister: mergedMapGridRegister,
      mapTokens: mergedMapTokens,
      mapTokenCells: mergedMapTokenCells,
      minionOwners: mergedMinionOwners,
      partyStatus: mergedPartyStatus,
      partyLoot: mergedPartyLoot,
      partyPurse: mergedPurse,
      memberPurses: mergedMemberPurses,
      changeLog: mergedEvents,
    );
  }

  /// Convenience instance method delegating to canonical pure [join].
  CampaignProfile merge(CampaignProfile other) => CampaignProfile.join(this, other);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CampaignProfile &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          nameRegister == other.nameRegister &&
          rulesetId == other.rulesetId &&
          createdAt.isAtSameMomentAs(other.createdAt) &&
          lastPlayedAt.isAtSameMomentAs(other.lastPlayedAt) &&
          roomState == other.roomState &&
          partyRoster == other.partyRoster &&
          pinnedRules == other.pinnedRules &&
          notesRegister == other.notesRegister &&
          activeMapRegister == other.activeMapRegister &&
          mapGridRegister == other.mapGridRegister &&
          mapTokens == other.mapTokens &&
          mapTokenCells == other.mapTokenCells &&
          minionOwners == other.minionOwners &&
          partyStatus == other.partyStatus &&
          partyLoot == other.partyLoot &&
          partyPurse == other.partyPurse &&
          _mapPurseEquality.equals(memberPurses, other.memberPurses) &&
          _listEventEquality.equals(changeLog, other.changeLog);

  @override
  int get hashCode => Object.hash(
        id,
        nameRegister,
        rulesetId,
        createdAt.toUtc().millisecondsSinceEpoch,
        lastPlayedAt.toUtc().millisecondsSinceEpoch,
        roomState,
        partyRoster,
        pinnedRules,
        notesRegister,
        activeMapRegister,
        mapGridRegister,
        mapTokens,
        mapTokenCells,
        minionOwners,
        partyStatus,
        partyLoot,
        partyPurse,
        _mapPurseEquality.hash(memberPurses),
        _listEventEquality.hash(changeLog),
      );
}
