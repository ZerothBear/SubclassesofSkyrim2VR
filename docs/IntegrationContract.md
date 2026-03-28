# Subclasses of Skyrim 2 VR Integration Contract

Last Updated: 2026-03-27  
Status: Draft v3 - Sections 1-4 and 6-10 implemented. Section 5 (Reset/Refund) remains TODO.

## 1. Goal

Define a stable boundary between:

- `SubclassesofSkyrim.esp` (SoS2 gameplay/progression ownership)
- `SubclassesofSkyrimVR.esp` plus VR bridge DLL and Papyrus (SoS2VR tree environment ownership)

This contract keeps SoS2 as the progression authority while SoS2VR owns the 3D tree runtime and its read-only status projection.

## 2. Runtime Package Contract

Required runtime units:

- `SubclassesofSkyrim.esp`
- `SubclassesofSkyrimVR.esp` (must load after `SubclassesofSkyrim.esp`)
- SoS2VR SKSE DLL (Papyrus native provider for script name `SOS2VR_CustomSkills`)
- SoS2VR Papyrus scripts (`SOS2VR_CustomSkills`, `SOS2VR_PerkTreeManager`, `SOS2VR_PerkNodeController`, `SOS2VR_PerkNode`, and dependencies)
- SoS2VR INI (`Data/SKSE/Plugins/<SoS2VRPlugin>.ini`)
- SoS2VR topology JSON (`Data/SKSE/Plugins/SubclassesofSkyrimVR_Topology.json`)

Optional runtime units:

- preset JSON (`Data/SKSE/Plugins/SubclassesofSkyrimVR_Tree.json`) created by copying the shipped example only when a preset override is intended
- read-only SkyUI MCM package

Staged QA parity artifact:

- `Data/Subclasses of Skyrim 2 VR/BuildManifest.json` should be captured with every QA archive so the tested DLL, topology, and Papyrus source hashes are recorded.

## 3. Ownership Contract

### 3.1 SoS2 Owns

- Perk point economy:
  - award cadence (`SoSPerkPoints`, `SoSPerkPointsEarned`, `SoSMaxPerkPoints`)
  - refund cost calculation and gold removal
- Open entry UX:
  - `dar_sostreescript` prompt flow and open call
  - current VR package may override only the open-call target so it routes into `SOS2VR_CustomSkills` without changing SoS2 reset behavior
- Class gameplay systems (spells, effects, perk list authority used by SoS2 reset logic)

### 3.2 SoS2VR Owns

- Interior-cell tree scene and lifecycle (open, close, teleport in and out, safety close)
- 3D node and edge visualization
- Focus/navigation and VR input routing
- Node lock/unlock and purchase eligibility rules
- Tree-side messages (node description, locked, confirm, exit)
- Topology-backed state projection for logs, status exports, and MCM display

### 3.3 Shared State Boundary

- Shared perk-point global: `SoSPerkPoints` (source of truth for available points)
- SoS2VR node progression globals: `CSFVR_Node*_Rank`, `CSFVR_Node*_MaxRank` (or array equivalents)

### 3.4 Topology and MCM Boundary

- `SubclassesofSkyrimVR_Topology.json` is the canonical logical definition for selection tiers, labels, descriptions, and path metadata used by the status layer.
- `SubclassesofSkyrimVR_Tree.json` is optional and only acts as a preset override source for node ranks and perk points. The default staged package ships `SubclassesofSkyrimVR_Tree.json.example`, not a live `_Tree.json`.
- The SkyUI MCM is read-only. It mirrors runtime state and topology metadata; it does not submit perk purchases or drive progression.
- `Data/MCM/Settings/SubclassesofSkyrimVRMCM.ini` is a runtime status mirror written by the DLL. It is not authoritative input.

## 4. Open Tree Interface Contract

### 4.1 Papyrus Call (SoS2 -> SoS2VR)

- Call site (SoS2): `SOS2VR_CustomSkills.OpenCustomSkillMenu("Destiny")`
- Script name for native registration: `SOS2VR_CustomSkills`
- Parameter contract: skill id string must exactly match configured menu/filter id

### 4.2 DLL Bridge Behavior

On `OpenCustomSkillMenu(asSkillId)`:

1. Validate menu id exists in SoS2VR config.
2. Emit SKSE mod callback event:
   - Event name: `CSFVR_OpenPerkTree`
   - `strArg`: `asSkillId`

### 4.3 Tree Manager Listener Contract

- `SOS2VR_PerkTreeManager` must register for `CSFVR_OpenPerkTree`.
- `SkillIdFilter` must match `MenuName` and SoS2 open-call id (`Destiny` for v1).

## 5. Reset/Refund Synchronization Contract (Critical)

When SoS2 performs a refund/reset, it MUST also reset SoS2VR node rank state.

Accepted implementation patterns:

- Preferred: SoS2 sends mod event `SOS2_ResetTreeState` with skill id; SoS2VR manager/controller zeroes node rank globals and refreshes.
- Fallback: SoS2 directly writes SoS2VR rank globals to `0`.

Mandatory post-condition:

- Player perks, node rank globals, and `SoSPerkPoints` are consistent after refund.
- Reopening tree must not re-grant refunded perks from stale node rank globals.

## 6. Record Placement / Dependency Contract

- `SubclassesofSkyrimVR.esp` must reference `SubclassesofSkyrim.esp` as master.
- Environment records (interior cell, markers, node templates, controller activators, tree manager quest properties that point to VR forms) belong in `SubclassesofSkyrimVR.esp`.
- SoS2 spell/effect entry can remain in `SubclassesofSkyrim.esp`.

Note: putting the tree manager quest in base SoS2 is only valid if it does not require reverse references into `SubclassesofSkyrimVR.esp`. In practice, tree manager quest plus environment records should live in `SubclassesofSkyrimVR.esp`.

## 7. Configuration Contract

SoS2VR INI must define:

```ini
[SkillMenu]
PluginName=SubclassesofSkyrimVR.esp
MenuName=Destiny

[Tree]
DisableTAAWhileTreeOpen=true
```

String equality contract:

- SoS2 call id (`SOS2VR_CustomSkills.OpenCustomSkillMenu("Destiny")`)
- SoS2VR `MenuName`
- SoS2VR `SkillIdFilter`

All three must match exactly.

TAA toggle contract:

- `DisableTAAWhileTreeOpen` is primarily INI-driven (`[Tree]` section).
- Runtime default when key is missing: `true`.
- If a script property override is retained for debug, INI remains authoritative in release builds.

Topology contract:

- Selection tiers are defined by topology, not by MCM config assets.
- Current topology model exposes 7 selection tiers:
  - `Tier 1 - Destiny`
  - `Tier 2 - Foundation`
  - `Tier 3 - Archetype`
  - `Tier 4 - Passive`
  - `Tier 5 - Class`
  - `Tier 6 - Specialization`
  - `Tier 7 - Capstone`

## 8. Script Property Inventory

This section lists authoring-time properties that must be wired in CK/xEdit for the integration path.

### 8.1 SoS2 Scripts

#### `dar_sostreescript`

Open-call note:
- The active effect may remain attached to `dar_sostreescript`. In the VR-aligned version of this script, the open branch should call `SOS2VR_CustomSkills.OpenCustomSkillMenu("Destiny")`.

| Property | Type | Required | Notes |
|---|---|---:|---|
| `SoSPerkPoints` | `GlobalVariable` | Yes | Shared perk point pool used by SoS2 and SoS2VR. |
| `SoSPerkPointsEarned` | `GlobalVariable` | Yes | Tracks earned point threshold progress. |
| `SoSMaxPerkPoints` | `GlobalVariable` | Yes | Cap for earned points. |
| `PerkArray` | `FormList` | Yes | Perks iterated for refund/reset logic. |
| `mDestiny` | `Message` | Yes | Open/reset prompt. |
| `mYesNo` | `Message` | Yes | Confirm prompt for reset purchase. |
| `Gold` | `MiscObject` | Yes | Currency form consumed for reset. |
| `GoldRequirement` | `Int` | Yes | Base reset cost multiplier input. |

#### `dar_soslevelupscript`

| Property | Type | Required | Notes |
|---|---|---:|---|
| `SoSPerkPoints` | `GlobalVariable` | Yes | Shared perk point pool. |
| `SoSPerkPointsEarned` | `GlobalVariable` | Yes | Level-step progression tracker. |
| `SoSMaxPerkPoints` | `GlobalVariable` | Yes | Max progression cap. |
| `SoSControllerQuest` | `Quest` | Yes | Current script expects stop on completion. |

### 8.2 SoS2VR Scripts

#### `SOS2VR_PerkTreeManager` (authoring properties)

| Property | Type | Required | Notes |
|---|---|---:|---|
| `SkillIdFilter` | `String` | Yes | Must match `Destiny` for v1. |
| `FilterBySkillId` | `Bool` | Yes | Keep `true` unless intentionally multi-skill. |
| `TreeEntryMarker` | `ObjectReference` | Yes | Teleport destination in tree cell. |
| `TreeSpawnMarker` | `ObjectReference` | Yes | Controller spawn anchor. |
| `NodeControllerActivator` | `Activator` | Yes | Activator carrying `SOS2VR_PerkNodeController`. |
| `ReturnMarkerBase` | `Form` | Yes | Usually `XMarkerHeading`. |
| `InvalidSkillMessage` | `Message` | Optional | Shown when id is filtered out. |
| `OpenFailedMessage` | `Message` | Optional | Shown when open fails due to missing refs. |
| `TreeAlreadyOpenMessage` | `Message` | Optional | Optional UX for reopen while active. |
| `CloseOnDistance` | `Bool` | Yes | Safety behavior control. |
| `MaxDistanceFromEntry` | `Float` | Yes | Safety threshold. |
| `CloseOnCellChange` | `Bool` | Yes | Safety behavior control. |
| `SafetyUpdateInterval` | `Float` | Yes | Safety polling interval. |
| `AnchorPlayerToEntry` | `Bool` | Yes | Keep player in scene anchor envelope. |
| `MaxAnchorDistance` | `Float` | Yes | Anchor threshold. |
| `UseSetDontMoveLock` | `Bool` | Optional | Legacy/inactive property retained for save compatibility. Current runtime always uses direct `SetDontMove()` calls. |
| `DisableTAAWhileTreeOpen` | `Bool` | Optional | Optional debug override only; release behavior should come from INI `[Tree]/DisableTAAWhileTreeOpen`. |

#### `SOS2VR_PerkNodeController` (authoring properties)

Minimum required for baseline 3-node layout (`UseArrayFormat=false`):

| Property Group | Required Properties |
|---|---|
| Layout refs | `Node0PositionRef`, `Node1PositionRef`, `Node2PositionRef`, `Line0PositionRef`, `Line1PositionRef`, `ExitPositionRef` |
| Visual templates | `NodeLockedTemplate`, `NodeAvailableTemplate`, `NodePurchasedTemplate`, `LineLockedTemplate`, `ExitTemplate` |
| Progression globals | `PerkPointsGlobal`, `Node0RankGlobal`, `Node0MaxRankGlobal`, `Node1RankGlobal`, `Node1MaxRankGlobal`, `Node2RankGlobal`, `Node2MaxRankGlobal` |
| Messages | `Node0DescriptionMessage`, `Node1DescriptionMessage`, `Node2DescriptionMessage`, `LockedMessage`, `ExitMessage` |
| Perks | `Node0Perk`, `Node1Perk`, `Node2Perk` |

Required for array/branch layout (`UseArrayFormat=true`):

| Property Group | Required Properties |
|---|---|
| Node arrays | `NodeCount`, `NodePositionRefs`, `NodeRankGlobals`, `NodeMaxRanks`, `NodeDescriptionMessages` |
| Edge arrays | `EdgeCount`, `EdgeFromNode`, `EdgeToNode`, `EdgeLinePositionRefs` |
| Unlock rules | `NodeUnlockRules` (if omitted, defaults apply but explicit data is recommended) |
| Navigation arrays | `NodeNavUp`, `NodeNavDown`, `NodeNavLeft`, `NodeNavRight`, `ExitNeighborUp`, `ExitNeighborDown`, `ExitNeighborLeft`, `ExitNeighborRight` (required when `UseNeighborNavigation=true`) |

Optional authoring features:

| Feature | Properties |
|---|---|
| World node labels | `EnableWorldNodeLabels`, `NodeLabelPositionRefs`, `NodeLabelTemplates`, `NodeDisplayNames` |
| World perk-point display | `EnableWorldPerkPointsDisplay`, `PerkPointsDisplayPositionRef`, `PerkPointsDisplayTemplates`, `ClampPerkPointsTemplateIndex` |
| Click proxies | `UseClickProxies`, `NodeClickProxyTemplate`, `ExitClickProxyTemplate`, `ClickProxyScaleMultiplier` |
| Focus UX tuning | `ShowFocusStatusNotification`, `ShowPerkPointsInFocusStatus`, `FocusShader`, `FocusScaleMultiplier`, `NavDebounceSeconds` |

Legacy/inactive properties retained on scripts for save safety:

- `UseSetDontMoveLock`
- `LineUnlockedTemplate`
- `SkillDescriptionMessage`
- `ConfirmUnlockMessage`

#### `SOS2VR_PerkNode`

No CK/xEdit wiring is required directly for integration. Runtime properties are assigned by `SOS2VR_PerkNodeController` when node refs are spawned.

## 9. Logging and Diagnostics Contract

Primary success markers:

- Native log (`Documents/My Games/Skyrim VR/SKSE/SubclassesofSkyrimVR.log`): open call accepted and `CSFVR_OpenPerkTree` emitted
- Papyrus log:
  - `OnCSFVROpenPerkTree received`
  - tree open/initialize completed
  - node purchase and focus events
- Runtime state export: `Data/SKSE/Plugins/SubclassesofSkyrimVR_State.json`
- Runtime history export: `Data/SKSE/Plugins/SubclassesofSkyrimVR_History.jsonl`
- Runtime MCM mirror: `Data/MCM/Settings/SubclassesofSkyrimVRMCM.ini`
- Staged build manifest: `Data/Subclasses of Skyrim 2 VR/BuildManifest.json`

QA archive requirement:

- Archive the build manifest together with logs, state export, and history export.
- Verify the live MO2 stack does not contain a second native provider registering `CustomSkills`.

Primary failure markers:

- No menu registered for skill id
- Skill id filtered out
- Tree marker/controller property missing
- Refund completed but node ranks not reset

## 10. Scope Policy

- This contract defines only the current SoS2 plus SoS2VR implementation path.
- Any alternate implementation paths are intentionally out of scope for this document.
