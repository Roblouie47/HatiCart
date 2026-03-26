# HatiCart Data Model

This document expands the MVP schema into developer-facing data notes. The app persists these entities in Drift/SQLite via [app_database.dart](/C:/Users/Rob/OneDrive/ドキュメント/HatiCart/lib/src/core/database/app_database.dart).

## 1. UserProfile

### Fields
| Field | Type | Rules |
|---|---|---|
| `id` | `String` | Primary key, UUID-like string |
| `displayName` | `String` | Required, 1-80 chars |
| `currencyCode` | `String` | Defaults to `PHP` |
| `createdAt` | `DateTime` | Required |

### Relationships
- One local profile for the current user in MVP

### Persistence
- Stored in `user_profiles`

### Sample shape
```json
{
  "id": "local-user",
  "displayName": "You",
  "currencyCode": "PHP",
  "createdAt": "2026-03-26T08:00:00.000Z"
}
```

## 2. HouseholdGroup

### Fields
| Field | Type | Rules |
|---|---|---|
| `id` | `String` | Primary key |
| `name` | `String` | Required, 1-80 chars |
| `description` | `String?` | Optional |
| `colorHex` | `String` | Hex string, defaults to app green |
| `isArchived` | `bool` | Defaults false |
| `createdAt` | `DateTime` | Required |

### Relationships
- One group has many members
- One group has many expenses
- One group has many reminders

### Persistence
- Stored in `household_groups`

### Sample Dart model
```dart
class HouseholdGroupDto {
  const HouseholdGroupDto({
    required this.id,
    required this.name,
    this.description,
    required this.colorHex,
    required this.isArchived,
    required this.createdAt,
  });

  final String id;
  final String name;
  final String? description;
  final String colorHex;
  final bool isArchived;
  final DateTime createdAt;
}
```

## 3. GroupMember

### Fields
| Field | Type | Rules |
|---|---|---|
| `id` | `String` | Primary key |
| `groupId` | `String` | Required FK |
| `displayName` | `String` | Required, 1-80 chars |
| `role` | `String?` | Optional |
| `isCurrentUser` | `bool` | Defaults false |
| `createdAt` | `DateTime` | Required |

### Relationships
- Belongs to one group
- Can be payer on many expenses
- Can owe many expense splits
- Can appear in payment records

### Validation
- Do not allow blank names
- In MVP, at most one `isCurrentUser=true` member per group is recommended

## 4. Store

### Fields
| Field | Type | Rules |
|---|---|---|
| `id` | `String` | Primary key |
| `name` | `String` | Required, 1-80 chars |
| `city` | `String?` | Optional |
| `createdAt` | `DateTime` | Required |

### Relationships
- One store has many grocery price entries
- One store can be planned or preferred in grocery lists

### Validation
- Name required
- Avoid fake brand/store affiliation claims in UI copy

## 5. GroceryItem

### Fields
| Field | Type | Rules |
|---|---|---|
| `id` | `String` | Primary key |
| `name` | `String` | Required, 1-80 chars |
| `brand` | `String?` | Optional |
| `category` | `String?` | Optional |
| `defaultQuantity` | `double?` | Optional, positive if present |
| `defaultUnit` | `String?` | Optional |
| `createdAt` | `DateTime` | Required |

### Relationships
- One item has many grocery price entries
- One item can be reused in many grocery list items

### Validation
- Name required
- Quantity cannot be zero or negative if provided

### Sample JSON
```json
{
  "id": "item-rice",
  "name": "Jasmine Rice",
  "brand": "Golden Grain",
  "category": "Staples",
  "defaultQuantity": 5,
  "defaultUnit": "kg",
  "createdAt": "2026-03-26T08:00:00.000Z"
}
```

## 6. GroceryPriceEntry

### Fields
| Field | Type | Rules |
|---|---|---|
| `id` | `String` | Primary key |
| `itemId` | `String` | Required FK |
| `storeId` | `String` | Required FK |
| `price` | `double` | Required, > 0 |
| `quantity` | `double` | Required, > 0 |
| `unit` | `String?` | Optional |
| `purchasedAt` | `DateTime` | Required |
| `notes` | `String?` | Optional |

### Relationships
- Belongs to one item
- Belongs to one store

### Validation
- Prevent zero and negative price
- Prevent zero and negative quantity
- Purchase date should not be absurdly far in the future

### Persistence note
- Price history is derived from multiple `GroceryPriceEntry` rows

## 7. GroceryList

### Fields
| Field | Type | Rules |
|---|---|---|
| `id` | `String` | Primary key |
| `title` | `String` | Required, 1-80 chars |
| `plannedStoreId` | `String?` | Optional FK |
| `plannedDate` | `DateTime?` | Optional |
| `status` | `String` | Defaults `draft` |
| `createdAt` | `DateTime` | Required |

### Relationships
- One list has many grocery list items

### Validation
- Title required
- Planned date optional
- Status values should stay constrained to simple states in MVP

## 8. GroceryListItem

### Fields
| Field | Type | Rules |
|---|---|---|
| `id` | `String` | Primary key |
| `listId` | `String` | Required FK |
| `itemId` | `String` | Required FK |
| `desiredQuantity` | `double` | Required, > 0 |
| `unit` | `String?` | Optional |
| `preferredStoreId` | `String?` | Optional FK |
| `plannedPrice` | `double?` | Optional, >= 0 |
| `actualPrice` | `double?` | Optional, >= 0 |
| `isChecked` | `bool` | Defaults false |
| `notes` | `String?` | Optional |

### Relationships
- Belongs to one grocery list
- References one grocery item
- Can optionally reference one store

### Validation
- Desired quantity required and positive
- Planned and actual prices cannot be negative

## 9. Expense

### Fields
| Field | Type | Rules |
|---|---|---|
| `id` | `String` | Primary key |
| `groupId` | `String` | Required FK |
| `title` | `String` | Required, 1-120 chars |
| `category` | `String` | Required |
| `payerMemberId` | `String` | Required FK |
| `totalAmount` | `double` | Required, > 0 |
| `splitType` | `String` | `equal`, `custom`, or `percentage` |
| `notes` | `String?` | Optional |
| `expenseDate` | `DateTime` | Required |
| `isSettled` | `bool` | Defaults false |
| `createdAt` | `DateTime` | Required |

### Relationships
- Belongs to one household group
- Paid by one member
- Has many expense splits
- Can have many payment records

### Validation
- Title required
- Total amount must be positive
- Split type must be whitelisted

## 10. ExpenseSplit

### Fields
| Field | Type | Rules |
|---|---|---|
| `id` | `String` | Primary key |
| `expenseId` | `String` | Required FK |
| `memberId` | `String` | Required FK |
| `amountOwed` | `double` | Required, >= 0 |
| `percentage` | `double?` | Optional, 0-100 |
| `isSettled` | `bool` | Defaults false |

### Relationships
- Belongs to one expense
- Assigned to one member

### Validation
- Equal/custom/percentage logic is enforced before insertion
- In percentage mode, all splits should total 100%
- In custom mode, all splits should total the expense amount

## 11. PaymentRecord

### Fields
| Field | Type | Rules |
|---|---|---|
| `id` | `String` | Primary key |
| `groupId` | `String` | Required FK |
| `fromMemberId` | `String` | Required FK |
| `toMemberId` | `String` | Required FK |
| `expenseId` | `String?` | Optional FK |
| `amount` | `double` | Required, > 0 |
| `paidAt` | `DateTime` | Required |
| `notes` | `String?` | Optional |

### Relationships
- Belongs to one group
- References payer and payee members
- Can optionally be linked to one expense

### Validation
- Amount must be positive
- `fromMemberId` and `toMemberId` should not be blank

## 12. Reminder

### Fields
| Field | Type | Rules |
|---|---|---|
| `id` | `String` | Primary key |
| `groupId` | `String` | Required FK |
| `expenseId` | `String?` | Optional FK |
| `title` | `String` | Required, 1-120 chars |
| `body` | `String?` | Optional |
| `dueAt` | `DateTime` | Required |
| `notificationsEnabled` | `bool` | Defaults true |
| `isCompleted` | `bool` | Defaults false |
| `createdAt` | `DateTime` | Required |

### Relationships
- Belongs to one group
- Can optionally point to one expense

### Validation
- Title required
- For notification scheduling, `dueAt` should be in the future

## 13. AppSettings

### Fields
| Field | Type | Rules |
|---|---|---|
| `id` | `String` | Primary key |
| `currencyCode` | `String` | Defaults `PHP` |
| `onboardingCompleted` | `bool` | Defaults false |
| `notificationsEnabled` | `bool` | Defaults true |
| `adsEnabled` | `bool` | Defaults true |
| `useDarkMode` | `bool` | Defaults false |
| `createdAt` | `DateTime` | Required |
| `updatedAt` | `DateTime` | Required |

### Relationships
- Singleton-style settings row in MVP

### Validation
- Currency code should be a short valid code like `PHP`

## Derived data used by the app

### PriceHistory
- Derived from `GroceryPriceEntry`
- Used for charts and change detection

### BalanceSummary
- Derived from outstanding `ExpenseSplit` rows per payer/payee pair

### DashboardSnapshot
- Derived from grocery entries, grocery lists, comparisons, and group summaries

## Notes for future cloud sync
- All entities already use string IDs, which makes later remote sync easier
- Keep `createdAt` and `updatedAt` fields if you later add Firestore or Supabase
- For V2 sync, add soft-delete markers and `updatedAt` to more tables
