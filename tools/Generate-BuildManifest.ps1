param(
    [string]$ProjectRoot = (Split-Path -Parent $PSScriptRoot)
)

$ErrorActionPreference = 'Stop'

function Get-RelativeManifestPath {
    param(
        [string]$BasePath,
        [string]$TargetPath
    )

    $baseUri = [System.Uri]((Resolve-Path $BasePath).Path.TrimEnd('\') + '\')
    $targetUri = [System.Uri]((Resolve-Path $TargetPath).Path)
    $relativeUri = $baseUri.MakeRelativeUri($targetUri)
    return [System.Uri]::UnescapeDataString($relativeUri.ToString()).Replace('/', '\')
}

function Get-FileSha256 {
    param([string]$Path)
    return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash
}

$projectRoot = (Resolve-Path $ProjectRoot).Path
$deployRoot = Join-Path $projectRoot 'deploy\Data'
$coreModRoot = Join-Path $deployRoot 'Subclasses of Skyrim 2 VR'
$mcmModRoot = Join-Path $deployRoot 'Subclasses of Skyrim 2 VR - MCM'
$manifestPath = Join-Path $coreModRoot 'BuildManifest.json'
$xmakePath = Join-Path $projectRoot 'xmake.lua'
$dllPath = Join-Path $coreModRoot 'SKSE\Plugins\SubclassesofSkyrimVR.dll'
$topologyPath = Join-Path $coreModRoot 'SKSE\Plugins\SubclassesofSkyrimVR_Topology.json'

$versionMatch = Select-String -Path $xmakePath -Pattern 'set_version\("([^"]+)"\)' | Select-Object -First 1
if (-not $versionMatch) {
    throw "Unable to read project version from $xmakePath"
}
$version = $versionMatch.Matches[0].Groups[1].Value

$papyrusSources = @()
$sourceRoots = @(
    (Join-Path $coreModRoot 'Scripts\source'),
    (Join-Path $mcmModRoot 'Scripts\source')
)

foreach ($sourceRoot in $sourceRoots) {
    if (-not (Test-Path -LiteralPath $sourceRoot)) {
        continue
    }

    Get-ChildItem -LiteralPath $sourceRoot -Filter '*.psc' -File | Sort-Object Name | ForEach-Object {
        $papyrusSources += [ordered]@{
            path = Get-RelativeManifestPath -BasePath $deployRoot -TargetPath $_.FullName
            sha256 = Get-FileSha256 -Path $_.FullName
        }
    }
}

$manifest = [ordered]@{
    mod_name = 'Subclasses of Skyrim 2 VR'
    version = $version
    generated_at_utc = (Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ')
    artifacts = [ordered]@{
        dll = [ordered]@{
            path = Get-RelativeManifestPath -BasePath $deployRoot -TargetPath $dllPath
            sha256 = Get-FileSha256 -Path $dllPath
        }
        topology = [ordered]@{
            path = Get-RelativeManifestPath -BasePath $deployRoot -TargetPath $topologyPath
            sha256 = Get-FileSha256 -Path $topologyPath
        }
    }
    papyrus_sources = $papyrusSources
}

$manifest | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $manifestPath -Encoding ascii
Write-Host "Wrote $manifestPath"
