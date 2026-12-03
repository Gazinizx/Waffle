# Wafflecım

A Flutter-based, multi-business waffle ordering marketplace for Android and iOS.

## Product decisions

- Marketplace: multiple independent waffle businesses can join.
- Business onboarding: applications require platform-admin approval.
- Orders: pickup and business-managed delivery.
- Payment in the first release: cash at pickup or delivery; no online payments.
- Platform commission: 0% in the first release.
- Delivery fees: each business configures its own delivery fees and zones.
- Loyalty: each business defines its own points and rewards; points are isolated per business.
- Backend: a dedicated Supabase project.
- Push notifications: Firebase Cloud Messaging on the free Spark plan.
- Git workflow: one primary branch, `main`.
- Apple rule: implement and maintain iOS source code, but do not run iOS builds, archives, signing, or publishing until the owner explicitly authorizes it.

## Current implementation

The Flutter app is connected to the Wafflecım Supabase project and currently includes:

- Email/password registration and login, plus password-reset email request.
- Business application submission, platform-admin approval/suspension, active campaign management, and support-ticket handling.
- Live active-business discovery, business/product/category search, and store catalog.
- Product option selection, single-business cart, and cash checkout for pickup or business-managed delivery.
- Customer order history and order details.
- Customer loyalty wallets and transaction history; points are awarded only after completed orders, can be redeemed as a business-specific checkout discount, and are refunded if the order is rejected or cancelled. Business coupon codes support fixed/percentage discounts, minimum baskets, and usage limits.
- Business owner panel for order status updates, product CRUD with stock controls and option groups, staff management, delivery-zone management, coupon creation/activation, business profile editing, sales summary, and loyalty earning/redemption settings.
- Row-level security and database-side order validation/status-transition rules.

The repository is still being completed. The following are not yet release-verified or implemented end to end:

- Push notifications (Firebase project configuration and server-side FCM credentials are not present in this repository).
- Product/business/profile image uploads to Supabase Storage; product image URL entry is available instead.
- Editing/deleting existing option groups and choices beyond availability toggles.
- Full device-based customer/business/admin acceptance testing. The connected database currently has no seeded business, product, order, or account data. The platform-admin account must be registered and provisioned before the admin panel can be integration-tested.
- Supabase Auth redirect allowlist still needs the exact URI `com.gazinizx.wafflecim://auth-callback` added in the dashboard before password-recovery links can return to the app.

Do not treat an item above as complete until it has passed the relevant integration/device test.

## Planned delivery sequence

1. Flutter foundation and customer navigation.
2. Supabase schema, authentication, profile and business membership.
3. Marketplace discovery and business catalog.
4. Product customization and single-business cart.
5. Cash checkout, pickup/delivery rules and order lifecycle.
6. Business order and catalog management.
7. Business-scoped loyalty and rewards.
8. Admin approval and marketplace operations.
9. Android verification and release preparation.
10. iOS source validation only until explicit build authorization.

## Local development

Install Flutter (3.27+), then run:

```sh
flutter pub get
flutter analyze
flutter test
flutter run
```

Do not add production secrets, Supabase service-role keys, Firebase private credentials, or signing material to this repository.
