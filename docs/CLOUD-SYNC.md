# How Google sign-in and sync work

Both apps keep working from their own storage (the website in the browser, the iPhone app in its database).
Signing in is optional. When signed in, each device copies its changes to Firebase and fetches the changes
made elsewhere: right after a change, when the app is opened, and every 90 seconds while it is open.

## Pieces

| Part | Where |
| --- | --- |
| Firebase project values | `web/firebase-config.js` and `CloudConfig` in `App/Services/Cloud/CloudSync.swift` (both empty = sign-in hidden) |
| Website sign-in and sync | `web/sync.js`, `web/auth.html` |
| iPhone sign-in and sync | `App/Services/Cloud/` and `App/Views/Settings/CloudSyncSection.swift` |
| One-time setup steps | `docs/CLOUD-SYNC-SETUP.md` |

No Firebase SDK is used: both apps call the Firebase Authentication and Cloud Firestore REST APIs directly.
That keeps the website free of a build step and the iPhone app free of extra packages, and lets the free
AltStore install work (nothing depends on the app's bundle id).

## Signing in

1. The app opens Google's sign-in page with the website's OAuth client (`response_type=id_token`, a random `state` and `nonce`).
2. Google sends the result to `https://anar14.github.io/budget-iphone-app/auth.html`.
   If `state` ends in `.app`, that page passes it to the iPhone app as `qepikqurus://auth#…`
   (the app is waiting in an `ASWebAuthenticationSession`); otherwise it goes back to the website.
3. The app checks `state` and `nonce`, then exchanges the Google token at `accounts:signInWithIdp` for a Firebase
   refresh token (kept in localStorage on the web and in the keychain on the iPhone). Both get the same Firebase user id.

## Cloud data

`users/{uid}/items/{cid}`, one document per record:

| Field | Meaning |
| --- | --- |
| `k` | kind: `wallet`, `category`, `entry`, `subscription`, `goal`, `rules`, `settings` |
| `d` | the record as JSON text (empty when deleted) |
| `x` | true when deleted |
| `u` | the device's clock when written (milliseconds) |
| `at` | server time of the write; devices fetch everything newer than the last `at` they saw |

The Firestore security rule allows each signed-in user to read and write only under their own `users/{uid}`.

Record fields (money in qəpik; amounts in other currencies in hundredths; references are cids):

- **wallet** `name, kind (card|cash), open, hidden, order, match`
- **category** `key (built-in: restaurant, groceries, publicTransport …, else null), name, inc, icon (Phosphor id, ph-…, the same on both apps), color (RRGGBB), hidden, order, limit`
- **entry** `date (yyyy-MM-dd), time (HH:mm), type (expense|income|transfer), amount, wallet, to, category, cur, orig, merchant, note, check, settle, friend, source, tags`
- **subscription** `name, amount, cur, day, wallet, category, active, next, last, paid {yyyy-MM: date}`
- **goal** `name, target, saved, archived`; **rules** `map {merchant key: category cid}`; **settings** `budget, rates`

Cids: built-in categories are `c-<key>` on every device; everything else gets `w-`, `c-`, `e-`, `s-` or `g-` plus a random id.

## Sync rounds

Each device remembers a fingerprint of every record as it last sent or received it.

1. **Send**: records whose fingerprint changed are written; records that disappeared are written as deleted.
2. **Fetch**: documents with `at` newer than the last one seen (minus two minutes, for late writes) are applied,
   wallets and categories first. The last write wins.

The **first** sync on a device joins the two sides instead: the account's records are applied, wallets, categories,
subscriptions and goals with the same name are treated as the same, the same payment on both sides
(same day, minute, amount, type and wallet) is kept once, and what only this device had is uploaded.
A new device with no data simply loads the account. Nothing is deleted from the account at this step.

Safety: erasing the website's data signs it out first; restoring a backup joins it with the account; and if most
records vanish at once, the device joins again rather than deleting them from the account.

## Free plan

Firestore's free tier is 50,000 reads and 20,000 writes a day. A sync with no changes costs one read;
each changed record costs one write. Firebase without a billing account cannot charge anything.
