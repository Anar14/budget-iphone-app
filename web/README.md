# Qəpik-quruş, website version

The same budget app as the iPhone version, as a website that also installs on the Home Screen (a PWA).
Plain HTML, CSS and JavaScript: no build step, no server. An account is optional.

- Home, Subscriptions, Reports (day, week, month, plus Statistics behind a button), Plan (budget, category limits, savings goals) and Settings, like the iPhone app.
- Azerbaijani, English and Russian; light and dark; larger text.
- Wallets per card plus cash, transfers and ATM withdrawals with bank fees, payments in other currencies, settle up with a friend.
- Auto-categories from the place name, learned from your changes.
- Spendee CSV import, Excel (.xlsx) and CSV export, JSON backup and restore.
- Data is kept in the browser (localStorage). With **Sign in with Google** (Settings) it is also kept in Firebase and synced with the iPhone app and other devices: `sync.js`, `auth.html`, `firebase-config.js`, see `../docs/CLOUD-SYNC.md`. Backup and restore still work.
- Works offline after the first visit (`sw.js`). Bump `VERSION` in `sw.js` when you change a file.

Not in the web version: Apple Pay capture (needs the iPhone Shortcuts action), Face ID lock, notifications.

## Try it locally

    cd web && python3 -m http.server 8000

then open http://localhost:8000.

## Hosting

Every push to `main` that changes `web/` publishes it to GitHub Pages (`.github/workflows/website.yml`): https://anar14.github.io/budget-iphone-app/

Any other static host works too: copy the `web/` folder as it is.
