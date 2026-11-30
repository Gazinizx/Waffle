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

The repository contains the initial Flutter customer app shell and a cream/chocolate/caramel visual direction. Product data and navigation are currently presentation-only placeholders; authentication, live catalog, cart, checkout, order processing, business tools, and admin tools are not connected yet.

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
