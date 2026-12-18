# Intel PTT Check

**Call of Duty shows “New Key Failed to be generated” even though TPM 2.0 and Secure Boot both pass?** Check whether Windows has an endorsement key (EK) certificate for your Intel firmware TPM.

[One-page guide (PDF)](COD-Intel-PTT-Brief.pdf) · [Read the script](Intel-PTT-Check.ps1) · [Case notes](CASE.md) · [Official COD wizard](https://support.activision.com/articles/trusted-platform-module-and-secure-boot)

**v0.1.0 preview · MIT · Windows PowerShell 5.1 · English output**  
The manual recovery worked on one ASUS Z370-E PC. The utility automates checks from that investigation. Its logic has been tested using simulated results on PowerShell 7.4 on Linux. It still needs testing on physical Windows systems. This independent project has no affiliation with Intel, Microsoft, ASUS or Activision.

## Start without downloading anything

Open **Windows PowerShell** as administrator and run each line separately.

```powershell
tpmtool getdeviceinformation
(Get-TpmEndorsementKeyInfo).ManufacturerCertificates.Count
```

| What you see | What to do |
| --- | --- |
| Both attestation fields are True | Run the official COD wizard. If it says **System compliant**, stop here. |
| Both are False, Intel (INTC), `INFORMATION_EK_CERTIFICATE`, and zero manufacturer certs | Read the case notes and use the diagnostic below to check the other conditions. |
| TPM disabled, Secure Boot off, another vendor, or other errors | Use [Activision’s troubleshooting guide](https://support.activision.com/articles/trusted-platform-module-and-secure-boot). This service restart targets a specific Intel case. |

## Run the diagnostic

1. [Download the source ZIP](https://github.com/yeatray/Intel-PTT-Check/archive/refs/heads/main.zip) and extract it. Open the folder containing `Intel-PTT-Check.ps1`.
2. Review the script in a text editor. This preview is unsigned. If your organization blocks scripts, use the manual checks above and follow its policy.
3. Open **64-bit Windows PowerShell as administrator**. Type `Set-Location `, drag the extracted folder into the window and press Enter. Run the following command.

```powershell
.\Intel-PTT-Check.ps1
```

The default check prints results locally. It makes no service changes, sends no telemetry and saves no report. It checks Windows TPM flags, EK certificate counts, Secure Boot, Intel’s provisioning service and the exact SHA-256 fingerprint of Sectigo Public Server Authentication Root R46 in the Intel PEM file. The fingerprint check alone cannot validate a live connection or prove why enrollment failed.

**Unknown** means the check could not be verified. Non-English tpmtool labels, unavailable modules or insufficient permissions can cause this. **Unavailable or unreadable** can also mean the Intel bundle uses a different path. Never use a target number of certificates as a repair goal.

## Optional recovery for the matching case

Stay online, finish any pending updates and avoid interrupting an active provisioning operation. Only proceed if the diagnostic reports a match. This briefly interrupts **Intel(R) TPM Provisioning Service** and may trigger legitimate certificate enrollment with Intel. It does not clear the TPM, flash firmware, disable BitLocker, install roots, modify certificate files directly or change game files.

```powershell
.\Intel-PTT-Check.ps1 -RestartIntelService -SaveReport
```

The script checks the symptoms again. It requires a ready Intel TPM, Secure Boot on, both attestation flags false, the EK warning, an existing EK with zero manufacturer and additional certificates, and a running service. Type **RESTART** only if you want to proceed. Any other response cancels the restart. The script rechecks after 30 seconds. If enrollment takes longer, wait a few minutes and run the read-only diagnostic again.

**Verify the outcome.** Restart Windows and run the latest [Call of Duty Secure Attestation Wizard](https://support.activision.com/articles/trusted-platform-module-and-secure-boot). Only the wizard can confirm its own result. If issues persist, avoid repeated restart attempts. Check supported updates for your exact motherboard and contact the manufacturer. Have your BitLocker recovery key accessible privately before any firmware work.

## Privacy and feedback

Use `-SaveReport` alone for a diagnostic snapshot. It creates a JSON file in Documents, which may be synced by Windows. The report contains tool version, check results, counts and action status. It excludes raw logs, keys, certificate contents, machine names, usernames and IP addresses. Review it before sharing. No upload is automatic.

[Report a result](https://github.com/yeatray/Intel-PTT-Check/issues/new) with your board model, Intel PTT version, Windows language, before/after flags and the wizard result. Skip logs, screenshots with personal data, recovery keys and serial numbers. Reports where the check did **not** help are welcome.

## Development

Run `powershell.exe -NoProfile -File .\tests\Check.Tests.ps1` from the project root. The offline tests substitute sample data and mock the service restart. No administrator privileges are required for tests. Include tests with changes to restart eligibility or report contents. See [MIT license](LICENSE).
