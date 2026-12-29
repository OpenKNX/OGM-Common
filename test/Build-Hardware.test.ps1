# Test of scripts/setup/reusable/Build-Hardware.ps1 and of Build-ReleaseJson.ps1 Check for the build JSON:
#   powershell -NoProfile -ExecutionPolicy Bypass -File test/Build-Hardware.test.ps1
# A project is created in an own folder in $env:TEMP, Build-Step.ps1 is replaced by a stub which logs its
# parameters and writes openknx-build.json as given in stub.json. No PlatformIO build is started.

$common = Split-Path $PSScriptRoot -Parent
$project = Join-Path $env:TEMP "openknx-build-hardware-test-$([guid]::NewGuid().ToString('N'))"
$reusable = "$project/lib/OGM-Common/scripts/setup/reusable"
$fails = 0

function Test-That($name, $ok, $detail) {
  if ($ok) { Write-Host "ok     $name"; return }
  $script:fails++
  Write-Host "FAILED $name" -ForegroundColor Red
  if ($detail) { Write-Host $detail }
}

# UTF-8 with BOM
function Set-TestFile($path, $text) {
  $full = Join-Path $project $path
  $null = New-Item -ItemType Directory -Force -Path (Split-Path $full)
  [System.IO.File]::WriteAllText($full, $text, (New-Object System.Text.UTF8Encoding($true)))
}

function New-Entry($env, $extra, $build) {
  $entry = [ordered]@{}
  foreach ($key in $extra.Keys) { $entry[$key] = $extra[$key] }
  $entry.build = [ordered]@{ pioEnv = $env; featureSet = "esp32-ip" }
  if ($build) { foreach ($key in $build.Keys) { $entry.build[$key] = $build[$key] } }
  return $entry
}

function Set-BuildJson($entries) {
  $json = [ordered]@{ OpenKnxContentType = "OpenKNX/ApplicationBuild"; OpenKnxFormatVersion = "v1.0.0"; devices = @($entries) }
  Set-TestFile "src/Test.build.json" ($json | ConvertTo-Json -Depth 10)
}

# openknx-build.json as prepare.py writes it
function New-Firmware($id, $no, $info) {
  $firmware = [ordered]@{}
  if ($id) { $firmware.deviceId = $id; $firmware.deviceName = "Device $id" }
  if ($no) { $firmware.deviceNo = $no }
  if ($info) { $firmware.info = $info }
  return $firmware
}

# $stub: pioEnv -> openknx-build.json to write, "exit1", "throw" or "nothing"
function Invoke-Project($stub, $kind) {
  Set-TestFile "stub.json" ($stub | ConvertTo-Json -Depth 10)
  $log = "$project/calls.txt"
  if (Test-Path $log) { Remove-Item $log }
  Push-Location $project
  try {
    $arguments = @("-NoProfile", "-ExecutionPolicy", "Bypass", "-File", "scripts/Build-Release.ps1")
    if ($kind) { $arguments += $kind }
    $output = (& powershell.exe $arguments | Out-String -Width 4096)
    $code = $LASTEXITCODE
  }
  finally { Pop-Location }
  $calls = @()
  if (Test-Path $log) { $calls = @(Get-Content $log -Encoding UTF8) }
  return @{ code = $code; output = $output; calls = $calls }
}

function Get-Call($env, $firmwareName, $productName, $fixed, $debug) {
  return "$env|$firmwareName|esp32-ip|$productName|$fixed|$debug"
}

try {
  Set-TestFile "lib/OGM-Common/scripts/build/OpenKNX-Build-Settings.ps1" ([System.IO.File]::ReadAllText("$common/scripts/build/OpenKNX-Build-Settings.ps1"))
  Set-TestFile "scripts/OpenKNX-Build-Settings.ps1" 'Return lib/OGM-Common/scripts/build/OpenKNX-Build-Settings.ps1 $args[0] "Test" "TestModule"'
  $buildRelease = @'
lib/OGM-Common/scripts/setup/reusable/Build-Hardware.ps1 $args[0]
if (!$?) { exit 1 }
Write-Host "POSTPROCESS"
exit 0
'@
  Set-TestFile "scripts/Build-Release.ps1" $buildRelease
  foreach ($name in @("Build-Hardware.ps1", "Build-ReleaseJson.ps1", "Build-FileName.ps1")) {
    if (Test-Path "$common/scripts/setup/reusable/$name") {
      Set-TestFile "lib/OGM-Common/scripts/setup/reusable/$name" ([System.IO.File]::ReadAllText("$common/scripts/setup/reusable/$name"))
    }
  }
  Set-TestFile "lib/OGM-Common/scripts/setup/reusable/Build-Step.ps1" @'
param (
  [switch]$DebugBuild,
  [switch]$FixedName,
  [Parameter(Mandatory = $true)][string]$pioEnv,
  [Parameter(Mandatory = $true)][string]$firmwareName,
  [Parameter(Mandatory = $true)][string]$featureSet,
  [string]$productName,
  [string]$ProjectDir
)
$product = if ($PSBoundParameters.ContainsKey("productName")) { $productName } else { "-" }
Add-Content -Path calls.txt -Value "$pioEnv|$firmwareName|$featureSet|$product|$([bool]$FixedName)|$([bool]$DebugBuild)" -Encoding UTF8
$behaviour = (Get-Content stub.json -Raw -Encoding UTF8 | ConvertFrom-Json).$pioEnv
if ($behaviour -is [string]) {
  if ($behaviour -eq "exit1") { exit 1 }
  if ($behaviour -eq "throw") { throw "stub failed" }
  exit 0
}
$null = New-Item -ItemType Directory -Force -Path ".pio/build/$pioEnv"
$behaviour | ConvertTo-Json | Set-Content -Path ".pio/build/$pioEnv/openknx-build.json" -Encoding UTF8
exit 0
'@
  $devices = @{ "REG1-Base" = "0x0400"; "REG1-Base-IP" = "0x0401"; "SHELLY-A" = "0x2501" }
  foreach ($id in $devices.Keys) {
    Set-TestFile "lib/OGM-HardwareConfig/devices/$id.json" (@{ id = $id; name = "Device $id"; no = $devices[$id] } | ConvertTo-Json)
  }
  Set-TestFile "lib/OGM-HardwareConfig/devices/schema.json" '{ "type": "object" }'

  # ----- the calls of Build-Step.ps1
  Set-BuildJson @(
    (New-Entry "release_A" @{ id = "SHELLY-A"; text = "f$([char]0x00FC)r T$([char]0x00FC)ren" })
    (New-Entry "release_WIFI" @{ no = "0x0400"; info = "WIFI" })
    (New-Entry "release_AUTO" @{ id = "REG1-Base"; info = "LAN" } @{ firmwareName = "[auto]" })
    (New-Entry "release_FIXED" @{ id = "REG1-Base-IP"; info = "X" } @{ firmwareName = "OpenKNX-Fixed"; productName = "My Product"; fixedName = $true })
    (New-Entry "release_NOTFIXED" @{ no = "0x2501"; info = "NF" } @{ fixedName = $false })
    (New-Entry "release_OWN" @{ id = "MY-DEVICE"; no = "0xF001"; name = "Mein Ger$([char]0x00E4)t" })
    (New-Entry "release_DEBUG_TEXT" @{ id = "SHELLY-A"; info = "D1" } @{ debugFor = "Beta" })
    (New-Entry "release_DEBUG_ARRAY" @{ id = "SHELLY-A"; info = "D2" } @{ debugFor = @("big", "BETA") })
    (New-Entry "release_DEBUG_OTHER" @{ id = "SHELLY-A"; info = "D3" } @{ debugFor = "Release" })
    (New-Entry "release_ONLY_TEXT" @{ id = "SHELLY-A"; info = "O1" } @{ onlyFor = "Big" })
    (New-Entry "release_ONLY_ARRAY" @{ id = "SHELLY-A"; info = "O2" } @{ onlyFor = @("Beta") })
    (New-Entry "release_ONLY_CASE" @{ id = "SHELLY-A"; info = "O3" } @{ onlyFor = @("beta", "Big") })
  )
  $stub = @{
    release_A = New-Firmware "SHELLY-A" "0x2501"
    release_WIFI = New-Firmware "REG1-Base" "0x400" "WIFI"
    release_AUTO = New-Firmware "REG1-Base" "0x0400" "LAN"
    release_FIXED = New-Firmware "REG1-Base-IP" "0x0401" "X"
    release_NOTFIXED = New-Firmware "SHELLY-A" "0x2501" "NF"
    release_OWN = New-Firmware "MY-DEVICE" "0xF001"
    release_DEBUG_TEXT = New-Firmware "SHELLY-A" "0x2501" "D1"
    release_DEBUG_ARRAY = New-Firmware "SHELLY-A" "0x2501" "D2"
    release_DEBUG_OTHER = New-Firmware "SHELLY-A" "0x2501" "D3"
    release_ONLY_TEXT = New-Firmware "SHELLY-A" "0x2501" "O1"
    release_ONLY_ARRAY = New-Firmware "SHELLY-A" "0x2501" "O2"
    release_ONLY_CASE = New-Firmware "SHELLY-A" "0x2501" "O3"
  }
  $expected = @(
    (Get-Call "release_A" "[auto]" "-" $false $false)
    (Get-Call "release_WIFI" "[auto]_WIFI" "-" $false $false)
    (Get-Call "release_AUTO" "[auto]_LAN" "-" $false $false)
    (Get-Call "release_FIXED" "OpenKNX-Fixed" "My Product" $true $false)
    (Get-Call "release_NOTFIXED" "[auto]_NF" "-" $false $false)
    (Get-Call "release_OWN" "[auto]" "-" $false $false)
    (Get-Call "release_DEBUG_TEXT" "[auto]_D1" "-" $false $true)
    (Get-Call "release_DEBUG_ARRAY" "[auto]_D2" "-" $false $true)
    (Get-Call "release_DEBUG_OTHER" "[auto]_D3" "-" $false $false)
    (Get-Call "release_ONLY_ARRAY" "[auto]_O2" "-" $false $false)
    (Get-Call "release_ONLY_CASE" "[auto]_O3" "-" $false $false)
  )
  $result = Invoke-Project $stub
  Test-That "without parameter the build kind is Beta: exit code 0" ($result.code -eq 0) $result.output
  Test-That "without parameter: calls of Build-Step.ps1 in the order of the JSON" (($result.calls -join "`n") -ceq ($expected -join "`n")) ($result.calls -join "`n")
  Test-That "a line with number, device and env before each build" ($result.output.Contains("[2/11] REG1-Base (release_WIFI)")) $result.output
  Test-That "the caller continues" ($result.output.Contains("POSTPROCESS")) $result.output

  $result = Invoke-Project $stub "Big"
  $built = ($result.calls | ForEach-Object { $_.Split("|")[0] }) -join " "
  Test-That "build kind Big: onlyFor as text and array, case is ignored" ($result.code -eq 0 -and $built -ceq "release_A release_WIFI release_AUTO release_FIXED release_NOTFIXED release_OWN release_DEBUG_TEXT release_DEBUG_ARRAY release_DEBUG_OTHER release_ONLY_TEXT release_ONLY_CASE") "$built`n$($result.output)"
  $debugBuilds = @($result.calls | Where-Object { $_.EndsWith("|True") } | ForEach-Object { $_.Split("|")[0] }) -join " "
  Test-That "build kind Big: debugFor" ($debugBuilds -ceq "release_DEBUG_ARRAY") ($result.calls -join "`n")

  Set-BuildJson (New-Entry "release_A" @{ id = "SHELLY-A" })
  $result = Invoke-Project @{ release_A = New-Firmware "SHELLY-A" "0x2501" }
  Test-That "a single entry" ($result.code -eq 0 -and $result.calls.Count -eq 1 -and $result.output.Contains("[1/1] SHELLY-A (release_A)")) $result.output

  # ----- the firmware does not match, or the build fails: nothing else is built
  Set-BuildJson @(
    (New-Entry "release_ONE" @{ id = "SHELLY-A"; info = "WIFI" })
    (New-Entry "release_TWO" @{ id = "REG1-Base" })
  )
  $second = New-Firmware "REG1-Base" "0x0400"
  function Test-Abort($name, $firmware, $texts) {
    $result = Invoke-Project @{ release_ONE = $firmware; release_TWO = $second }
    $missing = @($texts | Where-Object { !$result.output.Contains($_) })
    $ok = $result.code -eq 1 -and $result.calls.Count -eq 1 -and $missing.Count -eq 0 -and !$result.output.Contains("POSTPROCESS")
    Test-That $name $ok "exit $($result.code), $($result.calls.Count) call(s), missing: $($missing -join ', ')`n$($result.output)"
  }
  Test-Abort "other deviceId" (New-Firmware "SHELLY-B" "0x2501" "WIFI") @("SHELLY-A", "release_ONE", "deviceId", "expected 'SHELLY-A'", "found 'SHELLY-B'")
  Test-Abort "deviceId in other case" (New-Firmware "shelly-a" "0x2501" "WIFI") @("found 'shelly-a'")
  Test-Abort "other deviceNo" (New-Firmware "SHELLY-A" "0x2502" "WIFI") @("release_ONE", "deviceNo", "expected '0x2501'", "found '0x2502'")
  Test-Abort "no deviceNo" (New-Firmware "SHELLY-A" $null "WIFI") @("release_ONE", "expected '0x2501'", "found ''")
  Test-Abort "other info" (New-Firmware "SHELLY-A" "0x2501" "LAN") @("release_ONE", "info", "expected 'WIFI'", "found 'LAN'")
  Test-Abort "info in other case" (New-Firmware "SHELLY-A" "0x2501" "Wifi") @("found 'Wifi'")
  Test-Abort "no info" (New-Firmware "SHELLY-A" "0x2501") @("expected 'WIFI'", "found ''")
  Test-Abort "Build-Step.ps1 ends with 1" "exit1" @("release_ONE", "Build-Step.ps1 failed")
  Test-Abort "Build-Step.ps1 throws" "throw" @("release_ONE", "Build-Step.ps1 failed: stub failed")

  # a matching openknx-build.json of an earlier build must not count
  Set-TestFile ".pio/build/release_ONE/openknx-build.json" ((New-Firmware "SHELLY-A" "0x2501" "WIFI") | ConvertTo-Json)
  Test-Abort "no openknx-build.json of this build" "nothing" @("release_ONE", "openknx-build.json")

  # ----- errors before the first build
  function Test-NoBuild($name, $texts) {
    $result = Invoke-Project @{}
    $missing = @($texts | Where-Object { !$result.output.Contains($_) })
    $ok = $result.code -eq 1 -and $result.calls.Count -eq 0 -and $missing.Count -eq 0
    Test-That $name $ok "exit $($result.code), $($result.calls.Count) call(s), missing: $($missing -join ', ')`n$($result.output)"
  }
  Set-BuildJson (New-Entry "release_A" @{ id = "SHELLY-A" } @{ onlyFor = "Big" })
  Test-NoBuild "no entry for the build kind" @("Beta", "src/Test.build.json")
  Set-BuildJson @((New-Entry "release_A" @{ id = "SHELLY-A" }), (New-Entry "release_B" @{ id = "UNKNOWN" }))
  Test-NoBuild "id not registered and no no" @("UNKNOWN", "release_B")
  Set-TestFile "lib/OGM-HardwareConfig/devices/NO-NUMBER.json" '{ "id": "NO-NUMBER" }'
  Set-BuildJson (New-Entry "release_A" @{ id = "NO-NUMBER" })
  Test-NoBuild "registry entry without no" @("NO-NUMBER", "not found or without a valid no in")
  Set-BuildJson @((New-Entry "release_A" @{ id = "SHELLY-A" }), (New-Entry "release_B" @{ no = "0xF002" }))
  Test-NoBuild "no not registered and no id" @("0xF002", "release_B")
  Set-BuildJson @((New-Entry "release_A" @{ id = "SHELLY-A" }), (New-Entry "release_B" @{ id = "REG1-Base" } @{ firmwareName = "[auto]-WIFI" }))
  Test-NoBuild "bad firmwareName with [auto]" @("REG1-Base", "release_B", "[auto]-WIFI")
  Set-TestFile "src/Test.build.json" '{ "devices": ['
  Test-NoBuild "JSON is invalid" @("src/Test.build.json")
  Remove-Item "$project/src/Test.build.json"
  Test-NoBuild "JSON is missing" @("src/Test.build.json")

  # ----- the build kind comes from releaseName, projects override appRelease
  Set-BuildJson @(
    (New-Entry "release_ALL" @{ id = "SHELLY-A" })
    (New-Entry "release_BETA" @{ id = "REG1-Base" } @{ onlyFor = "Beta" })
    (New-Entry "release_RELEASE" @{ id = "REG1-Base-IP" } @{ onlyFor = "Release" })
    (New-Entry "release_DASH" @{ id = "REG1-Base"; info = "D" } @{ onlyFor = "IP-Big" })
  )
  $kindStub = @{
    release_ALL = New-Firmware "SHELLY-A" "0x2501"
    release_BETA = New-Firmware "REG1-Base" "0x0400"
    release_RELEASE = New-Firmware "REG1-Base-IP" "0x0401"
    release_DASH = New-Firmware "REG1-Base" "0x0400" "D"
  }
  function Test-Kind($name, $kind, $envs) {
    $result = Invoke-Project $kindStub $kind
    $built = ($result.calls | ForEach-Object { $_.Split("|")[0] }) -join " "
    Test-That $name ($result.code -eq 0 -and $built -ceq $envs) "$built`n$($result.output)"
  }
  $common_ = '$settings = lib/OGM-Common/scripts/build/OpenKNX-Build-Settings.ps1 $args[0] "Test"'
  # like OAM-EnoceanGateway
  Set-TestFile "scripts/OpenKNX-Build-Settings.ps1" "$common_`n`$settings.appRelease = `"Release`"`nReturn `$settings"
  Test-Kind "appRelease always Release, without parameter: Beta" $null "release_ALL release_BETA"
  Test-Kind "appRelease always Release, parameter Release" "Release" "release_ALL release_RELEASE"
  Test-Kind "appRelease always Release, parameter Beta" "Beta" "release_ALL release_BETA"
  # like OAM-ModbusGateway
  $modbus = @'
if ($args[0]) { $settings.appRelease = $args[0]; $settings.releaseName = "$($settings.sourceName)-$($args[0])" }
else { $settings.appRelease = "Release"; $settings.releaseName = "$($settings.sourceName)" }
Return $settings
'@
  Set-TestFile "scripts/OpenKNX-Build-Settings.ps1" "$common_`n$modbus"
  Test-Kind "appRelease Release without parameter: Beta" $null "release_ALL release_BETA"
  Test-Kind "appRelease overridden, parameter Release" "Release" "release_ALL release_RELEASE"
  Test-Kind "a build kind with '-'" "IP-Big" "release_ALL release_DASH"
  foreach ($releaseName in @('"Other"', '"Testing"', '"Test-"', '$null')) {
    Set-TestFile "scripts/OpenKNX-Build-Settings.ps1" "$common_`n`$settings.releaseName = $releaseName`nReturn `$settings"
    Test-NoBuild "releaseName $releaseName does not name an XML of Test" @("releaseName")
  }
  Set-TestFile "scripts/OpenKNX-Build-Settings.ps1" 'Return lib/OGM-Common/scripts/build/OpenKNX-Build-Settings.ps1 $args[0] "Test" "TestModule"'

  # ----- two entries with the same target would overwrite each other
  $fixed = @{ firmwareName = "firmware-Same" }
  Set-BuildJson @((New-Entry "release_A" @{ id = "SHELLY-A" } $fixed), (New-Entry "release_B" @{ id = "REG1-Base" } @{ firmwareName = "firmware-same" }))
  Test-NoBuild "same fixed firmwareName" @("SHELLY-A", "release_A", "REG1-Base", "release_B", "release/Firmware/same")
  Set-BuildJson @((New-Entry "release_A" @{ id = "SHELLY-A" } $fixed), (New-Entry "release_B" @{ id = "REG1-Base" } @{ firmwareName = "firmware-Same"; productName = "SAME" }))
  Test-NoBuild "productName equal to the directory of another fixed firmwareName" @("release_A", "release_B")
  Set-BuildJson @((New-Entry "release_A" @{ id = "SHELLY-A" } @{ firmwareName = "firmware-One"; productName = "Same" }), (New-Entry "release_B" @{ id = "REG1-Base" } @{ firmwareName = "firmware-Two"; productName = "same" }))
  Test-NoBuild "same productName with different firmwareName" @("SHELLY-A", "release_A", "REG1-Base", "release_B", "release/Firmware/same")
  Set-BuildJson @((New-Entry "release_A" @{ id = "SHELLY-A"; info = "X" } @{ productName = "Same" }), (New-Entry "release_B" @{ id = "SHELLY-A"; info = "Y" } @{ productName = "Same" }))
  Test-NoBuild "[auto] twice with the same productName and different info" @("release_A", "release_B", "release/Firmware/Same")
  Set-BuildJson @((New-Entry "release_A" @{ id = "SHELLY-A"; info = "X" }), (New-Entry "release_B" @{ no = "0x2501"; info = "X" }))
  Test-NoBuild "same device and info with [auto]" @("SHELLY-A", "release_A", "release_B")
  Set-BuildJson @(
    (New-Entry "release_A" @{ id = "SHELLY-A" } @{ firmwareName = "firmware-Same"; productName = "One" })
    (New-Entry "release_B" @{ id = "REG1-Base" } @{ firmwareName = "firmware-Same"; productName = "Two" })
  )
  $result = Invoke-Project @{ release_A = New-Firmware "SHELLY-A" "0x2501"; release_B = New-Firmware "REG1-Base" "0x0400" }
  Test-That "same firmwareName in other directories" ($result.code -eq 0 -and $result.calls.Count -eq 2) $result.output

  # ----- Build-ReleaseJson.ps1 Check
  function Invoke-Check {
    Push-Location $project
    try { return (& powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$reusable/Build-ReleaseJson.ps1" Check | Out-String -Width 4096) }
    finally { Pop-Location }
  }
  function Get-Warnings($output) { return @($output -split "`r?`n" | Where-Object { $_.StartsWith("WARNING") }) }

  Set-BuildJson (New-Entry "release_A" @{ id = "SHELLY-A" } @{ firmwareName = "OpenKNX-Fixed" })
  $output = Invoke-Check
  $warnings = @(Get-Warnings $output)
  Test-That "Check: fixed firmwareName of the build JSON" ($warnings.Count -eq 1 -and $warnings[0].Contains("SHELLY-A") -and $warnings[0].Contains("release_A") -and $warnings[0].Contains("OpenKNX-Fixed")) $output

  Set-BuildJson (New-Entry "release_A" @{ id = "SHELLY-A" } @{ firmwareName = "OpenKNX-Fixed"; fixedName = $true })
  $output = Invoke-Check
  Test-That "Check: fixed firmwareName with fixedName" (@(Get-Warnings $output).Count -eq 0) $output

  Set-BuildJson @(
    (New-Entry "release_A" @{ no = "0x2501" } @{ productName = "My Product" })
    (New-Entry "release_B" @{ id = "REG1-Base" } @{ firmwareName = "[auto]" })
    (New-Entry "release_C" @{ id = "REG1-Base-IP" } @{ onlyFor = "Big" })
  )
  $output = Invoke-Check
  $warnings = @(Get-Warnings $output)
  Test-That "Check: fixed productName, entry without id" ($warnings.Count -eq 1 -and $warnings[0].Contains("0x2501") -and $warnings[0].Contains("release_A") -and $warnings[0].Contains("My Product")) $output

  Set-BuildJson (New-Entry "release_A" @{ id = "SHELLY-A" } @{ firmwareName = "OpenKNX-Fixed" })
  Set-TestFile "scripts/Build-Release.ps1" "# lib/OGM-Common/scripts/setup/reusable/Build-Hardware.ps1 `$args[0]`r`nlib/OGM-Common/scripts/setup/reusable/Build-Step.ps1 release_X OpenKNX-X esp32-ip`r`n"
  $output = Invoke-Check
  $warnings = @(Get-Warnings $output)
  Test-That "Check: without a call of Build-Hardware.ps1 only the Build-Step.ps1 calls count" ($warnings.Count -eq 1 -and $warnings[0].Contains("line 2 (release_X)")) $output
}
finally {
  if (Test-Path -LiteralPath $project) { Remove-Item -LiteralPath $project -Recurse -Force }
}

if ($fails) { Write-Host "$fails test(s) FAILED" -ForegroundColor Red; exit 1 }
Write-Host "all ok"
exit 0
