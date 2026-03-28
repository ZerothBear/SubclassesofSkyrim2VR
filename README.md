# Subclasses of Skyrim 2 VR

SKSE plugin and Papyrus runtime for Subclasses of Skyrim 2 (SoS2) in Skyrim VR. It provides a 3D perk tree environment with VR-native input, replacing the flat StatsMenu approach that was incompatible with VR.

**Version:** 0.1.0  
**Status:** Core runtime functional. DLL load, tree open/close, node spawning, navigation, purchase flow, topology-backed status export, and the read-only SkyUI MCM are implemented. ESP authoring and reset/refund synchronization remain TODO.

## Architecture

SoS2VR sits between SoS2 (gameplay/progression authority) and the player:

- SoS2 owns perk points, level-up awards, and refund economy.
- SoS2VR owns the 3D tree scene, VR input, node visualization, purchase flow, and topology-backed status projection.
- Entry point: SoS2 calls `SOS2VR_CustomSkills.OpenCustomSkillMenu("Destiny")`, which emits the `CSFVR_OpenPerkTree` SKSE event.
- MCM is informational only. It mirrors the current tree state and topology metadata; it does not drive perk purchases.

### C++ Plugin (`SubclassesofSkyrimVR.dll`)

- Papyrus native bridge for tree session, node state, navigation, config, topology, and status queries
- VR left-thumbstick input hook (deadzone, repeat timing) emitting `CSFVR_Thumb*` events
- INI config loading (`MenuName`, TAA toggle)
- Optional user-created tree preset loading for rank/point overrides
- Topology JSON loading for canonical tier metadata, labels, descriptions, and MCM/status mapping
- Runtime snapshot export to `Data/SKSE/Plugins/SubclassesofSkyrimVR_State.json`
- Runtime history export to `Data/SKSE/Plugins/SubclassesofSkyrimVR_History.jsonl`
- MCM status mirror export to `Data/MCM/Settings/SubclassesofSkyrimVRMCM.ini`
- Tree session management with node unlock rules (root/all-parents/any-parent)

### Papyrus Scripts

| Script | Purpose |
|--------|---------|
| `SOS2VR_CustomSkills.psc` | Native function declarations (API bridge) |
| `SOS2VR_PerkTreeManager.psc` | Tree lifecycle, open/close, teleport, safety checks, controller pooling |
| `SOS2VR_PerkNodeController.psc` | Node/edge spawning, focus, purchase, visual state, navigation |
| `SOS2VR_PerkNode.psc` | Per-node runtime logic |
| `SOS2VR_PerkClickProxy.psc` | VR activation proxy for node interaction |
| `SOS2VR_OpenTreeEffect.psc` | Magic effect trigger for tree open |
| `dar_sostreescript.psc` | Legacy SoS2 entry-effect compatibility override preserving prompt/reset flow |
| `SubclassesofSkyrimVRMCM.psc` | Read-only SkyUI MCM showing current topology-backed tree status |

## Project Layout

```text
src/                  C++ SKSE plugin source
  Config/             INI, optional preset JSON, and topology loading
  Papyrus/            Native function registration and implementation
  Hooks/              VR input processing
  SKSEPlugin/         Plugin entry point
include/              Plugin headers (version metadata)
scripts/              Papyrus source (.psc)
  _compiler_stubs/    Minimal stubs for vanilla/SKSE types
deploy/               Staged runtime layout (DLL, PEX, INI, MCM, JSON)
docs/                 Integration contract, migration history, dev notes
```

## Building

### C++ Plugin

Requires `commonlibsse-ng` (searched at `lib/commonlibsse-ng` or sibling project paths).

```powershell
xmake build
```

### Papyrus Scripts

See [docs/DevNotes.md](docs/DevNotes.md) for compiler paths, import order, and known caveats.

## Runtime Configuration

**INI** - `Data/SKSE/Plugins/SubclassesofSkyrimVR.ini`

```ini
[SkillMenu]
PluginName=SubclassesofSkyrimVR.esp
MenuName=Destiny

[Tree]
DisableTAAWhileTreeOpen=true
```

String identity contract:

- SoS2 call id: `OpenCustomSkillMenu("Destiny")` via `SOS2VR_CustomSkills`
- INI `MenuName`
- Manager `SkillIdFilter`

All three must match exactly.

Runtime files:

- Optional preset JSON (opt-in, not shipped by default): `Data/SKSE/Plugins/SubclassesofSkyrimVR_Tree.json`
- Preset template: `Data/SKSE/Plugins/SubclassesofSkyrimVR_Tree.json.example`
- Canonical topology JSON: `Data/SKSE/Plugins/SubclassesofSkyrimVR_Topology.json`
- Runtime state snapshot: `Data/SKSE/Plugins/SubclassesofSkyrimVR_State.json`
- Runtime history log: `Data/SKSE/Plugins/SubclassesofSkyrimVR_History.jsonl`
- Read-only MCM status mirror: `Data/MCM/Settings/SubclassesofSkyrimVRMCM.ini`
- Native plugin log: `Documents/My Games/Skyrim VR/SKSE/SubclassesofSkyrimVR.log`
- Staged build manifest: `Data/Subclasses of Skyrim 2 VR/BuildManifest.json`

The topology JSON is the authoritative logical tree structure for selection tiers, labels, descriptions, and path metadata. The staged package ships the topology plus `_Tree.json.example`; a live `_Tree.json` is opt-in and should only be created by copying the example when a preset override is actually wanted.

## Staged Manifest

Generate `deploy/Data/Subclasses of Skyrim 2 VR/BuildManifest.json` with:

```powershell
powershell -ExecutionPolicy Bypass -File .\tools\Generate-BuildManifest.ps1
```

Each QA archive should include that manifest alongside the DLL log, state export, history export, and Papyrus logs so the tested asset set is unambiguous.

## Implemented Features

- Plugin load, INI, preset, and topology config parsing
- `SOS2VR_CustomSkills.OpenCustomSkillMenu("Destiny")` to `CSFVR_OpenPerkTree` event bridge
- Tree open/close lifecycle with player teleport to interior cell
- Safety systems: cell containment, distance limits, anchor enforcement, load-game recovery
- Controller pooling and prewarming
- TAA disable/restore during tree session
- VR thumbstick navigation with directional events, deadzone, and repeat
- Click proxy activation for VR hand interaction
- Node state resolution (locked, unlocked, purchased) with root/all-parents/any-parent unlock rules
- Neighbor-based directional navigation
- Array-format tree layout for arbitrary node counts and branching
- Topology-backed runtime snapshot export and MCM mirror generation
- Read-only SkyUI MCM showing the current 7 selection tiers across the 52-node topology (`Tier 1 - Destiny` through `Tier 7 - Capstone`)
- Staged package manifest with hashes for the shipped DLL, topology, and Papyrus source snapshots

## Remaining Work

- `SubclassesofSkyrimVR.esp` authoring (interior cell, markers, templates, globals, quest)
- Reset/refund synchronization with SoS2
- Full QA pass (purchase flow, refund consistency, save/load persistence)
- Duplicate native-provider validation in the live MO2 stack

## History

- **Feb 2026** - Project created. Scaffolded repo, build system, and initial C++ plugin.
- **Feb-Mar 2026** - Ported Papyrus scripts, implemented native bridge, VR input hook, tree manager lifecycle, controller pooling, and optional preset/config loading.
- **Mar 2026** - Added topology-backed status export, read-only SkyUI MCM, runtime state/history mirrors, and the 7-tier selection model with `Tier 1 - Destiny`.
