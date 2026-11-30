# `feature_activation`

Feature package for **app activation, paid capabilities, usage quotas, and license key redemption**.

## Responsibilities

- **Plans & Capabilities:** Evaluates `SubscriptionPlan` (`free`, `pro`, `enterprise`), `PaidFeature` flags, and `QuotaStatus` limits via `EntitlementsReader` (defined in `package:shared_contracts`).
- **Offline-First Enforcement:** Persists signed entitlements per `userId` inside `FlutterSecureStorage` (`ActivationLocalDataSource`) with HMAC-SHA256 integrity sealing, clock-rollback detection, and a 7-day offline grace period.
- **Real-Time Local Usage Tracking:** `LiveEntitlementsReader` tracks local creates, deletes, and imports (`syncLocalUsage` / `adjustLocalUsage`) and checks `expiresAt` in real time.
- **UI & Route:** Exposes `/activation` (`ActivationRoutes.root` / `ActivationScreen`) with current plan status, `QuotaUsageBanner` meters, unlocked features list, and license key redemption.

## Backend Endpoints (`simple_backend_server`)

| Endpoint | Method | Purpose |
| :--- | :--- | :--- |
| `/api/entitlements` | `GET` | Returns active plan, unlocked features, live usage counts, and `expires_at`. |
| `/api/activation/redeem` | `POST` | Redeems a license key (`{"license_key": "PRO-2026-DEMO"}`). Rate-limited (5/min). |
| `/api/activation/verify-receipt` | `POST` | Store receipt verification hook (requires `ALLOW_DEV_RECEIPT_BYPASS=true` in dev). |

Demo license keys seeded by `simple_backend_server`:
- `PRO-2026-DEMO` → `pro` plan
- `ENT-2026-DEMO` → `enterprise` plan

## Usage in Other Features & Future Packages

### 1. Domain Layer (`UseCase`)

Inject `EntitlementsReader?` optionally so unit tests without DI keep working:

```dart
@injectable
class CreateItemUseCase extends UseCase<ItemInput, Item> {
  const CreateItemUseCase(this._repo, [this._entitlements]);

  final ItemRepository _repo;
  final EntitlementsReader? _entitlements;

  @override
  Future<Result<Item>> call(ItemInput param) async {
    final guard = _entitlements?.guardQuotaKey('items');
    if (guard case Err<void>(:final failure)) return Err(failure);

    final result = await runResultGuarded(() => _repo.create(param));
    if (result case Ok<Item>()) {
      _entitlements?.adjustLocalUsageKey('items', 1);
    }
    return result;
  }
}
```

### 2. Presentation Layer (`shared_ui`)

- **Gate a paid section:**
  ```dart
  FeatureGate(
    feature: PaidFeature.documentExport, // or featureId: 'my_paid_feature'
    onUpgradeTap: () => context.push<void>('/activation'),
    child: MyPaidWidget(),
  )
  ```
- **Gate an action button / FAB / import button:**
  ```dart
  QuotaActionGate(
    quotaKey: QuotaKey.bookmarks, // or quotaKeyId: 'items'
    onUpgradeTap: () => context.push<void>('/activation'),
    onPressed: _createItem,
    builder: (context, gatedOnPressed) => FloatingActionButton(
      onPressed: gatedOnPressed,
      child: const Icon(Icons.add),
    ),
  )
  ```
- **Display usage meter:**
  ```dart
  QuotaUsageBanner(
    quotaKey: QuotaKey.bookmarks,
    label: context.l10n.activationBookmarksQuota,
  )
  ```
