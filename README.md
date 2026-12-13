# Tatlı Krizim

A Flutter-based, multi-business dessert ordering marketplace for Android and iOS.

## Product decisions

- Marketplace: multiple independent dessert businesses can join.
- Business onboarding: applications require platform-admin approval.
- Orders: business-managed delivery only; pickup is temporarily disabled.
- Payment in the first release: cash on delivery; no online payments.
- Platform commission: 0% in the first release.
- Delivery fees: each business configures its own delivery fees and zones.
- Loyalty: each business defines its own points and rewards; points are isolated per business.
- Backend: a dedicated Supabase project.
- Push notifications: Firebase Cloud Messaging on the free Spark plan.
- Git workflow: one primary branch, `main`.
- Apple rule: implement and maintain iOS source code, but do not run iOS builds, archives, signing, or publishing until the owner explicitly authorizes it.

## Implemented in the main branch

- Email/password registration and login, plus password-recovery flow.
- Business application submission and platform-admin approval/suspension.
- Active-business discovery, business/product/category search, and store catalog.
- Product option selection, single-business cart, and delivery-only cash checkout.
- Customer order history and order details.
- Business-specific loyalty wallets, earning/redemption, and coupon codes with discount and usage rules.
- Business owner tools for orders, products, stock, editable option groups and choices, neighborhood-based delivery zones with kilometre limits and per-zone ETA, delivery-center map pin, coupons, business profile, sales summary, and loyalty settings.
- Only customer and business accounts are available; staff accounts and staff management are excluded.
- Platform tools for business applications, business status, promotions, and support tickets.
- Profile, product, business-logo, and cover-image uploads to the Supabase Storage bucket `wafflecim-images`, with file-size/type checks and owner-scoped policies.
- Firebase Messaging token registration and a secured `send-order-notification` Edge Function for new orders and order-status updates.
- Database-side order validation, delivery-only enforcement, neighbourhood/radius coverage checks, status transitions, loyalty handling, and row-level security.

## Still required before release verification

These items are configuration or end-to-end verification tasks, not claims of completed production testing:

- Add Firebase Android and iOS app configuration files. The Android Google Services Gradle plugin and native Firebase setup are intentionally held until the real Firebase files are available.
- Add the `FIREBASE_SERVICE_ACCOUNT` secret to Supabase Edge Function secrets so the notification function can send FCM messages.
- Add `com.gazinizx.wafflecim://auth-callback` to Supabase Auth's redirect URL allowlist.
- Register the intended platform-admin account, then provision its user ID in `platform_admins`.
- Test sign-up/sign-in, password recovery, image upload, ordering, status transitions, loyalty/coupons, and push notifications on a physical Android device.
- Review production Android signing before store distribution. The current Android Gradle template uses the debug signing configuration and is not a Play Store signing setup.

The CI workflow has passed Flutter analysis and widget tests for the current release-candidate commit. This is not a substitute for physical-device or production acceptance testing. No Android release APK has been built from this candidate yet.

## Local development

Install Flutter (3.27+), then run:

```sh
flutter pub get
flutter analyze
flutter test
flutter run
```

Do not add production secrets, Supabase service-role keys, Firebase private credentials, or signing material to this repository.
