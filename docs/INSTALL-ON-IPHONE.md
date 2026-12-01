# Putting Budget on your iPhone (TestFlight)

You don't need a Mac. GitHub builds the app, Apple signs it, and TestFlight installs it on your phone.
The steps below are done once, in a web browser (a computer is easiest, but a phone works too).
Afterwards, every new version takes one tap.

## 1. Join the Apple Developer Program

Use the **Apple Developer** app on your iPhone. Tap Account → Enroll, and pay the yearly fee ($99).
Approval usually takes a day or two, and Apple emails you when it's done.

## 2. Find your Team ID

1. Go to <https://developer.apple.com/account> and sign in.
2. Scroll to **Membership details**.
3. Copy the **Team ID** (10 letters and numbers, like `A1B2C3D4E5`).

## 3. Register the app's ID

1. Go to <https://developer.apple.com/account/resources/identifiers/list>.
2. Tap **+**, choose **App IDs**, then Continue. Choose **App**, then Continue.
3. Description: `Budget`. Bundle ID: choose **Explicit** and type `az.anar.budget`.
4. Leave the checkboxes as they are. Tap Continue, then Register.

## 4. Create the app in App Store Connect

1. Go to <https://appstoreconnect.apple.com> → **Apps** → **+** → **New App**.
2. Platform: **iOS**.
3. Name: something nobody else uses on the App Store, for example `Anar Budget`. Only you will see it in TestFlight, and you can change it later.
4. Primary language: English. Bundle ID: pick `az.anar.budget`. SKU: `budget-app`.
5. User access: Full Access. Tap Create.

## 5. Make a key so GitHub can upload for you

1. In App Store Connect go to **Users and Access** → **Integrations** → **App Store Connect API**.
   The first time, tap **Request Access** and accept.
2. Tap **Generate API Key** (or **+**). Name: `GitHub`. Access: **Admin**. Tap Generate.
3. Note the **Issuer ID** (shown above the list) and the key's **Key ID**.
4. Tap **Download** next to the key. You can download it **only once**, so keep the file
   (it is called `AuthKey_XXXXXXXXXX.p8`). Treat it like a password.

## 6. Give the four values to GitHub

1. Open <https://github.com/Anar14/budget-iphone-app/settings/secrets/actions>.
2. Tap **New repository secret** four times and add:

| Name | Value |
| --- | --- |
| `APPLE_TEAM_ID` | the Team ID from step 2 |
| `ASC_ISSUER_ID` | the Issuer ID from step 5 |
| `ASC_KEY_ID` | the Key ID from step 5 |
| `ASC_KEY_P8` | everything inside the `.p8` file, including the `-----BEGIN PRIVATE KEY-----` and `-----END PRIVATE KEY-----` lines |

To see what's inside the `.p8` file, open it in any text editor (Notepad on Windows, TextEdit on a Mac).
Secrets are hidden once saved. Nobody can read them back, not even you.

## 7. Send the app to TestFlight

1. Open <https://github.com/Anar14/budget-iphone-app/actions/workflows/testflight.yml>.
2. Tap **Run workflow** → **Run workflow**.
3. Wait for the green check (about 10 to 15 minutes). Apple then needs another 10 to 30 minutes to process the build.

## 8. Install it on your iPhone

1. In App Store Connect open your app → **TestFlight**.
2. Under **Internal Testing**, tap **+** to make a group (for example `Me`), and add yourself.
3. Install the **TestFlight** app from the App Store on your iPhone, and sign in with the same Apple ID.
4. Open the invitation (email or TestFlight) and tap **Install**.

TestFlight builds last 90 days. To update, run step 7 again.

## 9. Turn on Apple Pay capture

Open Budget → **Settings** → **Automatic capture**, and follow the steps. They take about two minutes.

---

If any step shows something different from what's written here, send a screenshot and it will be sorted out.
