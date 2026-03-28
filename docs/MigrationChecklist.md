# SoS2 -> SoS2VR Migration Checklist

Last Updated: 2026-03-27

This checklist tracked the migration from flat-menu SoS2 to VR-native 3D tree runtime. Phases 0-2 are complete. Phase 5 is in progress. Phases 3-4 and 6-7 remain.

## Phase 0: Project Bootstrap - DONE

- [x] Initialize repo structure (`src/`, `scripts/`, `deploy/`, `docs/`)
- [x] Add build file (`xmake.lua`) and baseline README
- [x] Add SKSE plugin metadata (name, version, log path)
- [x] `xmake build` produces DLL

## Phase 1: Bridge and Script Port - DONE

- [x] Port `CustomSkills` Papyrus native registration layer
- [x] Port open-event bridge (`SOS2VR_CustomSkills.OpenCustomSkillMenu` -> `CSFVR_OpenPerkTree`)
- [x] Port tree runtime scripts:
  - `SOS2VR_PerkTreeManager.psc`
  - `SOS2VR_PerkNodeController.psc`
  - `SOS2VR_PerkNode.psc`
  - `SOS2VR_PerkClickProxy.psc`
  - `SOS2VR_OpenTreeEffect.psc`
  - `SubclassesofSkyrimVRMCM.psc`
- [x] Compile Papyrus scripts for VR runtime
- [x] Native function registration confirmed in logs
- [x] `SOS2VR_CustomSkills.OpenCustomSkillMenu("Destiny")` emits `CSFVR_OpenPerkTree`

## Phase 2: Config and Interface Alignment - DONE

- [x] SoS2VR INI with `PluginName`, `MenuName=Destiny`, `DisableTAAWhileTreeOpen`
- [x] SoS2 call string confirmed as `OpenCustomSkillMenu("Destiny")`
- [x] Manager `SkillIdFilter="Destiny"` matches
- [x] INI-driven TAA toggle wired into runtime
- [x] Optional JSON preset loading implemented
- [x] Topology JSON loader implemented
- [x] Runtime snapshot export (`SubclassesofSkyrimVR_State.json`) implemented
- [x] Runtime history export (`SubclassesofSkyrimVR_History.jsonl`) implemented
- [x] Read-only topology-backed SkyUI MCM implemented
- [x] DLL-written MCM status mirror (`SubclassesofSkyrimVRMCM.ini`) implemented
- [x] 7 selection tiers exposed to MCM (`Tier 1 - Destiny` through `Tier 7 - Capstone`)
- [x] VR thumbstick input hook with directional events
- [x] Controller pooling and prewarming
- [x] Safety systems (cell containment, distance, anchor, load-game recovery)

## Phase 3: ESP Authoring Split - TODO

- [ ] Author `SubclassesofSkyrimVR.esp`:
  - Interior cell with entry, spawn, and return markers
  - Controller activator
  - Node, line, and exit visual templates
  - Rank and max globals
  - Tree messages (description, locked, confirm, exit)
  - Manager quest with properties wired
- [ ] Set `SubclassesofSkyrim.esp` as master
- [ ] Tree opens and closes cleanly with both ESPs loaded

## Phase 4: Reset/Refund Sync Hardening - TODO (Critical)

- [ ] Implement reset synchronization:
  - Preferred: SoS2 emits `SOS2_ResetTreeState`, SoS2VR handles rank reset
  - Fallback: SoS2 directly zeros rank globals
- [ ] Post-refund consistency verified (perks, `SoSPerkPoints`, `CSFVR_Node*_Rank`)
- [ ] Reopening tree does not show refunded nodes as purchased

## Phase 5: Runtime Packaging - IN PROGRESS

- [x] Build staged deploy tree (DLL + INI + PEX + topology JSON + MCM)
- [ ] Validate live MO2 deploy/update workflow
- [ ] Validate no duplicate `CustomSkills` provider DLL
- [ ] Document load-order expectations

## Phase 6: QA Matrix - TODO

- [ ] Open tree from SoS2 flow repeatedly
- [ ] Purchase root and child nodes
- [ ] Verify lock/unlock rules across branch paths
- [ ] Perk-point decrements correct
- [ ] Perk grant/remove consistency
- [ ] Refund/reset full sync
- [ ] Safe close (exit node, cell drift, load-game)
- [ ] Save/load reopen persistence

## Phase 7: Release Gate - TODO

- [ ] Contract document reviewed
- [ ] QA report archived
- [ ] Version tag plus changelog

Release blockers:

- [ ] Skill-id mismatch across call, config, and filter
- [ ] Refund does not reset rank globals
- [ ] Tree open/close can strand player
- [ ] Duplicate native provider conflict
