#requires -Version 5.1
[CmdletBinding()]
param([switch]$RestartIntelService, [switch]$SaveReport)

$ErrorActionPreference = 'Stop'
$serviceName = 'Intel(R) TPM Provisioning Service'
$versionLabel = 'Intel PTT Check 0.1.0'

function Read-Bundle([string]$Path) {
    $certs = [regex]::Matches([IO.File]::ReadAllText($Path), '(?s)-----BEGIN CERTIFICATE-----(.*?)-----END CERTIFICATE-----')
    if (!$certs.Count) { throw 'No PEM certificates' }
    $found = $false
    $hash = [Security.Cryptography.SHA256]::Create()
    try {
        foreach ($m in $certs) {
            $bytes = [Convert]::FromBase64String($m.Groups[1].Value)
            $cert = [Security.Cryptography.X509Certificates.X509Certificate2]::new($bytes)
            try {
                $digest = [BitConverter]::ToString($hash.ComputeHash($cert.RawData)).Replace('-','')
                if ($digest -eq '7BB647A62AEEAC88BF257AA522D01FFEA395E0AB45C73F93F65654EC38F25A06') { $found = $true }
            } finally { $cert.Dispose() }
        }
    } finally { $hash.Dispose() }
    return "$($certs.Count) certificates / Sectigo Server R46 present = $found"
}

function Read-Flag([string]$Data,[string]$Label) {
    if ($Data -match ('(?im)^\s*-?\s*' + [regex]::Escape($Label) + '\s*:\s*(True|False)\s*$')) {
        return $Matches[1]
    }
    return 'Unknown'
}

function Get-Snapshot {
    # Only fixed labels, flags and counts leave this function. Never export raw TPM output.
    $s = [ordered]@{
        IntelTPM='Unknown'; TPMReady='Unknown'; SecureBoot='Unknown'
        AttestationReady='Unknown'; AttestationCapable='Unknown'; EKWarning='Unknown'
        EKPresent='Unknown'; ManufacturerCerts='Unknown'; AdditionalCerts='Unknown'
        IntelService='Unavailable'; IntelBundle='Unavailable or unreadable'
    }
    try {
        $t = Get-Tpm -ErrorAction Stop
        $s.IntelTPM = ($t.ManufacturerIdTxt.Trim() -eq 'INTC')
        $s.TPMReady = [bool]$t.TpmReady
    } catch {}
    try { $s.SecureBoot = Confirm-SecureBootUEFI -ErrorAction Stop } catch {}
    try {
        $data = & "$env:SystemRoot\System32\tpmtool.exe" getdeviceinformation 2>$null
        if ($LASTEXITCODE -eq 0 -and $data) {
            $raw = $data -join [Environment]::NewLine
            $s.AttestationReady = Read-Flag $raw 'Ready For Attestation'
            $s.AttestationCapable = Read-Flag $raw 'Is Capable For Attestation'
            if ($raw -match '\bINFORMATION_EK_CERTIFICATE\b') { $s.EKWarning = $true }
            elseif ($s.AttestationReady -ne 'Unknown') { $s.EKWarning = $false }
        }
    } catch {}
    try {
        $ek = Get-TpmEndorsementKeyInfo -ErrorAction Stop
        if ($null -ne $ek) {
            $s.EKPresent = [bool]$ek.IsPresent
            $s.ManufacturerCerts = @($ek.ManufacturerCertificates | Where-Object { $null -ne $_ }).Count
            $s.AdditionalCerts = @($ek.AdditionalCertificates | Where-Object { $null -ne $_ }).Count
        }
    } catch {}
    try { $s.IntelService = (Get-Service -Name $serviceName -ErrorAction Stop).Status.ToString() } catch {}
    try { $s.IntelBundle = Read-Bundle "$env:ProgramData\Intel\iCLS Client\conf\cacert.pem" } catch {}
    return [pscustomobject]$s
}

function Test-Match($s) {
    return ($s.IntelTPM -eq $true -and $s.TPMReady -eq $true -and
        $s.SecureBoot -eq $true -and $s.AttestationReady -eq 'False' -and
        $s.AttestationCapable -eq 'False' -and $s.EKWarning -eq $true -and $s.EKPresent -eq $true -and
        $s.ManufacturerCerts -eq 0 -and $s.AdditionalCerts -eq 0 -and
        $s.IntelService -eq 'Running')
}

function Get-Advice($s) {
    if ($s.AttestationReady -eq 'True' -and $s.AttestationCapable -eq 'True' -and $s.SecureBoot -eq $true) {
        return 'Windows reports ready. Verify separately in the official Call of Duty Secure Attestation Wizard.'
    }
    if (Test-Match $s) { return 'Matches the Intel EK warning case. One optional service restart is available. See README.' }
    return 'No confirmed match. Check Unknown values, TPM and Secure Boot with the official guide. Leave the service unchanged.'
}

function Assert-Administrator {
    if ($env:OS -ne 'Windows_NT' -or ![Environment]::Is64BitProcess) { throw 'Use 64-bit Windows PowerShell.' }
    $user = [Security.Principal.WindowsPrincipal]::new([Security.Principal.WindowsIdentity]::GetCurrent())
    if (!$user.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) { throw 'Open Windows PowerShell as administrator.' }
}

function Invoke-Check {
    Assert-Administrator
    $s = Get-Snapshot
    $report = [ordered]@{ Tool=$versionLabel; Before=$s; Action='None' }
    Write-Host $versionLabel -ForegroundColor Cyan
    $s | Format-List | Out-Host
    Write-Host (Get-Advice $s)
    if ($RestartIntelService) {
        if (!(Test-Match $s)) { Write-Host 'Restart skipped. Required checks did not match.' }
        elseif ((Read-Host 'This interrupts Intel provisioning and may trigger certificate enrollment. Type RESTART to continue') -ceq 'RESTART') {
            $report.Action='Restart attempted'
            try {
                Restart-Service -Name $serviceName -ErrorAction Stop
                $report.Action='Restart requested'
                Write-Host 'Waiting 30 seconds before checking again...'
                Start-Sleep -Seconds 30
            } catch { $report.Action='Restart error. Check the service in services.msc.'; Write-Warning $report.Action }
            $report.After = Get-Snapshot
            $report.After | Format-List | Out-Host
            Write-Host (Get-Advice $report.After)
        } else { $report.Action='Cancelled' }
    }
    if ($SaveReport) {
        $file = Join-Path ([Environment]::GetFolderPath('MyDocuments')) ('PTT-Check-' + [guid]::NewGuid().ToString('N') + '.json')
        $report | ConvertTo-Json -Depth 4 | Out-File -LiteralPath $file -NoClobber -Encoding utf8
        Write-Host "Review before sharing: $file"
    }
}
if ($MyInvocation.InvocationName -ne '.') { Invoke-Check }
