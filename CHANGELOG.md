# Changelog

One line per slice, newest first. Each line: date, slice name, what changed for a user or a developer.
Work before Map slice 1.1 (hardening passes 0 to 12) is in the git history.

## 2026-12-26
- Network slice 8: Step 1 verify zero net7 mutation branches, update shared scripts/check_dependencies.py and scripts/test_check_dependencies.sh (DC1-DC87) to report new transitive packages with current: null clearly, update target CI Dart SDK (3.14.4) and dart-lang/setup-dart (v1.9.0) for the 14-day dependency look-ahead, and advance the fixture commit check baseline to the Network slice 8 start head (--slice net8) (Fixes 1.1, 1.2, 1.4, 1.5).

## 2026-12-15
- Network slice 7: Step 1 verify zero rfix2 mutation branches, update target CI Dart SDK from 3.14.2 to 3.14.3 for the 14-day dependency look-ahead, and advance the fixture commit check baseline to the Network slice 7 start head (--slice net7) (Fixes 1.1-1.3).

## 2026-12-10
- Review fix slice 2: Step 1 verify zero rfix1 mutation branches, confirm 14-day dependency look-ahead passes after local pub upgrade (http_parser 4.1.3), and advance the fixture commit check baseline to the Review fix slice 2 start head (--slice rfix2) (Fixes 1.1-1.3).
- Review fix slice 1: Step 3 add the two newly removed non-SRD terms to compliance/srd_denylist.txt (Fix 3.6).
- Review fix slice 1: Step 2 verify zero net6 mutation branches, confirm 14-day dependency look-ahead passes, advance the fixture commit check baseline to the Review fix slice 1 start head (--slice rfix1), and enforce the strict gate OK-line check in CI (Fixes 2.1-2.4).
- Network slice 6: Step 2 verify zero net5 mutation branches, confirm 14-day dependency look-ahead passes, and advance the fixture commit check baseline to the Network slice 6 start head (--slice net6) (Fixes 2.1-2.3).

## 2026-12-09
- Network slice 5: Step 1 retire 2 net4 mutation branches (net4-k1, net4-k2), update dev_dependency test floor to ^1.34.0 for the 14-day dependency look-ahead, and advance the fixture commit check baseline to the Network slice 5 start head (--slice net5) (Fixes 1.1-1.3).

## 2026-12-07
- Network slice 4: Step 3 add partyLoot CrdtOrSet<String> field, withPartyLootItem/withoutPartyLootItem/partyLootItemOf helpers, loot and event field limits, bounded joinChangeLog and withEvent (newest 200 events), and partyLoot HLC extraction to CampaignProfile (Fix 3.1).
- Network slice 4: Step 1 retire 1 net3 mutation branch (net3-p1), confirm 14-day dependency look-ahead passes, and advance the fixture commit check baseline to the Network slice 4 start head (--slice net4) (Fixes 1.1-1.3).

## 2026-12-06
- Network slice 3: Step 3 add partyStatus CrdtOrSet<String> field, withPartyStatus/withoutPartyStatus/partyStatusOf helpers, maxPartyStatusSlugLength (128) and maxPartyStatusLength (262144) constants, and HLC extraction to CampaignProfile (Fix 3.1).
- Network slice 3: Step 1 verify zero net2 mutation branches, update target CI Dart SDK from 3.14.0 to 3.14.2 for the 14-day dependency look-ahead, and advance the fixture commit check baseline to the Network slice 3 start head (--slice net3) (Fixes 1.1-1.3).

## 2026-12-04
- Network slice 2: Step 5 add DiceRollHistorySyncMessage and IRoomSyncPayloadPort.serializeDiceRollHistory (Fix 5.1).
- Network slice 2: Step 2 require --slice and single-use allowlist rows in check_fixture_commits.py (FC1-FC17), update fixture_change_allowlist.tsv header, and advance CI baseline to Network slice 2 start head (Fixes 2.1-2.3).
- Network slice 2: Step 1 verify zero net1 mutation branches and confirm 14-day dependency look-ahead passes after local pub upgrade (shelf_packages_handler 3.0.3, shelf_static 1.2.1) (Fixes 1.1, 1.2).

## 2026-12-03
- Network slice 1: Step 2 add scripts/check_fixture_commits.py, FC1-FC12 self-tests, fixture_change_allowlist.tsv, and CI verification (Fix 2.1).
- Network slice 1: Step 1 verify zero cs20 mutation branches and confirm 14-day dependency look-ahead passes (Fixes 1.1, 1.2).

## 2026-12-01
- Cleanup slice 20: Retire cs19 mutation branch (cs19-d1) and confirm 14-day dependency look-ahead passes (cli_util 0.6.2 verified) (Fixes 1.1, 1.3).

## 2026-11-27
- Cleanup slice 19: Add rule D7 (every declared dependency must be used) to check_dependencies.py with DC77-DC85 self-tests (Step 5, Fix 5.4).
- Cleanup slice 19: Verify zero cs18 mutation branches and confirm 14-day dependency look-ahead passes (Fixes 1.1, 1.3).
- Cleanup slice 18: Verify zero cs17 mutation branches and confirm 14-day dependency look-ahead passes (Fixes 1.1, 1.5).

## 2026-11-26
- Cleanup slice 17: Verify zero cs16 mutation branches and confirm 14-day dependency look-ahead passes (Fixes 1.1, 1.4).

## 2026-11-25
- Cleanup slice 16: Retire cs15 mutation branch and run 14-day dependency look-ahead (upgraded local coverage to 1.16.2) (Fixes 1.1, 1.5).

## 2026-11-23
- Cleanup slice 15: Retire cs14 mutation branches and add coverage floor barrel self-test cases 21-24 covering mixed export/code files, library/comment barrels, and removed barrel rows (Fixes 1.1, 1.2).

## 2026-11-19
- Cleanup slice 14: Add canonical sorted Set encoding to CrdtLwwRegister._encodeCanonical with 360-seed laws, split session_graph_models.dart into five files under lib/models/session_graph/ with updated coverage floors, and add a 1500-line big-file bar with an empty allowlist (Fixes 7.1-7.3).
- Cleanup slice 14: Make parse_semver fail closed on malformed or short version strings in check_dependencies.py and add DC75-DC76 self-tests (Fix 4.2).
- Cleanup slice 14: Retire cs13 mutation branches, allow renamed-test reasons in check_srd_terms.py, and enforce append-only history on test/removed_test_names.txt in check_test_names.py (Fixes 1.1-1.3).

## 2026-11-18
- Cleanup slice 13: Remove D&D fields and dynamic progression from TabletopCharacter, parameterize IRulesetModule<C extends TabletopCharacter>, rename spell_monster_equipment.dart to generic_item.dart and calculateD20Penalty to calculateRollPenalty, delete unused DprSimulator, and add identifier/string ruleset word bar (Fixes 8.1, 8.2, 8.4).
- Cleanup slice 13: Rename core Character/CharacterResourcePool/InventoryItemInstance/EntityType to TabletopCharacter/TabletopResourcePool/TabletopItemInstance/TabletopEntityType and delete unused StartingEquipmentItemRequest (Fix 7.1).
- Cleanup slice 13: Enforce full schema paths on need_child/opt_child, OSV range events, and npm audit entries in check_dependencies.py; upgrade check_coverage_floor.py to full git history with fetch-depth: 0 and 0.5 max floor lag (Fixes 5.1-5.3).
- Cleanup slice 13: Expand shared SRD compliance denylist and tighten check_srd_terms.py to scan test/removed_test_names.txt except rows with the slice 13 SRD removal reason (Fix 1.3).

## 2026-11-17
- Cleanup slice 12: Add monotonic per-file coverage floor script check_coverage_floor.py, coverage_floors.tsv, and CI enforcement (Fix 6.2).

## 2026-11-13
- Cleanup slice 11: Add shared SRD compliance denylist and scanner check_srd_terms.py with self-tests (Fix 5.1).
- Cleanup slice 11: Enforce fail-closed input validation by schema table in check_dependencies.py (Fix 3.1) and generate dynamic table-driven damage and valid tests in test_check_dependencies.sh (Fix 3.2).
- Cleanup slice 11: Retire bs2 mutation branches, and teach check_test_names to refuse live and invented test names in test/removed_test_names.txt.
- Cleanup slice 11: Update dart-lang/setup-dart workflow action pins to v1.8.2 (2286a0c042b44434fe26d292bbce8d34f7ec662b).

## 2026-11-12
- Bonus slice 2: Move environment SDK to ^3.14.0 and workflows setup-dart to 3.14.0, and update DC36 in test_check_dependencies.sh to dynamically read repo target SDK.

## 2026-11-11
- Bonus slice 1.1: Enforce mutation branch commit rules (single commit, Signed-off-by trailer, and MUTATION subject format with matching id), validate remote branch subjects and active branch limit in check_mutation_branches.sh, support dated exact-SHA exceptions in mutation_subject_exceptions.tsv, and add MB1-MB17 and RM1-RM20 self-tests.
- Bonus slice 1.1: Add npm override declaration rule N4, per-advisory vulnerability checking with GHSA verification rule N2, and add DC60-DC69 self-tests.
- Bonus slice 1.1: Calculate wait counts from first newer release date, enforce declared floor currency (rule D6), tighten direct dependency floors, refine D4 exception reasons, and add DC50-DC59 self-tests.
- Bonus slice 1.1: Enforce fail-closed validation for missing or unreadable inputs, validate pub and npm JSON shapes, fail on npm audit/outdated error objects, and add DC42-DC49 self-tests.
- Bonus slice 1.1: Fix workflow parsing in check_dependencies to follow jobs layout, check exact min-sdk job id, require single min-sdk job with single setup-dart step in pure Dart packages, print setup-dart summary, and add DC36-DC41 self-tests.

## 2026-11-10
- Bonus slice 1: Bring dependencies, Dart SDK, and CI actions up to date, and wire dependency currency checks in CI.

## 2026-11-05
- Cleanup slice 10: Retire cs9 mutation branch.
- Cleanup slice 9: Retire script pushes archive tags atomically with leased branch deletions.

## 2026-11-04
- Cleanup slice 8: Enforce single root analysis_options.yaml in check_strict_analysis.sh.

## 2026-11-03
- Cleanup slice 6: Ratchet sees renamed and moved test files with --no-renames and self-tests TN9-TN11.

## 2026-10-28
- Cleanup slice 5: Test-name ratchet script, self-test suite, and CI workflow integration.

## 2026-10-27
- Cleanup slice 4.1: Enable strict-casts, strict-raw-types, and strict-inference with canary verification script and map-flavour round-trip law.

## 2026-10-26
- Cleanup slice 3: Automated mutation branch retirement script, self-test suite, CI workflow integration, and mutation archive folder.
- Mutation slice-id prefixes: ms111 = Map slice 1.1.1, ms12 = 1.2, ms121 = 1.2.1, ms13 = 1.3, ms14 = 1.4, ms141 = 1.4.1, ms15 = 1.5, ms16 = 1.6, cs1 = Cleanup slice 1, cs2 = Cleanup slice 2, cs3 = Cleanup slice 3, cs41 = Cleanup slice 4.1.
- Cleanup slice 2: Relative documentation link fixes and markdown link compliance test.
- Cleanup slice 1: Mutation branch CI check script, self-test, workflow integration, and repository hygiene rules.
- Map slice 1.6: PT2 branch clock interleaving and coverage counts.

## 2026-10-25
- Map slice 1.5: Token types, owner link, and profile fields.
- Map slice 1.4.1: Fix core CI dart2js allowlist and CampaignProfile hashCode.
- Map slice 1.4: MapGrid value object and campaign profile grid register.

## 2026-10-24
- Map slice 1.2: Close allowlist gap for test platform selectors.
- Map slice 1.1.1: Map references must load in the browser.
- Map slice 1.1: Active map reference in the campaign.
