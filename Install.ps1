[CmdletBinding()]
param(
    [string] $GameDir,
    [string] $RepakPath,
    [string] $OutputPak,
    [switch] $Uninstall,
    [switch] $PromptForGameDir
)

$ErrorActionPreference = 'Stop'
$BaseName = 'JustAnotherNightShift2-WindowsNoEditor.pak'
$PatchName = 'JANS_2v1_P.pak'
$RepakSha = '6720d602144d75df477a99d5bedb6ea780997546afc335901d4937cafeaa73fa'
$RepakUrl = 'https://github.com/trumank/repak/releases/download/v0.2.3/repak_cli-x86_64-pc-windows-msvc.zip'
$PakRelative = 'JustAnotherNightShift2\Content\Paks'

function Get-Sha256([string] $Path) {
    (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()
}

function Assert-Hash([string] $Hash, [string] $Label) {
    if ($Hash -notmatch '\A[0-9a-fA-F]{64}\z') { throw "Invalid SHA256: $Label" }
}

function Assert-FileHash([string] $Path, [string] $Expected, [string] $Label) {
    if ((Get-Sha256 $Path) -ne $Expected) { throw "SHA256 mismatch: $Label ($Path)" }
}

function Get-NonnegativeInt($Value, [string] $Label) {
    $number = 0L
    if ($null -eq $Value -or -not [long]::TryParse([string]$Value, [ref]$number) -or $number -lt 0) {
        throw "Invalid integer: $Label"
    }
    $number
}

function Find-Game {
    $steamRoots = @()
    foreach ($key in @('HKCU:\Software\Valve\Steam', 'HKLM:\SOFTWARE\WOW6432Node\Valve\Steam', 'HKLM:\SOFTWARE\Valve\Steam')) {
        $entry = Get-ItemProperty -LiteralPath $key -ErrorAction SilentlyContinue
        if ($entry) {
            if ($entry.SteamPath) { $steamRoots += [string]$entry.SteamPath }
            if ($entry.InstallPath) { $steamRoots += [string]$entry.InstallPath }
            if ($entry.SteamExe) { $steamRoots += Split-Path -Parent ([string]$entry.SteamExe) }
        }
    }
    if (${env:ProgramFiles(x86)}) { $steamRoots += Join-Path ${env:ProgramFiles(x86)} 'Steam' }
    $libraries = @($steamRoots)
    foreach ($root in @($steamRoots | Select-Object -Unique)) {
        $vdf = Join-Path $root 'steamapps\libraryfolders.vdf'
        if (Test-Path -LiteralPath $vdf -PathType Leaf) {
            $contents = Get-Content -LiteralPath $vdf -Raw
            foreach ($match in [regex]::Matches($contents, '"(?:path|\d+)"\s*"([A-Za-z]:[^"\r\n]*)"')) {
                $libraries += $match.Groups[1].Value.Replace('\\', '\')
            }
        }
    }
    foreach ($library in @($libraries | Select-Object -Unique)) {
        $candidate = Join-Path $library 'steamapps\common\JustAnotherNightShift'
        if (Test-Path -LiteralPath (Join-Path (Join-Path $candidate $PakRelative) $BaseName) -PathType Leaf) {
            return $candidate
        }
    }
    throw 'Steam installation not found. Specify -GameDir with the JustAnotherNightShift game folder.'
}

function Assert-GameClosed {
    if (Get-Process -Name 'JustAnotherNightShift*' -ErrorAction SilentlyContinue) {
        throw 'The game is running. Close it before installing or uninstalling. Use -OutputPak to build without installing.'
    }
}

function Remove-InstallerTemp([string] $Path, [string] $Id) {
    $root = [IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd('\', '/')
    $resolved = [IO.Path]::GetFullPath($Path).TrimEnd('\', '/')
    $expected = [IO.Path]::GetFullPath((Join-Path $root ('jans-2v1-' + $Id)))
    if ($Id -notmatch '\A[0-9a-f]{32}\z' -or
        -not $resolved.Equals($expected, [StringComparison]::OrdinalIgnoreCase) -or
        -not ([IO.Path]::GetDirectoryName($resolved)).Equals($root, [StringComparison]::OrdinalIgnoreCase)) {
        throw 'Refusing to remove a directory outside the installer temporary location.'
    }
    if (Test-Path -LiteralPath $resolved) {
        $item = Get-Item -LiteralPath $resolved -Force
        if (-not $item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
            throw 'Refusing to remove an unexpected temporary item.'
        }
        Remove-Item -LiteralPath $resolved -Recurse -Force
    }
}

function Install-BuiltPak([string] $Built, [string] $Destination, [string] $ExpectedHash) {
    Assert-GameClosed
    $stage = Join-Path ([IO.Path]::GetDirectoryName($Destination)) ('.jans-2v1-' + [Guid]::NewGuid().ToString('N') + '.tmp')
    $created = $false
    try {
        $inputStream = [IO.File]::OpenRead($Built)
        try {
            $outputStream = [IO.File]::Open($stage, [IO.FileMode]::CreateNew, [IO.FileAccess]::Write, [IO.FileShare]::None)
            $created = $true
            try { $inputStream.CopyTo($outputStream) } finally { $outputStream.Dispose() }
        } finally { $inputStream.Dispose() }
        Assert-FileHash $stage $ExpectedHash 'staged patch'
        Assert-GameClosed
        # File.Move on Windows refuses to replace an existing destination.
        [IO.File]::Move($stage, $Destination)
        $created = $false
    } finally {
        if ($created -and (Test-Path -LiteralPath $stage -PathType Leaf)) { Remove-Item -LiteralPath $stage -Force }
    }
}

function Invoke-Repak([string] $Exe, [string[]] $Arguments) {
    & $Exe @Arguments | Out-Host
    if ($LASTEXITCODE -ne 0) { throw "repak failed (exit code $LASTEXITCODE)." }
}

function Get-Repak([string] $TempDir) {
    if ($script:RepakExe) { return $script:RepakExe }
    if ($RepakPath) {
        $exe = (Resolve-Path -LiteralPath $RepakPath).ProviderPath
        if (-not (Test-Path -LiteralPath $exe -PathType Leaf)) { throw 'RepakPath must be an executable file.' }
    } else {
        Write-Host 'Downloading repak 0.2.3...'
        $zip = Join-Path $TempDir 'repak.zip'
        # Windows PowerShell 5.1 may otherwise negotiate an obsolete TLS version.
        $oldProtocol = [Net.ServicePointManager]::SecurityProtocol
        try {
            [Net.ServicePointManager]::SecurityProtocol = $oldProtocol -bor [Net.SecurityProtocolType]::Tls12
            Invoke-WebRequest -Uri $RepakUrl -OutFile $zip -UseBasicParsing
        } finally { [Net.ServicePointManager]::SecurityProtocol = $oldProtocol }
        Assert-FileHash $zip $RepakSha 'downloaded repak ZIP'
        $expanded = Join-Path $TempDir 'repak'
        Expand-Archive -LiteralPath $zip -DestinationPath $expanded
        $executables = @(Get-ChildItem -LiteralPath $expanded -Recurse -File -Filter 'repak.exe')
        if ($executables.Count -ne 1) { throw 'Could not locate repak.exe in the verified archive.' }
        $exe = $executables[0].FullName
    }
    $version = & $exe --version
    if ($LASTEXITCODE -ne 0 -or ($version -join ' ') -notmatch '\b0\.2\.3\b') {
        throw 'repak version 0.2.3 is required.'
    }
    $script:RepakExe = $exe
    $exe
}

function Assert-PakContents([string] $Exe, [string] $Path) {
    $info = @(& $Exe info $Path)
    if ($LASTEXITCODE -ne 0 -or $info -notcontains 'mount point: ../../../' -or $info -notcontains 'version: V11') {
        throw "Unexpected pak format: $Path"
    }
    $lines = @(& $Exe hash-list $Path)
    if ($LASTEXITCODE -ne 0) { throw "Could not read pak contents: $Path" }
    $expected = New-Object 'System.Collections.Generic.Dictionary[string,string]' ([StringComparer]::Ordinal)
    foreach ($patch in $manifest.patches) { $expected.Add([string]$patch.path, [string]$patch.target_sha256) }
    if ($lines.Count -ne $expected.Count) { throw "Unexpected number of pak entries: $Path" }
    foreach ($line in $lines) {
        if ($line -notmatch '\A([0-9a-fA-F]{64}) (.+)\z') { throw "Invalid repak hash-list entry: $line" }
        $hash = $Matches[1]
        $name = $Matches[2]
        if (-not $expected.ContainsKey($name) -or $expected[$name] -ne $hash) { throw "Unexpected or mismatched pak entry: $name" }
        [void]$expected.Remove($name)
    }
    if ($expected.Count -ne 0) { throw "Missing pak entries: $Path" }
}

function Assert-KnownPak([string] $Path, [string] $TempDir) {
    # repak may emit different container bytes for identical entries.
    if ((Get-Sha256 $Path) -eq $manifest.output_pak_sha256) { return }
    $exe = Get-Repak $TempDir
    Assert-PakContents $exe $Path
}

function Apply-Patch([string] $RawDir, $Patch) {
    $file = Join-Path $RawDir ($Patch.path.Replace('/', '\'))
    if (-not (Test-Path -LiteralPath $file -PathType Leaf)) { throw "Extracted file missing: $($Patch.path)" }
    $sourceSize = Get-NonnegativeInt $Patch.source_size 'source_size'
    $targetSize = Get-NonnegativeInt $Patch.target_size 'target_size'
    if ($sourceSize -gt [int]::MaxValue -or $targetSize -gt [int]::MaxValue) { throw 'Patch file exceeds supported size.' }
    if ((Get-Item -LiteralPath $file).Length -ne $sourceSize) { throw "Source size mismatch: $($Patch.path)" }
    Assert-FileHash $file $Patch.source_sha256 $Patch.path
    $source = [IO.File]::ReadAllBytes($file)
    $target = New-Object byte[] ([int]$targetSize)
    $position = 0L
    foreach ($op in $Patch.ops) {
        if ($op -isnot [array] -or $op.Count -lt 2) { throw "Invalid operation: $($Patch.path)" }
        switch -CaseSensitive ([string]$op[0]) {
            'copy' {
                if ($op.Count -ne 3) { throw 'Invalid copy operation.' }
                $offset = Get-NonnegativeInt $op[1] 'copy offset'
                $length = Get-NonnegativeInt $op[2] 'copy length'
                if ($offset -gt $sourceSize -or $length -gt ($sourceSize - $offset) -or $length -gt ($targetSize - $position)) {
                    throw "Copy out of bounds: $($Patch.path)"
                }
                [Buffer]::BlockCopy($source, [int]$offset, $target, [int]$position, [int]$length)
                $position += $length
            }
            'insert' {
                if ($op.Count -ne 2 -or $op[1] -isnot [string]) { throw 'Invalid insert operation.' }
                $bytes = [Convert]::FromBase64String($op[1])
                if ($bytes.LongLength -gt ($targetSize - $position)) { throw "Insert out of bounds: $($Patch.path)" }
                [Buffer]::BlockCopy($bytes, 0, $target, [int]$position, $bytes.Length)
                $position += $bytes.LongLength
            }
            default { throw "Unknown patch operation: $($op[0])" }
        }
    }
    if ($position -ne $targetSize) { throw "Target size mismatch: $($Patch.path)" }
    [IO.File]::WriteAllBytes($file, $target)
    Assert-FileHash $file $Patch.target_sha256 $Patch.path
}

try {
    if ($Uninstall -and $OutputPak) { throw '-Uninstall and -OutputPak cannot be used together.' }
    $manifest = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'patch-manifest.json') -Raw -Encoding UTF8 | ConvertFrom-Json
    if ($manifest.schema_version -ne 1 -or $manifest.base_pak_name -cne $BaseName -or $manifest.output_pak_name -cne $PatchName) {
        throw 'Unsupported patch manifest.'
    }
    Assert-Hash $manifest.base_pak_sha256 'base pak'
    Assert-Hash $manifest.output_pak_sha256 'output pak'
    if (-not $manifest.patches -or $manifest.patches.Count -lt 1) { throw 'Manifest has no patches.' }
    $seen = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
    foreach ($patch in $manifest.patches) {
        if ($patch.path -notmatch '\A[A-Za-z0-9_.-]+(?:/[A-Za-z0-9_.-]+)*\z' -or
            ($patch.path.Split('/') | Where-Object { $_ -eq '.' -or $_ -eq '..' }) -or -not $seen.Add([string]$patch.path)) {
            throw "Invalid or duplicate manifest path: $($patch.path)"
        }
        Assert-Hash $patch.source_sha256 'source file'
        Assert-Hash $patch.target_sha256 'target file'
    }
    if (-not $GameDir) {
        try { $GameDir = Find-Game } catch {
            if (-not $PromptForGameDir) { throw }
            $GameDir = (Read-Host 'Enter the JustAnotherNightShift game folder').Trim().Trim('"')
            if (-not $GameDir) { throw 'No game folder specified.' }
        }
    }
    $GameDir = (Resolve-Path -LiteralPath $GameDir).ProviderPath
    $pakDir = Join-Path $GameDir $PakRelative
    $basePak = Join-Path $pakDir $BaseName
    $installedPak = Join-Path $pakDir $PatchName
    if (-not (Test-Path -LiteralPath $pakDir -PathType Container)) { throw "Game Paks folder not found: $pakDir" }

    $tempId = [Guid]::NewGuid().ToString('N')
    $temp = Join-Path ([IO.Path]::GetTempPath()) ('jans-2v1-' + $tempId)
    New-Item -ItemType Directory -Path $temp | Out-Null
    try {
        if ($Uninstall) {
            Assert-GameClosed
            if (-not (Test-Path -LiteralPath $installedPak)) { Write-Host 'Patch is not installed.'; exit 0 }
            $installedHash = Get-Sha256 $installedPak
            Assert-KnownPak $installedPak $temp
            Assert-GameClosed
            Assert-FileHash $installedPak $installedHash 'installed patch changed during verification'
            Remove-Item -LiteralPath $installedPak
            Write-Host "Removed $installedPak"
            exit 0
        }
        if ($OutputPak) {
            $OutputPak = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($OutputPak)
            $gamePrefix = $GameDir.TrimEnd('\', '/') + [IO.Path]::DirectorySeparatorChar
            if ($OutputPak.StartsWith($gamePrefix, [StringComparison]::OrdinalIgnoreCase)) { throw '-OutputPak must be outside the game folder.' }
            if (Test-Path -LiteralPath $OutputPak) { throw "Output already exists: $OutputPak" }
            if (-not (Test-Path -LiteralPath ([IO.Path]::GetDirectoryName($OutputPak)) -PathType Container)) { throw 'Output directory does not exist.' }
        } else {
            Assert-GameClosed
            if (Test-Path -LiteralPath $installedPak) {
                Assert-KnownPak $installedPak $temp
                Write-Host 'The current patch is already installed.'
                exit 0
            }
        }
        if (-not (Test-Path -LiteralPath $basePak -PathType Leaf)) { throw "Base pak not found: $basePak" }
        Write-Host 'Checking the game pak...'
        Assert-FileHash $basePak $manifest.base_pak_sha256 'base game pak; verify the game version'

        $repak = Get-Repak $temp
        $raw = Join-Path $temp 'raw'
        $unpackArgs = @('unpack', '-o', $raw)
        foreach ($patch in $manifest.patches) { $unpackArgs += @('-i', [string]$patch.path) }
        $unpackArgs += $basePak
        Write-Host 'Extracting the required files...'
        Invoke-Repak $repak $unpackArgs
        foreach ($patch in $manifest.patches) { Apply-Patch $raw $patch }
        $built = Join-Path $temp $PatchName
        Write-Host 'Packing and verifying the patch...'
        Invoke-Repak $repak @('pack', '--version', 'V11', $raw, $built)
        Assert-PakContents $repak $built
        $builtHash = Get-Sha256 $built
        if ($OutputPak) {
            [IO.File]::Copy($built, $OutputPak, $false)
            Write-Host "Built $OutputPak"
        } else {
            Install-BuiltPak $built $installedPak $builtHash
            Write-Host "Installed $installedPak"
        }
    } finally {
        Remove-InstallerTemp $temp $tempId
    }
} catch {
    Write-Error -Message $_.Exception.Message -ErrorAction Continue
    exit 1
}
