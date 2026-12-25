# This script provides ConvertTo-FileName and has to be dot-sourced. It is used by Build-Step.ps1
# (firmware name "[auto]") and Build-ReleaseJson.ps1 (check of these names).
#
# Keep this file pure ASCII: Windows PowerShell 5.1 reads scripts without BOM in the system codepage.
#
# This file does not require any changes and is project-independent.

# returns a human readable name (e.g. DEVICE_NAME) in a form usable as file and directory name:
# german umlauts are written as two letters, a trailing + or - becomes -Plus or -Minus, "." becomes "_",
# everything else but letters, digits and "_" becomes "-" (several in a row become one)
function ConvertTo-FileName([string]$text) {
  $result = $text.Trim().Normalize([System.Text.NormalizationForm]::FormC)
  # [string]::Replace is case sensitive
  $result = $result.Replace([string][char]0x00E4, "ae").Replace([string][char]0x00F6, "oe").Replace([string][char]0x00FC, "ue")
  $result = $result.Replace([string][char]0x00C4, "Ae").Replace([string][char]0x00D6, "Oe").Replace([string][char]0x00DC, "Ue")
  $result = $result.Replace([string][char]0x00DF, "ss")
  $result = $result -creplace '\+$', '-Plus' -creplace '-$', '-Minus'
  $result = $result.Replace(".", "_")
  return ($result -creplace '[^A-Za-z0-9_]+', '-').Trim('-')
}
