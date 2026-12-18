# Offline tests. No system commands are called by the simulated restart.
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '../Intel-PTT-Check.ps1')
function Assert-Check($Condition, $Label) {
    if (!$Condition) { throw "Failed: $Label" }
    Write-Output "PASS $Label"
}
Assert-Check ((Read-Flag "-Ready For Attestation: True" "Ready For Attestation") -eq 'True') 'English output'
Assert-Check ((Read-Flag "Unknown" "Ready For Attestation") -eq 'Unknown') 'Unrecognized output'
$sample = [pscustomobject]@{
    IntelTPM=$true; TPMReady=$true; SecureBoot=$true; AttestationReady='False'
    AttestationCapable='False'; EKWarning=$true; EKPresent=$true; ManufacturerCerts=0
    AdditionalCerts=0; IntelService='Running'; IntelBundle='Unavailable or unreadable'
}
Assert-Check (Test-Match $sample) 'Original symptoms'
foreach ($key in 'IntelTPM','TPMReady','SecureBoot','AttestationReady','AttestationCapable','EKWarning','EKPresent','ManufacturerCerts','AdditionalCerts','IntelService') {
    $copy = $sample.PSObject.Copy()
    $copy.$key = 'Unknown'
    Assert-Check (!(Test-Match $copy)) "Block unknown $key"
}
$copy=$sample.PSObject.Copy()
$copy.ManufacturerCerts=1
Assert-Check (!(Test-Match $copy)) 'Block existing manufacturer certificate'
$copy=$sample.PSObject.Copy()
$copy.IntelTPM=$false
Assert-Check (!(Test-Match $copy)) 'Block non-Intel'
$copy=$sample.PSObject.Copy()
$copy.IntelService='Stopped'
Assert-Check (!(Test-Match $copy)) 'Block stopped service'
$healthy=$sample.PSObject.Copy()
$healthy.AttestationReady='True'
$healthy.AttestationCapable='True'
$healthy.ManufacturerCerts=1
$healthy.EKWarning=$false
Assert-Check ((Get-Advice $healthy) -match 'Windows reports ready') 'Readiness advice'
function Assert-Administrator {}
function Get-Snapshot { return $script:fixture }
function Start-Sleep { param($Seconds) }
function Restart-Service {
    param($Name,$ErrorAction)
    if ($Name -ne 'Intel(R) TPM Provisioning Service') { throw 'Unexpected service' }
    $script:calls++
    $script:fixture=$healthy
}
function Read-Host { param($Prompt) return $script:response }
function Out-File { param($LiteralPath,[switch]$NoClobber,$Encoding,[Parameter(ValueFromPipeline)]$json) process { $script:record=$json } }
$script:fixture=$sample
$script:response='RESTART'
$script:calls=0
Invoke-Check *> $null
Assert-Check ($calls -eq 0) 'Read-only default'
$RestartIntelService=$true
$script:response='no'
Invoke-Check *> $null
Assert-Check ($calls -eq 0) 'Reject missing confirmation'
$script:response='RESTART'
$SaveReport=$true
# Supply a nonempty report directory even on a headless test host.
function Join-Path { param([AllowEmptyString()]$Path,$ChildPath) return $ChildPath }
Invoke-Check *> $null
Assert-Check ($calls -eq 1) 'One confirmed restart'
$parsed=$record | ConvertFrom-Json
Assert-Check ($parsed.Before.ManufacturerCerts -eq 0 -and $parsed.After.ManufacturerCerts -eq 1) 'Before/after report'
Invoke-Check *> $null
Assert-Check ($calls -eq 1) 'Skip healthy machine'
