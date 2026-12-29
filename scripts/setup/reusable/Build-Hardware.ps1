# This script builds the firmwares of all devices of the build JSON src/<sourceName>.build.json.
# Call it from scripts/Build-Release.ps1 with the same parameter as Build-Release-Preprocess.ps1:
#    lib/OGM-Common/scripts/setup/reusable/Build-Hardware.ps1 $args[0]
#    if (!$?) { exit 1 }
#
# The parameter is passed to scripts/OpenKNX-Build-Settings.ps1, which provides <sourceName> and the name
# of the main XML (releaseName). As in OpenKNXproducer, the build kind comes from this name:
# <sourceName>.xml is "Beta", <sourceName>-Release.xml is "Release". appRelease of the settings does not
# count, projects override it. For each entry of the build JSON, in the order of the JSON, Build-Step.ps1
# is called:
#    build.pioEnv, build.featureSet, build.productName  passed unchanged
#    build.firmwareName   without it or with "[auto]": "[auto]", with "info" "[auto]_<info>"
#    build.fixedName      true: -FixedName
#    build.debugFor       contains the build kind: -DebugBuild
#    build.onlyFor        does not contain the build kind: the entry is skipped
# As in OpenKNXproducer, the case of the build kind is ignored for onlyFor and debugFor.
# After each build, DEVICE_ID, DEVICE_NO and info of the firmware (.pio/build/<env>/openknx-build.json,
# written by scripts/pio/prepare.py) have to match the entry, otherwise the ETS would not find the
# device later. A missing "id" or "no" of an entry is taken from lib/OGM-HardwareConfig/devices.
#
# The script stops at the first problem with exit code 1, so no release that looks complete is created.
# Missing or contradicting data is reported before the first build, the rest of the build JSON is checked
# by OpenKNXproducer in Build-Release-Preprocess.ps1.
#
# This file does not require any changes and is project-independent.

# No $ErrorActionPreference = "Stop" here, Build-Step.ps1 would inherit it.

$buildStep = "$PSScriptRoot/Build-Step.ps1"
$devicesDir = "lib/OGM-HardwareConfig/devices"

function Exit-WithError($text) {
  Write-Host "ERROR: $text" -ForegroundColor Red
  exit 1
}

function Read-Json($path) {
  return Get-Content -LiteralPath $path -Raw -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop
}

# returns the number of "0x0400" or $null
function ConvertTo-DeviceNo($text) {
  if ("$text" -notmatch '^0[xX][0-9A-Fa-f]{1,4}$') { return $null }
  return [Convert]::ToInt32("$text".Substring(2), 16)
}

# returns the devices of the registry
function Get-Registry {
  foreach ($file in Get-ChildItem -Path $devicesDir -Filter "*.json" -ErrorAction SilentlyContinue | Where-Object { $_.Name -ne "schema.json" }) {
    try { Read-Json $file.FullName }
    catch { Write-Host "WARNING: $devicesDir/$($file.Name) could not be read and is ignored: $_" -ForegroundColor Yellow }
  }
}

$settings = scripts/OpenKNX-Build-Settings.ps1 $args[0]
if (!$settings.sourceName) { Exit-WithError "scripts/OpenKNX-Build-Settings.ps1 returns no sourceName" }
$sourceName = $settings.sourceName
$releaseName = "$($settings.releaseName)"
if ($releaseName -eq $sourceName) { $buildKind = "Beta" }
elseif ($releaseName.Length -gt $sourceName.Length + 1 -and $releaseName.StartsWith("$sourceName-", [System.StringComparison]::OrdinalIgnoreCase)) {
  $buildKind = $releaseName.Substring($sourceName.Length + 1)
}
else { Exit-WithError "releaseName '$releaseName' of scripts/OpenKNX-Build-Settings.ps1 has to be '$sourceName' or '$sourceName-<build kind>'" }
$buildJson = "src/$($settings.sourceName).build.json"

if (!(Test-Path -LiteralPath $buildJson -PathType Leaf)) { Exit-WithError "$buildJson not found" }
try { $json = Read-Json $buildJson }
catch { Exit-WithError "$buildJson could not be read: $_" }

$entries = @($json.devices | Where-Object { $_ -and ($null -eq $_.build.onlyFor -or @($_.build.onlyFor) -contains $buildKind) })
if ($entries.Count -eq 0) { Exit-WithError "$buildJson has no device for build kind '$buildKind'" }

# resolve all devices before the first build, which takes a long time
$registry = @(Get-Registry)
$devices = @()
$targets = @{}  # ignores the case of the keys, like the file system
foreach ($entry in $entries) {
  $build = $entry.build
  $label = if ($entry.id) { $entry.id } else { $entry.no }
  if (!$build.pioEnv -or !$build.featureSet) { Exit-WithError "$buildJson, device '$label': build.pioEnv and build.featureSet are required" }
  $where = "$buildJson, device '$label' ($($build.pioEnv))"

  $id = $entry.id
  $no = $null
  if ($entry.no) {
    $no = ConvertTo-DeviceNo $entry.no
    if ($null -eq $no) { Exit-WithError "${where}: 'no' has to be a number like 0x0400, not '$($entry.no)'" }
  }
  if (!$id -or $null -eq $no) {
    $known = $null
    if ($id) { $known = @($registry | Where-Object { $_.id -ceq $id })[0] }
    elseif ($null -ne $no) { $known = @($registry | Where-Object { (ConvertTo-DeviceNo $_.no) -eq $no })[0] }
    else { Exit-WithError "${where}: 'id' or 'no' is required" }
    if ($known) {
      $id = $known.id
      $no = ConvertTo-DeviceNo $known.no
    }
    if (!$id -or $null -eq $no) {
      Exit-WithError "${where}: not found or without a valid no in $devicesDir. A device which is not registered needs 'id', 'no' and 'name'"
    }
  }

  $info = "$($entry.info)"
  $parameters = @{ pioEnv = $build.pioEnv; featureSet = $build.featureSet; firmwareName = $build.firmwareName }
  if (!$build.firmwareName -or $build.firmwareName -ceq "[auto]") {
    $parameters.firmwareName = if ($info) { "[auto]_$info" } else { "[auto]" }
  }
  # Build-Step.ps1 would reject it only after the builds of the devices before
  if ($parameters.firmwareName -match '^\[auto\]' -and $parameters.firmwareName -notmatch '^\[auto\](_[A-Za-z0-9-]+)?$') {
    Exit-WithError "${where}: wrong firmware name '$($parameters.firmwareName)', expected '[auto]' or '[auto]_<info>' (<info> consists of A-Z a-z 0-9 -)"
  }
  if ($build.productName) { $parameters.productName = $build.productName }
  if ($build.fixedName -eq $true) { $parameters.FixedName = $true }
  if (@($build.debugFor) -contains $buildKind) { $parameters.DebugBuild = $true }

  # Each entry needs its own directory below release/Firmware, Build-Step.ps1 would overwrite the files of the
  # other one, or finds it only after the build. The directory of "[auto]" without productName comes from
  # DEVICE_NAME, so these are compared by device and info. The prefix keeps both kinds of keys apart.
  $dir = $build.productName
  if (!$dir -and $parameters.firmwareName -notmatch '^\[auto\]') { $dir = $parameters.firmwareName.Replace("firmware-", "") }
  if ($dir) {
    $target = "dir|$dir"
    $clash = "the same directory release/Firmware/$dir"
  }
  else {
    $target = "auto|$id|$info"
    $clash = "the same device with the same info"
  }
  if ($targets.ContainsKey($target)) {
    Exit-WithError "$buildJson, $($targets[$target]) and device '$label' ($($build.pioEnv)) have $clash for build kind '$buildKind', one would overwrite the other"
  }
  $targets[$target] = "device '$label' ($($build.pioEnv))"

  $devices += @{ id = $id; no = $no; info = $info; parameters = $parameters }
}

$number = 0
foreach ($device in $devices) {
  $number++
  $pioEnv = $device.parameters.pioEnv
  $where = "device '$($device.id)' ($pioEnv)"
  Write-Host "[$number/$($devices.Count)] $($device.id) ($pioEnv)" -ForegroundColor Blue

  # an openknx-build.json of an earlier build must not make this one look good
  $firmwareJson = ".pio/build/$pioEnv/openknx-build.json"
  if (Test-Path -LiteralPath $firmwareJson) {
    try { Remove-Item -LiteralPath $firmwareJson -Force -ErrorAction Stop }
    catch { Exit-WithError "${where}: $firmwareJson could not be deleted: $_" }
  }

  $parameters = $device.parameters
  # global: a local variable would hide the exit code of Build-Step.ps1
  $global:LASTEXITCODE = 0
  try { & $buildStep @parameters }
  catch { Exit-WithError "${where}: Build-Step.ps1 failed: $_" }
  if ($global:LASTEXITCODE -ne 0) { Exit-WithError "${where}: Build-Step.ps1 failed" }

  if (!(Test-Path -LiteralPath $firmwareJson -PathType Leaf)) {
    Exit-WithError "${where}: the build did not write $firmwareJson, so the firmware cannot be checked"
  }
  try { $firmware = Read-Json $firmwareJson }
  catch { Exit-WithError "${where}: $firmwareJson could not be read: $_" }

  $differences = @()
  if ("$($firmware.deviceId)" -cne $device.id) {
    $differences += "deviceId: expected '$($device.id)', found '$($firmware.deviceId)'"
  }
  if ((ConvertTo-DeviceNo $firmware.deviceNo) -ne $device.no) {
    $differences += "deviceNo: expected '0x$($device.no.ToString('X4'))', found '$($firmware.deviceNo)'"
  }
  if ("$($firmware.info)" -cne $device.info) {
    $differences += "info: expected '$($device.info)', found '$($firmware.info)'"
  }
  if ($differences) {
    Exit-WithError "${where}: the firmware does not match $buildJson, $($differences -join '; ')"
  }
}

Write-Host "Built $($devices.Count) firmware(s) for build kind '$buildKind'" -ForegroundColor Blue
exit 0
