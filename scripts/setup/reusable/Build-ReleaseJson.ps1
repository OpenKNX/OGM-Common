# This script maintains release/data/openknx-release.json, a machine readable
# description of the release next to content.xml. It is called in three steps:
#    Build-ReleaseJson.ps1 Init -AppRelease <appRelease> -EtsXml <src/xml-file>
#        from Build-Release-Preprocess.ps1, creates the file
#    Build-ReleaseJson.ps1 AddProduct -PioEnv <pio-environment> -ProductName <product-name> ...
#        from Build-Step.ps1, appends one firmware build to "firmwares"
#    Build-ReleaseJson.ps1 Finish -Version <app-version> [-EtsXml <src/xml-file>]
#        from Build-Release-Postprocess.ps1, adds appId, version and build time
#    Build-ReleaseJson.ps1 Summary
#        last call of Build-Release-Postprocess.ps1, shows all messages of Init, AddProduct and Finish
#        again in one block, so they are not lost in the build output
#    Build-ReleaseJson.ps1 Check [-EtsXml <src/xml-file>]
#        started by the developer, runs the checks of Init without a build and writes nothing:
#        for the given xml or every xml in src/ with op:ETS, AppId from op:ETS; ends with the number
#        of messages and a note on the checks that only the release build can do
#
# A release always belongs to one variant, identified by its AppId (MAIN_OpenKnxId << 8 |
# MAIN_ApplicationNumber in include/knxprod.h). A variant has a type ("release" or "dev") and
# is shown like in the ETS as ProductName + BuildSuffixText; buildSuffixText is taken from op:ETS
# of the ETS xml. Beta is not a variant but the state of a version, marked by ApplicationName
# ending with "-Beta" in op:ETS.
#
# The applications are maintained centrally in OGM-HardwareConfig and read from the submodule
# lib/OGM-HardwareConfig/applications/ (one file per application, checked there by CI), never from
# the network. The application whose variants contain the AppId is embedded as "application"
# (without the header and without variants; if the AppId is in several applications, the one
# without supersededBy) and the type is taken from its variant, i.e.
#    "repo": "https://github.com/OpenKNX/OAM-RaumController", "name": "RaumController", ...
#    "variants": { "0xA012": { "type": "release" }, "0xA011": { "type": "dev" } }
# Without an entry there is no "application": productName is taken from op:ETS and the type from
# BuildSuffix (ending with "-Dev" = dev, otherwise release), or from -AppRelease if op:ETS is not
# readable.
#
# Binaries should be named <name>_<deviceId>[_<info>] (name of the application, DEVICE_ID; <info> is
# optional for the variant Release and ends with the variant name, BuildSuffix without "-", otherwise,
# e.g. Meter_REG1-Base, Meter_REG1-Base_Dev). Finish reports other names as NOTE, one per firmware.
#
# Problems are reported as ERROR (op:ETS not readable, the file has no beta and buildSuffixText),
# WARNING (data is written, but without application data or contradicting op:ETS or the rules) or
# NOTE (expected gap, e.g. an older OGM-HardwareConfig). This script never fails a build. Init, AddProduct
# and Finish also collect their messages in .pio/openknx-release.log (Init starts it anew) for Summary.
#
# This file does not require any changes and is project-independent.

param (
  [Parameter(Mandatory = $true, Position = 0)]
  [ValidateSet("Init", "AddProduct", "Finish", "Summary", "Check")]
  [string]$Step,

  # Init, Check (EtsXml also Finish)
  [string]$AppRelease,
  [string]$EtsXml,

  # AddProduct
  [string]$PioEnv,
  [string]$ProductName,
  [string]$Processor,
  [string]$FeatureSet,
  [string]$FirmwareDir,
  [string]$FirmwareName,
  [string]$OtaName,
  [switch]$WithIP,
  [switch]$WithTP,

  # Finish
  [string]$Version,

  [string]$ProjectDir
)

$ErrorActionPreference = "Stop"

$releaseJson = "release/data/openknx-release.json"
$buildInfo = ".pio/build/$PioEnv/openknx-build.json"
$knxprodHeader = "include/knxprod.h"
$appsDir = "lib/OGM-HardwareConfig/applications"
$devicesDir = "lib/OGM-HardwareConfig/devices"
$srcDir = "src"
$messageLog = ".pio/openknx-release.log"
if (![string]::IsNullOrEmpty($ProjectDir)) {
  $releaseJson = Join-Path $ProjectDir $releaseJson
  $buildInfo = Join-Path $ProjectDir $buildInfo
  $knxprodHeader = Join-Path $ProjectDir $knxprodHeader
  $appsDir = Join-Path $ProjectDir $appsDir
  $devicesDir = Join-Path $ProjectDir $devicesDir
  $srcDir = Join-Path $ProjectDir $srcDir
  $messageLog = Join-Path $ProjectDir $messageLog
  if (![string]::IsNullOrEmpty($EtsXml)) { $EtsXml = Join-Path $ProjectDir $EtsXml }
}
$appIdSource = $knxprodHeader
$messageCount = 0

# shows a message and, except in Check, appends it to $messageLog for Summary
function Write-Message($level, $text, $color) {
  $script:messageCount++
  if ($color) { Write-Host "${level}: $text" -ForegroundColor $color } else { Write-Host "${level}: $text" }
  if ($Step -ne "Check") {
    try { Add-Content -Path $messageLog -Value "${level}: $text" -Encoding UTF8 } catch { }
  }
}

function Write-Note($text) {
  Write-Message "NOTE" $text
}

function Write-Warn($text) {
  Write-Message "WARNING" $text "Yellow"
}

function Write-Err($text) {
  Write-Message "ERROR" $text "Red"
}

function Read-ReleaseJson {
  return Get-Content -Path $releaseJson -Raw -Encoding UTF8 | ConvertFrom-Json
}

function Write-ReleaseJson($content) {
  # UTF-8 without BOM, independent of the PowerShell version
  $path = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($releaseJson)
  $text = ($content | ConvertTo-Json -Depth 10) + "`n"
  [System.IO.File]::WriteAllText($path, $text, [System.Text.UTF8Encoding]::new($false))
}

# returns the numeric value of a #define from include/knxprod.h or $null
function Get-KnxprodDefine($name) {
  if (Test-Path -Path $knxprodHeader -PathType Leaf) {
    $line = Select-String -Path $knxprodHeader -Pattern "#define $name " | Select-Object -First 1
    if ($line) { return [int]$line.ToString().Split()[-1] }
  }
  return $null
}

# returns a number of op:ETS like "0xA0" or "192", $null if not set
function Get-EtsNumber($ets, $name) {
  $value = Get-EtsValue $ets $name
  if ([string]::IsNullOrEmpty($value)) { return $null }
  if ($value.StartsWith("0x", [System.StringComparison]::OrdinalIgnoreCase)) { return [Convert]::ToInt32($value.Substring(2), 16) }
  return [int]$value
}

# returns the AppId (OpenKnxId << 8 | ApplicationNumber) from include/knxprod.h, for Check from op:ETS, or $null
function Get-AppId($ets) {
  if ($Step -eq "Check") {
    $openKnxId = Get-EtsNumber $ets "OpenKnxId"
    $appNumber = Get-EtsNumber $ets "ApplicationNumber"
  }
  else {
    $openKnxId = Get-KnxprodDefine "MAIN_OpenKnxId"
    $appNumber = Get-KnxprodDefine "MAIN_ApplicationNumber"
  }
  if ($null -eq $openKnxId -or $null -eq $appNumber) { return $null }
  return ($openKnxId -shl 8) -bor $appNumber
}

# returns the attributes of op:ETS from the ETS xml as hashtable or $null
function Get-EtsAttributes {
  if ([string]::IsNullOrEmpty($EtsXml) -or !(Test-Path -Path $EtsXml -PathType Leaf)) { return $null }
  $xml = New-Object System.Xml.XmlDocument
  $xml.Load($ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($EtsXml))
  $ns = New-Object System.Xml.XmlNamespaceManager($xml.NameTable)
  $ns.AddNamespace("op", "http://github.com/OpenKNX/OpenKNXproducer")
  $node = $xml.SelectSingleNode("//op:ETS", $ns)
  if ($null -eq $node) { return $null }
  $result = @{}
  foreach ($attribute in $node.Attributes) { $result[$attribute.Name] = $attribute.Value }
  return $result
}

# returns an attribute of op:ETS, "" if not set, $null if op:ETS is unknown or the value is a placeholder
function Get-EtsValue($ets, $name) {
  if ($null -eq $ets) { return $null }
  $value = $ets[$name]
  if ($null -eq $value) { return "" }
  if ($value.Contains("%")) { return $null }
  return $value
}

# returns the type derived from a BuildSuffix or appRelease: ending with "dev" = dev, otherwise release
function Get-TypeOf($text) {
  if ($text.EndsWith("dev", [System.StringComparison]::OrdinalIgnoreCase)) { return "dev" }
  return "release"
}

# returns $true if ApplicationName of op:ETS (default ProductName) ends with "-Beta", $null if unknown
function Get-BetaState($ets) {
  $applicationName = Get-EtsValue $ets "ApplicationName"
  if ($applicationName -eq "") { $applicationName = Get-EtsValue $ets "ProductName" }
  if ([string]::IsNullOrEmpty($applicationName)) { return $null }
  return $applicationName.EndsWith("-Beta", [System.StringComparison]::OrdinalIgnoreCase)
}

# returns the applications with variants of lib/OGM-HardwareConfig/applications/ as
# @{ file; app }, read once
function Get-Applications {
  if ($null -eq $script:applications) {
    $script:applications = @()
    foreach ($file in Get-ChildItem -Path $appsDir -Filter "*.json" | Where-Object { $_.Name -ne "schema.json" }) {
      try { $data = Get-Content -Path $file.FullName -Raw -Encoding UTF8 | ConvertFrom-Json }
      catch { Write-Warn "$appsDir/$($file.Name) is no valid JSON and is ignored"; continue }
      if ($data.variants) { $script:applications += @{ file = "$appsDir/$($file.Name)"; app = $data } }
    }
  }
  return $script:applications
}

# returns @{ type; application } for the application whose variants contain the AppId, or $null
# after a warning (A2); reports deviations from op:ETS as warnings (P1, P8)
function Get-AppVariant($ets) {
  $appId = Get-AppId $ets
  if ($null -eq $appId) {
    Write-Warn "OpenKnxId/ApplicationNumber not found in $appIdSource, openknx-release.json gets no application data"
    return $null
  }
  $appIdText = "0x{0:X4}" -f $appId
  $found = @(Get-Applications | Where-Object { $null -ne $_.app.variants.PSObject.Properties[$appIdText] })
  if ($found.Count -eq 0) {
    $text = "AppId $appIdText from $appIdSource is not registered in $appsDir, openknx-release.json gets no application data"
    if (($appId -shr 8) -eq 0xAF) { Write-Note $text } else { Write-Warn $text }
    return $null
  }
  $selected = @($found | Where-Object { !$_.app.supersededBy })[0]
  if ($null -eq $selected) { $selected = $found[0] }
  $app = $selected.app
  $variantType = $app.variants.$appIdText.type
  if (@("release", "dev") -cnotcontains $variantType) {
    Write-Warn "type '$variantType' of variant $appIdText in $($selected.file) is not release or dev, openknx-release.json gets no application data"
    return $null
  }

  # application data: everything but the header and the variants
  $application = [ordered]@{}
  foreach ($property in $app.PSObject.Properties) {
    if (@('$schema', 'OpenKnxContentType', 'OpenKnxFormatVersion', 'variants') -notcontains $property.Name) {
      $application[$property.Name] = $property.Value
    }
  }

  # ETS shows ProductName with BuildSuffixText; BuildSuffix ends with "-Dev" exactly for type dev
  $productName = Get-EtsValue $ets "ProductName"
  if ($productName -and $productName -cne $app.productName) {
    Write-Warn "ProductName '$productName' in $EtsXml differs from productName '$($app.productName)' in $($selected.file)"
  }
  $buildSuffix = Get-EtsValue $ets "BuildSuffix"
  if ($null -ne $buildSuffix -and (Get-TypeOf $buildSuffix) -ne $variantType) {
    Write-Warn "BuildSuffix '$buildSuffix' in $EtsXml does not match type '$variantType' of variant $appIdText in $($selected.file): it ends with '-Dev' exactly for type dev"
  }
  return @{ type = $variantType; application = $application }
}

# reads op:ETS of $EtsXml and the applications, checks them and returns the content of openknx-release.json
function New-Release {
  $ets = $null
  $etsError = ""
  try { $ets = Get-EtsAttributes }
  catch { $etsError = ": $_" }
  if ($null -eq $ets) { Write-Err "op:ETS in '$EtsXml' could not be read$etsError, openknx-release.json gets no beta and buildSuffixText" }
  $variant = $null
  if (Test-Path -Path $appsDir -PathType Container) {
    try { $variant = Get-AppVariant $ets }
    catch { $variant = $null; Write-Warn "$appsDir could not be evaluated, openknx-release.json gets no application data: $_" }
  }
  $release = [ordered]@{ OpenKnxContentType = "OpenKNX/Release"; OpenKnxFormatVersion = "v1.0.0" }
  if ($null -eq $variant) {
    $productName = Get-EtsValue $ets "ProductName"
    if ($productName) { $release.productName = $productName }
  }
  $buildSuffix = Get-EtsValue $ets "BuildSuffix"
  if ($buildSuffix -ieq "-Beta") {
    Write-Warn "BuildSuffix '-Beta' in ${EtsXml}: beta is not a variant. Mark a beta version by ApplicationName ending with '-Beta' in op:ETS; mark a separate variant (own AppId) by BuildSuffix '-Dev' or its type in $appsDir, otherwise it gets type release"
  }
  if ($variant) { $release.type = $variant.type }
  elseif ($null -ne $buildSuffix) { $release.type = Get-TypeOf $buildSuffix }
  else { $release.type = Get-TypeOf "$AppRelease" }
  $buildSuffixText = Get-EtsValue $ets "BuildSuffixText"
  if ($buildSuffixText) { $release.buildSuffixText = $buildSuffixText }  # empty: no suffix, field omitted
  $beta = Get-BetaState $ets
  if ($null -ne $beta) { $release.beta = $beta }
  if ($variant) { $release.application = $variant.application }
  $release.firmwares = @()
  return $release
}

# NOTE per firmware whose name does not follow <name>_<deviceId>[_<info>], with the expected name;
# needs application, op:ETS and deviceId
function Test-BinaryNames($release) {
  if ($null -eq $release.application) { return }
  $ets = $null
  try { $ets = Get-EtsAttributes } catch { }
  $buildSuffix = Get-EtsValue $ets "BuildSuffix"
  if ($null -eq $buildSuffix) { return }
  $variantName = $buildSuffix.TrimStart("-")
  $info = if ($variantName) { "_([A-Za-z0-9-]+-)?$([regex]::Escape($variantName))" } else { "(_[A-Za-z0-9-]+)?" }
  foreach ($firmware in @($release.firmwares | Where-Object { $_.deviceId })) {
    $expected = "$($release.application.name)_$($firmware.deviceId)"
    if ($firmware.name -cnotmatch "^$([regex]::Escape($expected))$info$") {
      if ($variantName) { $expected += "_$variantName" }
      Write-Note "firmware name '$($firmware.name)' should be '$expected'"
    }
  }
}

try {
  switch ($Step) {
    "Init" {
      $null = New-Item -ItemType Directory -Force -Path (Split-Path $messageLog)
      if (Test-Path -Path $messageLog -PathType Leaf) { Remove-Item -Path $messageLog }
      if (!(Test-Path -Path $appsDir -PathType Container)) {
        Write-Note "$appsDir not found (older OGM-HardwareConfig), openknx-release.json gets no application data"
      }
      Write-ReleaseJson (New-Release)
      if (!(Test-Path -Path $devicesDir -PathType Container)) {
        Write-Note "$devicesDir not found (older OGM-HardwareConfig), the DEVICE_IDs of the firmwares are not checked"
      }
      Write-Host "Created $releaseJson" -ForegroundColor Blue
    }
    "AddProduct" {
      $product = [ordered]@{ name = $ProductName }
      # device identity as resolved by scripts/pio/prepare.py during the firmware build
      if (Test-Path -Path $buildInfo -PathType Leaf) {
        $info = Get-Content -Path $buildInfo -Raw -Encoding UTF8 | ConvertFrom-Json
        if ($info.deviceId) { $product.deviceId = $info.deviceId }
        if ($info.deviceName) { $product.deviceName = $info.deviceName }
        if ($info.deviceNo) { $product.deviceNo = $info.deviceNo }
      }
      if (!$product.Contains("deviceId")) {
        Write-Warn "no DEVICE_ID known for $PioEnv, $ProductName is listed without deviceId in $releaseJson"
      }
      elseif ((Test-Path -Path $devicesDir -PathType Container) -and !(Test-Path -Path (Join-Path $devicesDir "$($product.deviceId).json") -PathType Leaf)) {
        Write-Warn "DEVICE_ID '$($product.deviceId)' of $ProductName ($PioEnv) is not registered in $devicesDir"
      }
      $product.processor = $Processor
      $product.featureSet = $FeatureSet
      $upload = @("usb")
      if ($WithIP) { $upload += "ota" }
      if ($WithTP) { $upload += "knx" }
      $product.upload = $upload
      $product.firmware = "$FirmwareDir/$FirmwareName"
      if ($WithIP) { $product.ota = "$FirmwareDir/$OtaName" }
      $release = Read-ReleaseJson
      $release.firmwares = @($release.firmwares) + @($product)
      Write-ReleaseJson $release
    }
    "Finish" {
      $json = Read-ReleaseJson
      $release = [ordered]@{ OpenKnxContentType = $json.OpenKnxContentType; OpenKnxFormatVersion = $json.OpenKnxFormatVersion }
      $appId = Get-AppId
      if ($null -ne $appId) {
        $release.appId = "0x{0:X4}" -f $appId
      }
      else {
        Write-Warn "MAIN_OpenKnxId/MAIN_ApplicationNumber not found in $knxprodHeader, $releaseJson has no appId"
      }
      foreach ($field in @("productName", "type", "buildSuffixText", "beta")) {
        if ($null -ne $json.$field) { $release.$field = $json.$field }
      }
      $release.version = $Version
      $release.built = [DateTime]::UtcNow.ToString("yyyy-MM-ddTHH:mm:ssZ")
      if ($null -ne $json.application) { $release.application = $json.application }
      $release.firmwares = @($json.firmwares)
      Test-BinaryNames $release
      Write-ReleaseJson $release
      Write-Host "Finished $releaseJson" -ForegroundColor Blue
    }
    "Summary" {
      $lines = @()
      if (Test-Path -Path $messageLog -PathType Leaf) {
        $lines = @(Get-Content -Path $messageLog -Encoding UTF8 | Where-Object { $_ })
      }
      Write-Host ""
      if ($lines.Count -eq 0) {
        Write-Host "openknx-release.json: no messages" -ForegroundColor Green
      }
      else {
        Write-Host "openknx-release.json: $($lines.Count) message(s), also in $($messageLog):" -ForegroundColor Yellow
        foreach ($line in $lines) {
          if ($line.StartsWith("ERROR")) { Write-Host "  $line" -ForegroundColor Red }
          elseif ($line.StartsWith("WARNING")) { Write-Host "  $line" -ForegroundColor Yellow }
          else { Write-Host "  $line" }
        }
      }
    }
    "Check" {
      $xmlFiles = @($EtsXml)
      if ([string]::IsNullOrEmpty($EtsXml)) {
        $xmlFiles = @(Get-ChildItem -Path $srcDir -Filter "*.xml" -ErrorAction SilentlyContinue | Where-Object { Select-String -Path $_.FullName -Pattern "<op:ETS" -Quiet } | ForEach-Object { "$srcDir/$($_.Name)" })
        if ($xmlFiles.Count -eq 0) { Write-Note "no xml with op:ETS found in $srcDir" }
      }
      if (!(Test-Path -Path $appsDir -PathType Container)) {
        Write-Note "$appsDir not found (older OGM-HardwareConfig), only BuildSuffix '-Beta' is checked"
      }
      foreach ($xmlFile in $xmlFiles) {
        $EtsXml = $xmlFile
        $appIdSource = "op:ETS of $EtsXml"
        Write-Host "Checking $EtsXml" -ForegroundColor Blue
        $null = New-Release
      }
      Write-Host ""
      if ($messageCount -eq 0) { Write-Host "Check: no messages" -ForegroundColor Green }
      else { Write-Host "Check: $messageCount message(s)" -ForegroundColor Yellow }
      Write-Host "Only the release build checks the DEVICE_IDs of the firmwares and the firmware names (<name>_<deviceId>[_<info>]), as they need the build."
    }
  }
}
catch {
  Write-Warn "$Step of $releaseJson failed: $_"
}
