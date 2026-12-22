# Qəpik-quruş (iPhone budget app)

A personal budget app for iPhone, in AZN, that records Apple Pay payments by itself.
Built from the product plan and the clickable design mock-up in the "Budget planner app" project.

## What is in the first version

- A wallet for each bank card plus Cash, with an "All cards" total. Transfers and ATM withdrawals are not spending; fees go to Bank fees.
- Payments in other currencies keep the original amount (for example 20 USD) next to the AZN the bank took.
- Apple Pay capture through the Shortcuts "Transaction" automation and the app's **Log Apple Pay payment** action, with a duplicate check.
- Quick add on one screen, with "Settle up with a friend".
- Auto-categorisation by merchant that learns from your changes.
- AI guesses for shops the app doesn't know yet (optional): Google Gemini picks the category when your shop rules and the built-in shop list can't. Paste a free Gemini API key from <https://aistudio.google.com/apikey> under Settings › Shop rules › AI guesses (on the iPhone and on the website). Only the shop name, the category names and your shop rules are sent; never amounts, dates, cards or notes. Every AI guess lands in **Check guessed payments**, and confirming one saves a shop rule, so that shop is never asked about again.
- Subscriptions that are recorded only when you tap **Mark as paid**, with a reminder the day before.
- Reports by day, week (Monday to Sunday) and month, with categories, change against last period and top places.
- Statistics, opened from Reports only when you want them: this month against last month per day, daily average and month-end forecast, weekly and monthly trends with savings rate, top spending, spending by weekday and what subscriptions cost per month and year. Made for a short history: each figure says what it is based on and charts grow week by week.
- Optional monthly budget ("Safe to spend today"), category limits with an 80% warning, and savings goals.
- Optional Face ID lock, Spendee CSV import, Excel (.xlsx) and CSV export.
- Optional Google sign-in that keeps the history in Firebase (free plan) and syncs it with the website: see `docs/CLOUD-SYNC.md` and, for the one-time setup, `docs/CLOUD-SYNC-SETUP.md`.
- Azerbaijani, English and Russian, switchable inside the app. Dynamic Type and VoiceOver labels throughout.
- Not yet: bank SMS capture (next update), home screen widget, monthly summary notification.

## Layout

| Folder | What it holds |
| --- | --- |
| `App/` | The SwiftUI app: screens, SwiftData models, Apple Pay action, notifications, Face ID. |
| `tools/icons/` | Category icons (Phosphor, solid, MIT licence). Run `python3 tools/icons/make_icons.py` to rebuild the website and iPhone copies. |
| `App/Resources/*.lproj` | Texts in each language. Edit `tools/make_strings.py` and run it to regenerate all three. |
| `BudgetKit/` | Plain Swift logic with no UI: money, amounts, dates, reports, CSV, Spendee import, Excel export. |
| `AppTests/` | Tests for the database rules (run on the simulator). |
| `project.yml` | XcodeGen description of the Xcode project. |

## Building

No Mac is needed day to day: every push runs `.github/workflows/ci.yml` on GitHub, which tests `BudgetKit` on Linux and builds and tests the app on an iPhone simulator.

On a Mac: `brew install xcodegen && xcodegen generate && open Budget.xcodeproj`.

Installing on a real iPhone (TestFlight) needs an Apple Developer account; that step comes later.
