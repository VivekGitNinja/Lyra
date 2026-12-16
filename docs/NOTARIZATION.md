# Optional upgrade: silent DMG installs (Developer ID + notarization)

Lyra installs fine for free today — the curl installer and the DMG
"Open Anyway" steps in the README need no paid account. This document
is only for if you ever want browser-downloaded DMGs to open with zero
warnings, the way big commercial apps do. It is optional and nothing
else depends on it.

## Why a paid account is required for that

Apple only lets apps open silently (no Gatekeeper prompt) when they are
signed with a **Developer ID** certificate and notarized. Developer ID
certificates require the **Apple Developer Program ($99/year)**. There
is no free route for this: a free Apple ID can sign apps only for your
own devices through Xcode, not for distribution to other people's Macs.

## Steps (about 30 minutes, one time)

1. **Enrol** in the Apple Developer Program at
   <https://developer.apple.com/programs/> ($99/year). Note your
   **Team ID** (Membership page, 10 characters).

2. **Create a Developer ID Application certificate**: in Xcode →
   Settings → Accounts → Manage Certificates → **+** → Developer ID
   Application. (Or via the developer portal: Certificates → + →
   Developer ID Application.)

3. **Export it as .p12**: open Keychain Access, find the
   "Developer ID Application" certificate, right-click → Export →
   save as `lyra-developer-id.p12` with a strong password.

4. **Create a notary API key** (preferred): App Store Connect →
   Users and Access → Integrations → App Store Connect API → generate a
   key with the **Developer** role. Download the `AuthKey_XXXX.p8` file
   (you only get one download) and note the **Key ID** and **Issuer ID**.
   Alternative: an app-specific password from appleid.apple.com plus
   your Apple ID email.

5. **Base64-encode the two files**:
   ```bash
   base64 -i lyra-developer-id.p12 | pbcopy   # for MACOS_CERTIFICATE_BASE64
   base64 -i AuthKey_XXXX.p8 | pbcopy         # for APPLE_API_KEY_BASE64
   ```

6. **Add these GitHub secrets** (repo → Settings → Secrets and
   variables → Actions):
   - `MACOS_CERTIFICATE_BASE64` — the .p12, base64
   - `MACOS_CERTIFICATE_PASSWORD` — the .p12 export password
   - `APPLE_TEAM_ID` — your Team ID
   - `APPLE_API_KEY_BASE64` — the .p8, base64
   - `APPLE_API_KEY_ID` — the API Key ID
   - `APPLE_API_ISSUER_ID` — the Issuer ID
   (Or instead of the three API-key secrets: `APPLE_ID` +
   `APPLE_APP_SPECIFIC_PASSWORD`.)

7. **Cut a release** (push a `v*` tag). The pipeline detects the
   secrets, signs, notarizes, staples, and verifies — no code changes
   needed. The release notes switch to "signed & notarized, opens
   normally" automatically.

8. **Verify** on any Mac:
   ```bash
   spctl -a -vv /Applications/Lyra.app
   # expected: accepted, source=Notarized Developer ID
   spctl -a -t open --context context:primary-signature -vv Lyra-macOS.dmg
   ```

Certificates last 5 years; when one expires, repeat steps 2–6.
