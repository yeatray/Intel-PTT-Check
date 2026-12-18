# From “temporarily compliant” to “System compliant”

**18 December 2026 · One observed recovery · Windows 11 Pro**

The Call of Duty wizard showed green TPM 2.0 and Secure Boot checks alongside a failed attestation warning. Windows could use the TPM for storage. It had the endorsement public key, but no manufacturer certificate to go with it.

| Check | Before | After |
| --- | --- | --- |
| Ready For Attestation | False | True |
| Is Capable For Attestation | False | True |
| Manufacturer certificate count | 0 | 1 |
| EK certificate state | NotPresent | Present |
| Call of Duty wizard | Temporarily compliant | System compliant |

## What happened

1. The test PC used an ASUS ROG STRIX Z370-E GAMING, i7-8700K, BIOS 3005, Intel ME 11.8.80.3746 and Intel PTT 303.12.0.0. Secure Boot was active. Windows reported `INFORMATION_EK_CERTIFICATE`. The failure persisted after an official BIOS update and an Intel iCLS update to 1.80.173.0.
2. An existing Intel recertification task still pointed to 1.71.99.0. A separate test using 1.80.173.0 did not immediately provide the certificate. The utility leaves scheduled tasks alone.
3. Process Monitor captured short connections from the Intel provisioning service to an address also resolved by `iasbroker.intel.com`. This suggests the host involved. The trace did not reveal the encrypted requests.
4. Windows trusted that hostname. A curl test using Intel’s local bundle failed with error 60, an untrusted root. Windows used **Sectigo Public Server Authentication Root R46**. Intel’s file contained a similarly named code-signing root. A temporary copy with the server root added passed TLS verification.
5. After the temporary task was stopped and Intel’s provisioning service restarted, the live bundle went from 40 to 41 entries and passed the same TLS test. The EK certificate appeared. Windows reported readiness and the official wizard passed. No one manually replaced the installed bundle.

The evidence supports a trust problem in the tested bundle. We did not isolate whether prior updates, Windows certificate retrieval, recertification, service restart or timing caused the recovery. The counts are specific to this machine. The successful procedure did not require an unofficial ME flash, a discrete TPM purchase or a TPM clear.

## Optional comparison for advanced users

These two commands make HTTPS requests to Intel. Run them separately on the same network. Skip the second if the file is absent. The utility itself does not make these requests.

```powershell
curl.exe -v --max-time 20 https://iasbroker.intel.com/
curl.exe -v --max-time 20 --cacert "C:\ProgramData\Intel\iCLS Client\conf\cacert.pem" https://iasbroker.intel.com/
```

An HTTP 400 on the bare URL came **after** successful TLS in this case. It says nothing about whether a device-specific enrollment request succeeded. If both TLS tests pass, this comparison does not reproduce the original trust failure. Avoid bypassing TLS verification, copying another PC’s certificate bundle or posting verbose output publicly.

## References

- [Activision · Wizard, Intel firmware guidance and support](https://support.activision.com/articles/trusted-platform-module-and-secure-boot)
- [Microsoft · Get-TpmEndorsementKeyInfo](https://learn.microsoft.com/en-us/powershell/module/trustedplatformmodule/get-tpmendorsementkeyinfo)
- [Microsoft · Restart-Service](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.management/restart-service)
- [curl · Certificate verification](https://curl.se/docs/sslcerts.html)
