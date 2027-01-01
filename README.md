# Tatlı Krizim

A Flutter-based, multi-business dessert ordering marketplace for Android and iOS.

## Product decisions

- Marketplace: multiple independent dessert businesses can join.
- Business onboarding: applications require platform-admin approval.
- Orders: business-managed delivery only; pickup is temporarily disabled.
- Payment in the first release: cash on delivery; no online payments.
- Platform commission: 0% in the first release.
- Delivery fees: each business configures its own delivery fees and zones.
- Loyalty cards are off by default. Each shop sets a stamp goal, minimum spend and reward.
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
- Shop-specific stamp cards, in-store rewards and coupon codes with discount and usage rules.
- Business owner tools for orders, products, stock, editable option groups and choices, neighborhood-based delivery zones with kilometre limits and per-zone ETA, delivery-center map pin, coupons, business profile, sales summary, and loyalty settings.
- Only customer and business accounts are available; staff accounts and staff management are excluded.
- Platform tools for business applications, business status, promotions, and support tickets.
- Profile, product, business-logo, and cover-image uploads to the Supabase Storage bucket `wafflecim-images`, with file-size/type checks and owner-scoped policies.
- Firebase Messaging token registration and a secured `send-order-notification` Edge Function for new orders and order-status updates.
- Database-side order validation, delivery-only enforcement, neighbourhood/radius coverage checks, status transitions, loyalty handling, and row-level security.

## Release verification

- Android and iOS Firebase client configuration files are in the native project directories. Check FCM delivery on Android and confirm that the Supabase notification function has its server-side service account secret.
- Confirm that the Supabase Auth redirect allowlist includes `com.gazinizx.wafflecim://auth-callback` and test password recovery from an email link.
- On a physical Android device, check registration, image upload, delivery coverage, coupon and stamp awards, order status changes, push notifications and account deletion requests with test accounts.
- The Play Store workflow requires the existing upload key in GitHub Actions secrets. The test APK is signed separately. Check the next version code in Play Console before upload. See [Android release instructions](docs/STORE_RELEASE.md).
- Run `node web/verify.mjs` for both web panels. The standalone business panel is in `web/index.html`.

## Local development

Use Flutter 3.47+ with Dart 3.13+ and run the following commands.

```sh
flutter pub get
flutter analyze --no-fatal-infos
flutter test
flutter run
```

Do not add production secrets, Supabase service-role keys, Firebase private credentials, or signing material to this repository.

## Stamp cards

Apply `supabase/migrations/20270101122115_store_stamp_cards.sql` before releasing 1.0.4. Existing point balances and previous orders are untouched. Owners enable the program in Settings. Orders placed while active earn one stamp on completion if the final amount meets the minimum. A paused program still accepts earned rewards. Changes to the goal, reward and minimum apply to the next card for customers with partial progress.

At the register, verify the sale before accepting a customer's five-minute code. Enter the amount for a stamp or confirm handover for a reward. The code identifies the operation. There is no POS integration to verify a physical receipt automatically.

Run `test/sql/stamp_cards.sql` only with the isolated fixture described in `test/sql/run_stamps.mjs`.
