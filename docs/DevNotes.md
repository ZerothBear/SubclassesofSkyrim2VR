# Developer Notes

## Papyrus Compile Notes (Skyrim VR)

These notes capture the known-good compile setup for this repo so it does not need to be rediscovered.

### Tooling Paths

- Compiler: `C:\Gaming\Utilities\Creation Kit\Papyrus Compiler\PapyrusCompiler.exe`
- Flags: `C:\Gaming\Lorerim VR\mods\Project New Reign - Nemesis Unlimited Behavior Engine\scripts\source\TESV_Papyrus_Flags.flg`
- Vanilla CK source import: `D:\Dev\Skyrim\Temp\CK_Scripts_Source`
- SKSEVR source import: `C:\Gaming\Lorerim VR\mods\[NoDelete] Skyrim Script Extender for VR (SKSEVR)\Scripts\Source`
- Project imports:
  - `D:\Dev\Skyrim\Projects\Subclasses of Skyrim 2 VR\scripts`
  - `D:\Dev\Skyrim\Projects\Subclasses of Skyrim 2 VR\scripts\_compiler_stubs`

### Compile Command Pattern

Run from:

- `D:\Dev\Skyrim\Projects\Subclasses of Skyrim 2 VR\scripts`

Command template:

```powershell
& "C:\Gaming\Utilities\Creation Kit\Papyrus Compiler\PapyrusCompiler.exe" "<ScriptName>.psc" `
  "-f=C:\Gaming\Lorerim VR\mods\Project New Reign - Nemesis Unlimited Behavior Engine\scripts\source\TESV_Papyrus_Flags.flg" `
  "-i=D:\Dev\Skyrim\Projects\Subclasses of Skyrim 2 VR\scripts;D:\Dev\Skyrim\Projects\Subclasses of Skyrim 2 VR\scripts\_compiler_stubs;D:\Dev\Skyrim\Temp\CK_Scripts_Source;C:\Gaming\Lorerim VR\mods\[NoDelete] Skyrim Script Extender for VR (SKSEVR)\Scripts\Source" `
  "-o=<staged output folder>"
```

Use the staged runtime folder that matches the distribution being built:

- Main runtime scripts: `D:\Dev\Skyrim\Projects\Subclasses of Skyrim 2 VR\deploy\Data\Subclasses of Skyrim 2 VR\Scripts`
- MCM script: `D:\Dev\Skyrim\Projects\Subclasses of Skyrim 2 VR\deploy\Data\Subclasses of Skyrim 2 VR - MCM\Scripts`

After compiling, restage both the `.pex` and the `.psc` source snapshot if the distribution includes script sources.

### Known Papyrus Compiler Behavior

`PapyrusCompiler.exe` may print:

- `Assembly succeeded`
- then throw `System.UnauthorizedAccessException` when deleting `<ScriptName>.pas`

In this workspace, that exception is non-fatal for output quality when:

1. compile reports `0 error(s), 0 warning(s)`, and
2. the expected `.pex` file is updated with a new timestamp or size.

If the `.pas` delete exception occurs, validate output file timestamps instead of trusting process exit code alone.

### Current MCM Notes

- `SubclassesofSkyrimVRMCM.psc` is a scripted SkyUI status page, not an MCM Helper dropdown config.
- The MCM reads topology metadata and runtime snapshot queries through `CustomSkills`.
- `MCM/Settings/SubclassesofSkyrimVRMCM.ini` is a DLL-written status mirror for the deployed runtime. It is not authoritative input for perk choices.

### Current Runtime-Critical Scripts

When node rank, max-rank, topology query, or status export logic changes, recompile at least:

- `SOS2VR_PerkNode.psc`
- `SOS2VR_PerkNodeController.psc`
- `SubclassesofSkyrimVRMCM.psc` when MCM behavior changes

Output targets:

- `D:\Dev\Skyrim\Projects\Subclasses of Skyrim 2 VR\deploy\Data\Subclasses of Skyrim 2 VR\Scripts\SOS2VR_PerkNode.pex`
- `D:\Dev\Skyrim\Projects\Subclasses of Skyrim 2 VR\deploy\Data\Subclasses of Skyrim 2 VR\Scripts\SOS2VR_PerkNodeController.pex`
- `D:\Dev\Skyrim\Projects\Subclasses of Skyrim 2 VR\deploy\Data\Subclasses of Skyrim 2 VR - MCM\Scripts\SubclassesofSkyrimVRMCM.pex`
