# HatiCart UI/UX Plan

This document maps the implemented MVP screens plus the intended behavior for release polish.

## Onboarding
- Purpose: introduce the combined grocery + shared expense value clearly
- Main widgets: gradient header, feature bullets, CTA button
- User actions: complete onboarding and enter app
- Validation: none
- Empty state: not applicable
- Loading state: bootstrap gate spinner before routing
- Error state: centered bootstrap error message
- Navigation: first-run only, then routes to Dashboard
- Ads: no ads

## Home Dashboard
- Purpose: show the most useful summary at a glance
- Main widgets: metrics grid, price alerts cards, quick actions, household summary cards
- User actions: add price entry, jump to compare/list/budget, open balances, open privacy
- Validation: none
- Empty state: households and price alerts both show actionable cards
- Loading state: async loading indicator
- Error state: async error block
- Navigation: tab root route
- Ads: banner only, bottom of screen, after primary content

## Grocery Tracker
- Purpose: daily home for grocery price logging and review
- Main widgets: header card, action chips, recent entries, comparison summaries, list summaries
- User actions: add entry, open comparison, open list builder, open estimator
- Validation: none on browse screen
- Empty state: encourages first price entry or first grocery list
- Loading state: async spinners
- Error state: async error block
- Navigation: tab root route, drills into entry editor
- Ads: banner only at bottom

## Add/Edit Price Entry
- Purpose: create or update a grocery price record
- Main widgets: validated form fields, date picker, category chips, save button
- User actions: enter item details and save
- Validation:
  - item name required
  - quantity > 0
  - unit required
  - store required
  - price > 0
- Empty state: not applicable
- Loading state: save button becomes disabled and shows saving label
- Error state: snack bar on save failure
- Navigation: modal/full-page push from Dashboard or Grocery
- Ads: no ads

## Store Comparison
- Purpose: compare latest, cheapest, and average prices per item
- Main widgets: stat cards and lightweight line chart
- User actions: inspect trends
- Validation: none
- Empty state: asks user to log prices first
- Loading state: async spinner
- Error state: async error block
- Navigation: push route from Grocery or Dashboard
- Ads: no ads in current implementation to keep focus on comparison

## Grocery List Builder
- Purpose: create a planned shopping list using previously tracked items
- Main widgets: form title, store selector, date picker, dynamic draft rows
- User actions: add/remove rows, choose items, set quantities, save list
- Validation:
  - title required
  - every row needs item + quantity > 0
- Empty state: asks user to track items first
- Loading state: save button disabled while persisting
- Error state: snack bar for invalid rows or write failure
- Navigation: push route from Grocery or Dashboard
- Ads: no ads

## Budget Estimator
- Purpose: estimate basket total using latest known prices
- Main widgets: list selector, metric cards, line-item cards
- User actions: switch list, review estimate vs actual
- Validation: list required
- Empty state: asks user to create a grocery list first
- Loading state: async spinner while fetching estimate
- Error state: async error block
- Navigation: push route from Grocery or Dashboard
- Ads: no ads

## Household / Groups
- Purpose: list active households and their status
- Main widgets: group cards, pill summaries, action buttons
- User actions: create group, add expense, open balances, open reminders
- Validation: none
- Empty state: create first group CTA
- Loading state: async spinner
- Error state: async error block
- Navigation: tab root route
- Ads: banner only at bottom

## Create Group
- Purpose: create a new shared household context
- Main widgets: group form, dynamic member fields
- User actions: add members, save group
- Validation:
  - group name required
  - member names required
- Empty state: not applicable
- Loading state: button disabled while saving
- Error state: snack bar on failure
- Navigation: push route from Groups or Dashboard
- Ads: no ads

## Add Expense
- Purpose: add a shared expense for a group
- Main widgets: payer selector, split-type segmented control, split fields, notes
- User actions: choose split type and save
- Validation:
  - title required
  - total > 0
  - payer required
  - custom splits must sum to total
  - percentage splits must sum to 100
- Empty state: if no members, block and explain
- Loading state: save button disabled while saving
- Error state: snack bars for invalid split math or write failure
- Navigation: push route from Groups
- Ads: no ads

## Expense Details
- Purpose: inspect one expense and settle member splits
- Main widgets: summary card, split list, mark-paid button
- User actions: mark split as paid
- Validation: settlement only available on unsettled non-payer shares
- Empty state: expense not found card
- Loading state: async spinner
- Error state: async error block
- Navigation: push route from expense lists
- Ads: no ads

## Balances / Debts
- Purpose: show who owes whom at the group level
- Main widgets: list of debtor-creditor pairs
- User actions: open reminders from app bar
- Validation: none
- Empty state: “everything is settled”
- Loading state: async spinner
- Error state: async error block
- Navigation: push route from Groups
- Ads: no ads in current implementation because it is a money-sensitive screen

## Reminders
- Purpose: track unpaid or upcoming balance reminders
- Main widgets: reminder checklist, create-reminder dialog, FAB
- User actions: create reminder, toggle completion
- Validation:
  - reminder title required
  - due date should be valid and future-oriented for notifications
- Empty state: create reminder CTA
- Loading state: async spinner
- Error state: snack bar on create failure
- Navigation: push route from Groups or Balances
- Ads: no ads

## Insights
- Purpose: visualize spending patterns and pricing opportunities
- Main widgets: bar chart, pie chart, expensive-item list, cheapest-store leaderboard
- User actions: browse insights only
- Validation: none
- Empty state: no insights card when there is no data
- Loading state: initial spinner
- Error state: simple centered error text
- Navigation: tab root route
- Ads: banner only at bottom

## Settings
- Purpose: app-level controls and monetization opt-in
- Main widgets: settings switches, privacy link, onboarding reset, rewarded ad CTA
- User actions: toggle reminders, ads, dark mode, review privacy, watch rewarded ad
- Validation: none
- Empty state: not applicable
- Loading state: async spinner
- Error state: async error block
- Navigation: tab root route
- Ads: no banner; rewarded ad is optional and user-triggered

## Privacy / Disclosure Screen
- Purpose: provide in-app disclosure and Play-safe transparency
- Main widgets: policy summary cards, plain-language disclosure text
- User actions: read only
- Validation: none
- Empty state: not applicable
- Loading state: none
- Error state: none
- Navigation: push route from Settings and Dashboard
- Ads: no ads

## Navigation flow summary
- `/` bootstrap gate
- `/onboarding`
- Shell tabs: `/dashboard`, `/grocery`, `/groups`, `/insights`, `/settings`
- Detail flows:
  - `/grocery/entry/new`
  - `/grocery/entry/:entryId`
  - `/grocery/compare`
  - `/grocery/list/new`
  - `/grocery/budget`
  - `/groups/create`
  - `/groups/:groupId/expense/new`
  - `/groups/:groupId/expense/:expenseId`
  - `/groups/:groupId/balances`
  - `/groups/:groupId/reminders`
  - `/privacy`
