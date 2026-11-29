# One-time setup

Everything happens in a browser. It takes about 15 minutes. You need the paid Apple Developer Program.

## 1. Create the GitHub repository

At **github.com/new**, create an empty repository named **NeedleDrop**. Don't add a README, license or .gitignore. Public repositories get free build minutes.

## 2. Register the App ID with ShazamKit

1. Go to **developer.apple.com › Account › Certificates, Identifiers & Profiles › Identifiers**, then tap **+**.
2. Choose **App IDs**, then **App**.
3. Description: `Needle Drop`. Bundle ID: **Explicit**, `com.trentnick99.needledrop`.
4. Open the **App Services** tab and tick **ShazamKit**.
5. Tap **Continue**, then **Register**.

Without ShazamKit ticked, listening fails with error 202.

## 3. Create the app in App Store Connect

**appstoreconnect.apple.com › Apps › + › New App.** Platform iOS, any name (for example "Needle Drop"), language English, bundle ID `com.trentnick99.needledrop`, SKU `needledrop`.

## 4. Add the API key to the repository

In the GitHub repository: **Settings › Secrets and variables › Actions › New repository secret**. Add:

| Secret | Value |
|---|---|
| `ASC_KEY_ID` | The key's ID (10 characters) |
| `ASC_ISSUER_ID` | The Issuer ID shown above the key list |
| `ASC_KEY_P8` | The full text of the downloaded `AuthKey_XXXXXXXXXX.p8` file |

You can reuse the key from another project. If you don't have the .p8 file anymore, create a new key in **App Store Connect › Users and Access › Integrations › App Store Connect API** with the **App Manager** role. The .p8 file downloads only once.

Optional: `APPLE_TEAM_ID` if your Team ID isn't `RP964NS9GM`, and a repository variable `BUNDLE_ID` if you used a different bundle ID.

## 5. Build and install

1. **Actions › TestFlight › Run workflow.** It takes about 15–30 minutes.
2. Once Apple finishes processing, open the **TestFlight** app on your iPhone and tap **Install**.

## 6. Turn on scene search (optional)

1. Create an API key at **console.anthropic.com › Settings › API keys** and add some credit. The Claude API is billed separately from a Claude subscription.
2. In Needle Drop, go to **Settings**, paste the key and tap **Save key**.

Each lookup runs a few web searches (1¢ each) plus the model's reading: about 10¢ with Sonnet 5.5, or about 4¢ with Haiku 5.5.
