<#
    deploy.ps1 - Copy GlassPanel [Core] and its [plugins] into the Forever AddOns folder.

    The core always deploys as AddOns\GlassPanel, whatever the repo folder is
    called: the folder name is the addon name. Each Plugins\<Name>\ becomes its
    own top-level AddOns\<toc name> (e.g. AddOns\GlassPanelXP): the client only
    discovers addons as top-level folders. The core's stale-file sweep also
    removes the old Blocks\*.lua left over from before the plugins split (#7).

    The glass material is the embedded LibGlass-1.0, in the core only. The
    packager fetches it into Libs\LibGlass-1.0 (.pkgmeta externals); for a dev
    copy this script hands that job to the LibGlass checkout's own deploy.ps1,
    which checks the checkout, copies only the shipped files and prints its
    commit. LibTaxiTime-1.0 (#127) is deployed the same way.

    Which checkouts (#195): each library at its .pkgmeta pin, what the release
    ships. The shared Use-LibAt.ps1 -Pin -KeepSet makes clean cached copies at
    the pins (References\Tools; wow-dev-tools#79, #131) and prints each one's
    commit; with -PassThru it returns the paths and sets nothing in the session.
    A variable already set wins ($env:LIBGLASS, $env:LIBTAXITIME), so
    Use-LibAt.ps1 -Lib LibGlass -PR <n> -Deploy deploys that pull request. If a
    pin can't be resolved (no network for a pin not cached yet, an external
    missing from .pkgmeta), nothing is deployed. -SiblingLibs skips the pins, to
    try local library work: each
    library is then its variable, else the sibling checkout (..\LibGlass,
    ..\LibTaxiTime), on whatever branch it is.

    The repo keeps "## Version: @project-version@" for the packager; the deployed
    copy gets "dev". The repo copy is never modified.

    The probes under Tools\<X>Probe are ForeverProbe modules: -Probe deploys
    them too, -ProbeOnly only them, each through the ForeverProbe checkout's
    own deploy.ps1 -Module ($env:FOREVERPROBE, else ..\ForeverProbe, #185): it
    deploys the host first (a probe without it doesn't load), refuses a module
    that doesn't depend on it, lists a missing file or fails luac -p (copying
    nothing, the host included), lints its globals, stamps the copied TOC with
    ## X-FP-Commit and removes files the module no longer lists. Players never
    get a probe: it isn't packaged.

    Usage:
        pwsh Tools/deploy.ps1
        pwsh Tools/deploy.ps1 -SiblingLibs  # ...with ..\LibGlass and ..\LibTaxiTime as they are
        pwsh Tools/deploy.ps1 -Probe       # ...and the probes (LayerProbe, RestProbe, AmmoProbe)
        pwsh Tools/deploy.ps1 -ProbeOnly    # just the probes
        pwsh Tools/deploy.ps1 -AddOnsPath "D:\...\_forever_\Interface\AddOns"
#>

param(
    [string]$AddOnsPath = "C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns",
    [switch]$Probe,
    [switch]$ProbeOnly,
    [switch]$SiblingLibs
)

$ErrorActionPreference = "Stop"
$RepoRoot = Split-Path -Parent $PSScriptRoot
if (-not (Test-Path $AddOnsPath)) { Write-Error "AddOns path not found: $AddOnsPath"; exit 1 }
# One canonical form (absolute, backslashes): the stale-file sweep compares
# paths as strings, and a relative or forward-slash path would match nothing
# and delete every file just copied.
$AddOnsPath = (Resolve-Path -LiteralPath $AddOnsPath).ProviderPath

# The probes: each Tools\<X>Probe through ForeverProbe's deploy.ps1 -Module
# (#185), which deploys the host, then checks, lints, stamps and copies the
# module to AddOns\<X>Probe. A refused module stops here, untouched.
$ForeverProbe = if ($env:FOREVERPROBE) { $env:FOREVERPROBE } else { Join-Path (Split-Path -Parent $RepoRoot) "ForeverProbe" }
function Deploy-Probes {
    $hostDeploy = Join-Path $ForeverProbe "Tools\deploy.ps1"
    if (-not (Test-Path -LiteralPath $hostDeploy)) {
        Write-Error "ForeverProbe checkout not found at $ForeverProbe (clone github.com/Spotnick2/ForeverProbe there, or set `$env:FOREVERPROBE)"
        exit 1
    }
    # A checkout from before ForeverProbe#47 has no -Module: PowerShell would put
    # the argument in $args, deploy only the host and exit 0 (#191's review;
    # WowTestKit's tools\deploy-probe.ps1 has the same guard).
    if (-not (Get-Command -Name $hostDeploy).Parameters.ContainsKey("Module")) {
        Write-Error "ForeverProbe at $ForeverProbe has no deploy.ps1 -Module (ForeverProbe#47): update that checkout"
        exit 1
    }
    foreach ($dir in Get-ChildItem -LiteralPath (Join-Path $RepoRoot "Tools") -Directory -Filter "*Probe") {
        & pwsh -NoProfile -File $hostDeploy -AddOnsPath $AddOnsPath -Module $dir.FullName
        if ($LASTEXITCODE -ne 0) { Write-Error "probe deploy refused ($($dir.Name))"; exit 1 }
    }
}
if ($ProbeOnly) {
    Deploy-Probes
    Write-Host ""
    Write-Host "In game: /reload, then /fp (e.g. /fp steps rest rested, /fp steps layer guids, /fp steps ammo thrown)" -ForegroundColor Green
    exit 0
}

# The libraries at their .pkgmeta pins (#195), before any library path is read.
# Use-LibAt.ps1 -PassThru returns the paths (a variable already set is kept and
# returned as it is) and sets nothing, so the caller's session is untouched.
# Each library must come back from it: one that doesn't (an external missing
# from .pkgmeta) stops the deploy here, never a silent sibling (Codex on #199).
# Only -SiblingLibs reads the sibling checkouts.
if ($SiblingLibs) {
    $LibGlass = if ($env:LIBGLASS) { $env:LIBGLASS } else { Join-Path (Split-Path -Parent $RepoRoot) "LibGlass" }
    $LibTaxiTime = if ($env:LIBTAXITIME) { $env:LIBTAXITIME } else { Join-Path (Split-Path -Parent $RepoRoot) "LibTaxiTime" }
} else {
    $useLibAt = "C:\Projects\WoW\References\Tools\Use-LibAt.ps1"
    Write-Host "Libraries at their .pkgmeta pins (-SiblingLibs for the sibling checkouts):" -ForegroundColor Cyan
    $libs = $null
    try {
        $global:LASTEXITCODE = 0
        $libs = & $useLibAt -Repo $RepoRoot -Pin -KeepSet -PassThru |
            Where-Object { $_ -is [Collections.IDictionary] } | Select-Object -Last 1
        if ($LASTEXITCODE -ne 0) { $libs = $null }
    } catch {
        Write-Host $_.Exception.Message -ForegroundColor Red
    }
    $missing = @("LIBGLASS", "LIBTAXITIME") | Where-Object { -not ($libs -and $libs[$_]) }
    if ($missing) {
        Write-Error "the libraries' pins could not be resolved by $useLibAt (no $($missing -join ', ')); nothing was deployed (-SiblingLibs deploys the sibling checkouts)"
        exit 1
    }
    $LibGlass, $LibTaxiTime = $libs["LIBGLASS"], $libs["LIBTAXITIME"]
}
if (-not (Test-Path -LiteralPath (Join-Path $LibGlass "Tools\deploy.ps1"))) {
    Write-Error "LibGlass checkout not found at $LibGlass (clone github.com/Spotnick2/LibGlass there, or set `$env:LIBGLASS)"
    exit 1
}
if (-not (Test-Path -LiteralPath (Join-Path $LibTaxiTime "Tools\deploy.ps1"))) {
    Write-Error "LibTaxiTime checkout not found at $LibTaxiTime (clone github.com/Spotnick2/LibTaxiTime there, or set `$env:LIBTAXITIME)"
    exit 1
}

# The pin check, shared with tests\run.ps1.
. (Join-Path $PSScriptRoot "LibPin.ps1")

# Copy the files a TOC lists (plus the TOC) from $src to $dest, rewriting the
# version token, and remove Lua files the TOC no longer lists. The core's
# Libs\ belongs to the libraries' own deploys: neither copied nor swept here.
# A plugin's Libs\ is its own, committed (#179: [Broker]'s LibDataBroker):
# -OwnLibs copies and sweeps it like the rest.
function Deploy-Toc([string]$src, [string]$tocName, [string]$dest, [switch]$OwnLibs) {
    Write-Host "Deploying $tocName -> $dest" -ForegroundColor Cyan
    New-Item -ItemType Directory -Force -Path $dest | Out-Null
    $toc = Join-Path $src $tocName
    (Get-Content -LiteralPath $toc -Raw) -replace '## Version: @project-version@', '## Version: dev' |
        Set-Content -LiteralPath (Join-Path $dest $tocName) -NoNewline
    $listed = Get-Content -LiteralPath $toc | ForEach-Object { $_.Trim() } |
        Where-Object { $_ -notmatch "^#" -and $_ -match "[.](lua|xml)$" -and ($OwnLibs -or $_ -notmatch "^Libs\\") }
    foreach ($f in $listed) {
        $target = Join-Path $dest $f
        New-Item -ItemType Directory -Force -Path (Split-Path -Parent $target) | Out-Null
        Copy-Item -LiteralPath (Join-Path $src $f) -Destination $target -Force
        Write-Host "  $f"
    }
    # A plugin's own textures (#203): its Media\ folder, mirrored. The core has
    # none (LibGlass's ship in Libs\).
    $media = Join-Path $src "Media"
    if ($OwnLibs -and (Test-Path -LiteralPath $media)) {
        $mediaTo = Join-Path $dest "Media"
        New-Item -ItemType Directory -Force -Path $mediaTo | Out-Null
        $art = Get-ChildItem -LiteralPath $media -File -Filter "*.tga"
        $art | Copy-Item -Destination $mediaTo -Force
        Get-ChildItem -LiteralPath $mediaTo -File -Filter "*.tga" | Where-Object { $art.Name -notcontains $_.Name } |
            Remove-Item -Force
        Write-Host "  Media\ ($($art.Count) textures)"
    }
    # A Lua file removed from the TOC must not linger where the client finds it.
    $keep = $listed | ForEach-Object { [IO.Path]::GetFullPath((Join-Path $dest $_)).ToLower() }
    $libs = (Join-Path $dest "Libs\").ToLower()
    Get-ChildItem -LiteralPath $dest -Recurse -File -Filter "*.lua" |
        Where-Object { ($OwnLibs -or -not $_.FullName.ToLower().StartsWith($libs)) -and $keep -notcontains $_.FullName.ToLower() } |
        ForEach-Object {
            Write-Host "  removing stale $($_.Name)" -ForegroundColor DarkYellow
            Remove-Item -LiteralPath $_.FullName -Force
        }
}

$core = Join-Path $AddOnsPath "GlassPanel"
$warning = Test-LibPin $RepoRoot "LibGlass-1.0" $LibGlass
if ($warning) { Write-Host "  WARNING: $warning" -ForegroundColor Yellow }
# The library first: its deploy checks the checkout and may refuse, and a
# refusal must leave the deployed addon as it was (a new TOC naming a library
# that never arrived loads no bar at all).
& pwsh -NoProfile -File (Join-Path $LibGlass "Tools\deploy.ps1") -Addon GlassPanel -AddOnsPath $AddOnsPath
if ($LASTEXITCODE -ne 0) { Write-Error "LibGlass deploy refused; GlassPanel was not touched"; exit 1 }
$warning = Test-LibPin $RepoRoot "LibTaxiTime-1.0" $LibTaxiTime
if ($warning) { Write-Host "  WARNING: $warning" -ForegroundColor Yellow }
& pwsh -NoProfile -File (Join-Path $LibTaxiTime "Tools\deploy.ps1") -Addon GlassPanel -AddOnsPath $AddOnsPath
if ($LASTEXITCODE -ne 0) { Write-Error "LibTaxiTime deploy refused; GlassPanel was not touched"; exit 1 }
Deploy-Toc $RepoRoot "GlassPanel.toc" $core
# The textures now ship inside Libs\LibGlass-1.0\Media; the old folder is dead weight.
$oldMedia = Join-Path $core "Media"
if (Test-Path -LiteralPath $oldMedia) {
    Write-Host "  removing stale Media\ (textures now come from LibGlass)" -ForegroundColor DarkYellow
    Remove-Item -LiteralPath $oldMedia -Recurse -Force
}

$pluginRoot = Join-Path $RepoRoot "Plugins"
if (Test-Path $pluginRoot) {
    foreach ($dir in Get-ChildItem -LiteralPath $pluginRoot -Directory) {
        $toc = Get-ChildItem -LiteralPath $dir.FullName -Filter "*.toc" | Select-Object -First 1
        if (-not $toc) { Write-Host "  skipping Plugins\$($dir.Name): no .toc" -ForegroundColor DarkYellow; continue }
        Deploy-Toc $dir.FullName $toc.Name (Join-Path $AddOnsPath $toc.BaseName) -OwnLibs
    }
}

# Plugins we retired: a folder left from an older deploy still loads (the core
# refuses its block, but the folder stays). Said, never deleted here (#171).
foreach ($retired in @("GlassPanelLayer")) {
    $old = Join-Path $AddOnsPath $retired
    if (Test-Path -LiteralPath $old) {
        Write-Host "  WARNING: $retired is retired (#171) but still installed: delete $old" -ForegroundColor Yellow
    }
}

if ($Probe) { Deploy-Probes }

Write-Host ""
Write-Host "Changed files, or a brand-new addon folder: /reload is enough." -ForegroundColor Yellow
Write-Host "In game:  /console scriptErrors 1   then   /gpanel" -ForegroundColor Green
