# HatiCart Blueprint

## Phase 1: Product Definition

### App name options
- HatiCart
- SplitCart
- TingiShare
- Bahay Basket
- FairCart

### Best recommendation
- HatiCart
  - Short, distinct, and flexible enough to cover both groceries and shared expenses.
  - Works well for Android branding and later iOS expansion.

### Short description
- Track grocery prices, plan shopping lists, and split household expenses fairly in one local-first app.

### Long description
- HatiCart helps families, couples, roommates, dormmates, barkada groups, and solo users manage day-to-day household costs with less guesswork. Users can log grocery prices from different stores, compare price changes over time, estimate planned baskets, build grocery lists, and manage shared expenses such as rent, groceries, gas, and travel. The MVP is local-first, budget-friendly, offline-friendly, and designed to be understandable for a solo student developer.

### Elevator pitch
- HatiCart is a practical mobile app that combines a grocery price tracker and a household expense splitter so users can shop smarter and settle shared costs without spreadsheets.

### Target users
- Families managing weekly essentials
- Couples sharing rent and groceries
- Roommates and dormmates splitting bills
- Barkada groups sharing trip or fuel costs
- Solo users tracking grocery trends and spending

### Core pain points
- Grocery prices change often and are hard to compare from memory
- Shared expenses create friction when people forget who paid
- Manual notes and spreadsheets are easy to lose or stop updating
- Budgeting is weak when list totals are only guesses
- Reminders are either too manual or too spammy

### Value proposition
- One app for everyday household spending decisions: what to buy, where to buy it, how much it should cost, and who still owes what.

### Monetization summary
- Primary: lightweight AdMob banners on low-risk browsing screens
- Secondary: optional rewarded ad on Settings “Support HatiCart” action
- No paywall in MVP
- No paid backend required for MVP

### MVP scope
- Grocery price logging
- Store comparison
- Price history and trend signals
- Grocery list builder
- Basket estimate using latest known prices
- Household groups
- Equal, custom, and percentage splits
- Debt tracking
- Settle payments
- Reminders with optional local notifications
- Insights dashboard

### Future scope
- Cloud sync
- Barcode scanning
- Receipt OCR
- Shared invites
- Export and backup
- Recurring bills
- Native ad templates after UX testing

### USP
- Local-first grocery planning and household splitting in one app, with no account required for MVP.

### Feature prioritization
| Priority | Feature | MVP | Reason |
|---|---|---|---|
| P0 | Grocery price logging | Yes | Core product promise |
| P0 | Expense splitting and balances | Yes | Core product promise |
| P0 | Grocery list estimation | Yes | Real shopping value |
| P0 | Group reminders | Yes | Reduces unpaid balances |
| P1 | Insights and charts | Yes | Retention and usefulness |
| P1 | Rewarded ad support action | Yes | Safe monetization |
| P2 | Recurring expenses | Later | Adds complexity to UX and notifications |
| P2 | Barcode scanning | Later | Useful but not required for launch |
| P3 | OCR receipt scanning | Later | Cost and policy surface increase |

## Phase 2: System Design

### Chosen stack
- Flutter 3.41.4 stable
- Dart 3.11.1
- Riverpod
- Drift on SQLite
- Material 3
- GoRouter
- google_mobile_ads
- flutter_local_notifications

### Why Riverpod
- Cleaner dependency wiring than plain Provider
- Easier async state handling for database streams
- Scales without full Bloc ceremony
- Good fit for a solo developer who still wants structure

### Why Drift
- Strong typing and migrations
- Best fit for relational household and grocery data
- Local-first and offline by default
- Safer than raw SQL string handling

### Architecture
- Feature-first Flutter structure
- Shared core services for ads, notifications, formatting, and database
- Repositories isolate Drift queries from UI
- UI reads Riverpod providers only

### Offline-first strategy
- All primary records are stored locally in SQLite
- No backend dependency for MVP
- App remains usable without internet except ads
- Notifications are local only

### Security and privacy defaults
- No login required
- No contact scraping
- No location permission
- No camera or photo permission in MVP
- Notification permission only for reminders
- Ads disabled gracefully if config is incomplete or load fails

### Performance strategy
- Stream small query results from Drift instead of loading everything blindly
- Keep images out of MVP
- Use lightweight charts and card-based lists
- Avoid unnecessary background work

### Crash prevention strategy
- Form validation before writes
- Notification scheduling only after permission request
- Ad unit null-guards for release placeholders
- Seeded demo data for first-run stability
- Android path workarounds for this Windows workspace

### Folder structure
```text
lib/
  main.dart
  src/
    app/
    core/
      config/
      constants/
      database/
      formatters/
      navigation/
      services/
      utils/
      widgets/
    features/
      dashboard/
      grocery/
      groups/
      insights/
      onboarding/
      settings/
android/
docs/
test/
```

### Key dependencies in this repo
- `flutter_riverpod`
- `go_router`
- `drift`
- `sqlite3_flutter_libs`
- `intl`
- `google_fonts`
- `fl_chart`
- `google_mobile_ads`
- `flutter_local_notifications`
- `flutter_timezone`

## Phase 3: UI and UX Plan

### Navigation
- Bottom navigation: Home, Grocery, Household, Insights, Settings
- Full-screen task flows for forms and detail pages

### Screen plan
- Onboarding: explains the combined value proposition; no account wall
- Dashboard: weekly and monthly grocery totals, balance snapshot, quick actions, price alerts
- Grocery tracker: recent price entries, latest price signals, list shortcuts
- Add/Edit price entry: validated form for item, store, quantity, price, date, notes
- Store comparison: latest vs cheapest vs average plus price history chart
- Grocery list builder: dynamic item rows with preferred store and planned quantity
- Budget estimator: planned total, actual total, variance, line-item estimates
- Shared groups: household summaries and entry points to expenses, balances, reminders
- Create group: name, description, dynamic members
- Add shared expense: payer, amount, split type, notes, date
- Expense details: split breakdown and settlement actions
- Balances: who owes whom
- Reminders: list of reminders with optional local notifications
- Insights: category spend, payer history, most expensive items, cheapest-store leaders
- Settings: reminders, ads, dark mode, privacy page, rewarded support button
- Privacy/disclosures: local-first and AdMob disclosure summary

### UX rules
- Empty states always explain what action unlocks the screen
- Forms validate before database writes
- Ads only appear on browsing screens, not on critical forms
- Loading states use simple progress indicators
- Errors surface through snack bars or centered fallbacks

## Phase 4: Data Model

### Persisted entities
- `UserProfile`
- `HouseholdGroup`
- `GroupMember`
- `Store`
- `GroceryItem`
- `GroceryPriceEntry`
- `GroceryList`
- `GroceryListItem`
- `Expense`
- `ExpenseSplit`
- `PaymentRecord`
- `Reminder`
- `AppSettings`

### Derived entity
- `PriceHistory`
  - Derived from `GroceryPriceEntry`
  - Not separately persisted in MVP

### Validation summary
- IDs are UUID strings
- Names cannot be blank
- Prices and totals must be positive
- Custom splits must match the expense total
- Percentage splits must total 100%
- Reminder dates must be in the future for notification scheduling

## Phase 5: Feature Design

### Grocery
- Item name, brand, category, quantity, unit, store, price, purchase date, notes
- Latest known price
- Cheapest known price
- Average price
- Price history line chart
- Basket estimate using latest available tracked prices
- Planned vs actual totals for grocery lists

### Shared expenses
- Group creation
- Members
- Payer selection
- Equal split
- Custom split
- Percentage split
- Settle split action
- Balances view
- Reminder creation

### Reporting
- Weekly grocery total
- Monthly grocery total
- Spend by grocery category
- Unpaid balances
- Most expensive tracked items
- Stores that win cheapest-price comparisons
- Payer history chart

## Phase 6: AdMob Plan

### Safe strategy
- Banner ads on Dashboard, Grocery, Household, and Insights only
- No ads on add/edit forms, payment settlement details, or privacy page
- Rewarded ad is opt-in only from Settings
- Interstitials are intentionally disabled in MVP to avoid disruptive UX
- Native ads are deferred until UX and policy review for V2

### Exact replacement points
- Android App ID: `android/app/src/main/res/values/strings.xml`
- Banner/Interstitial/Rewarded unit IDs: `lib/src/core/config/admob_config.dart`
- Test device IDs: `lib/src/core/config/admob_config.dart`

### Fallback behavior
- If ad IDs are placeholders in release mode, ads stay disabled
- If ads fail to load, content layout still works

## Phase 7: Google Play, Privacy, and Security

### Permissions justification
| Permission | Status | Reason |
|---|---|---|
| INTERNET | Required | AdMob network access |
| POST_NOTIFICATIONS | Optional | Only for user-created reminders |
| Camera | Not used | Deferred to V2 |
| Location | Not used | Not needed |
| Contacts | Not used | Not needed |

### Data safety draft guidance
- User-created grocery and expense data is stored locally on device
- Notification permission is optional
- AdMob may process device identifiers for ads if enabled
- No account system in MVP
- No user-generated public content

### Store listing compliance notes
- Do not imply affiliation with stores or brands
- Use screenshots that reflect real app behavior
- Mention local-first storage accurately
- Disclose ads and reminders honestly

### Security hardening checklist
- Keep permissions minimal
- Validate all numeric input
- Avoid storing secrets in source
- Use placeholders for release ad IDs
- Review Play Console Data safety before release

