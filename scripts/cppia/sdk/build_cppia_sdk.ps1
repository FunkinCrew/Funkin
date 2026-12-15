# Usage: ./build_cppia_sdk.ps1 [--target <platform>] [--config <debug|release>] <game-root> [output-dir]
# 	target defaults to windows
# 	config defaults to release
# 	output-dir defaults to <game-root>/sdk/<target>/<config>

# This creates the 'export_classes.info' file for CPPIA exports. Typically, you do not need to run this script. haha

param(
	[Parameter(ValueFromRemainingArguments = $true)][string[]]$Arguments
)

$Target = 'windows'
$Config = 'release'
$positional = @()
for ($i = 0; $i -lt $Arguments.Count; $i++) {
	if ($Arguments[$i] -in @('--target', '-target', '-Target')) {
		if ($i + 1 -ge $Arguments.Count) { Write-Error "--target needs a platform after it." }
		$Target = $Arguments[$i + 1]
		$i++
	}
	elseif ($Arguments[$i] -in @('--config', '-config', '-Config')) {
		if ($i + 1 -ge $Arguments.Count) { Write-Error "--config needs debug or release after it." }
		$Config = $Arguments[$i + 1]
		$i++
	}
	else {
		$positional += $Arguments[$i]
	}
}

if ($positional.Count -lt 1) {
	Write-Error "Usage: build_cppia_sdk.ps1 [--target <platform>] [--config <debug|release>] <game-root> [output-dir]"
}

$GameRoot = $positional[0]
$OutDir = if ($positional.Count -gt 1) { $positional[1] } else { $null }

$ErrorActionPreference = 'Stop'

if (-not (Test-Path (Join-Path $GameRoot 'project.hxp'))) {
	Write-Error "$GameRoot does not look like the game checkout, no project.hxp there."
}
$root = (Resolve-Path $GameRoot).Path.TrimEnd('\', '/')
if (-not $OutDir) { $OutDir = Join-Path $root "sdk\$Target\$Config" }

$hostClasses = Join-Path $root 'export_classes.info'
if (-not (Test-Path $hostClasses)) {
	Write-Error "Missing $hostClasses. Build the game once with -DFEATURE_CPPIA first, -D scriptable writes it."
}

New-Item -ItemType Directory -Force -Path $OutDir | Out-Null

$rootFwd = $root.TrimEnd('\', '/') -replace '\\', '/'

Push-Location $root
# Debug builds leave cppia off by default, and the SDK has to describe a build that has it.
try { $lines = haxelib run lime display $Target "-$Config" "-DFEATURE_CPPIA" } finally { Pop-Location }

$kept = $lines | Where-Object {
	($_ -notmatch '^-main ') -and
	($_ -notmatch '^-cpp ') -and
	($_ -notmatch '^--no-output$') -and
	($_ -notmatch '^-D scriptable$') -and
	($_ -notmatch '^--macro keep\(')
} | ForEach-Object {
	$line = $_ -replace '\\', '/'
	$line = $line -replace ('(?i)' + [regex]::Escape($rootFwd + '/')), ''
	$line -replace ('(?i)' + [regex]::Escape($rootFwd)), '.'
}

$outside = '^-D [A-Za-z0-9_.]+=([A-Za-z]:/|/)'
$dropped = @($kept | Where-Object { $_ -match $outside })
$kept = @($kept | Where-Object { $_ -notmatch $outside })

foreach ($line in $dropped) {
	Write-Host "	dropped $line"
}

$utf8 = New-Object System.Text.UTF8Encoding($false)

[System.IO.File]::WriteAllText((Join-Path $OutDir 'cppia.hxml'), ($kept -join "`n") + "`n", $utf8)

$info = Get-Content $hostClasses | Where-Object { $_ -notmatch '^file ' }
[System.IO.File]::WriteAllText((Join-Path $OutDir 'export_classes.info'), ($info -join "`n") + "`n", $utf8)
Remove-Item $hostClasses -Force

$classCount = (Select-String -Path (Join-Path $OutDir 'export_classes.info') -Pattern '^(class|interface|enum) ').Count
Write-Host "Wrote $Target $Config cppia SDK to $OutDir"
Write-Host "	cppia.hxml	$($kept.Count) lines"
Write-Host "	export_classes.info	$classCount classes"
