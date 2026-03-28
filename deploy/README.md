# Deploy Layout

This folder contains the staged runtime layout mirroring in-game `Data/` paths. Update it whenever scripts are compiled or the DLL is rebuilt.

## Current Contents

### `Data/Subclasses of Skyrim 2 VR/`

- `BuildManifest.json` - staged parity manifest for QA captures
- `SKSE/Plugins/SubclassesofSkyrimVR.dll` - compiled SKSE plugin
- `SKSE/Plugins/SubclassesofSkyrimVR.ini` - runtime config
- `SKSE/Plugins/SubclassesofSkyrimVR_Tree.json.example` - preset template
- `SKSE/Plugins/SubclassesofSkyrimVR_Topology.json` - canonical logical tree topology used for status projection and MCM labels
- `Scripts/*.pex` - compiled Papyrus scripts
- `Scripts/source/*.psc` - source snapshot for distribution

### `Data/Subclasses of Skyrim 2 VR - MCM/`

- `MCM/Settings/SubclassesofSkyrimVRMCM.ini` - runtime status mirror written by the DLL for the read-only MCM page
- `Scripts/SubclassesofSkyrimVRMCM.pex` - compiled MCM script
- `Scripts/source/SubclassesofSkyrimVRMCM.psc` - MCM source

## Still Needed

- `SubclassesofSkyrimVR.esp` (not yet authored)

## Notes

- INI `MenuName` must match `SOS2VR_CustomSkills.OpenCustomSkillMenu("Destiny")` exactly.
- `DisableTAAWhileTreeOpen` is runtime-configurable via INI.
- The topology JSON is the authoritative source for selection tiers, display names, and node descriptions used by the MCM.
- The staged package does not ship a live `_Tree.json`; copy `_Tree.json.example` to `_Tree.json` only when a preset override is intentionally being tested.
- The staged MCM is a scripted SkyUI page and does not use MCM Helper dropdown config assets.
- `SubclassesofSkyrimVRMCM.ini` is a runtime status mirror only; it is not authoritative input for tree state.
- Runtime-generated outputs such as `SubclassesofSkyrimVR_State.json`, `SubclassesofSkyrimVR_History.jsonl`, and `SubclassesofSkyrimVR.log` are not staged here; they are produced by the game at runtime.
- If runtime and MCM assets are split into separate MO2 mods, deploy updates to both halves together so the DLL, topology JSON, and MCM script stay in sync.
- Every QA archive should include `BuildManifest.json` together with logs and runtime exports so the tested asset set is traceable.
