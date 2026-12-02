# Membership, Payments (Stripe) & Notifications

This module is owned by Abdulrahman. It is connected to Supabase and Stripe in **test mode**.

## How a payment works

```
App                         Supabase Edge Functions                Stripe
 │ 1. (booking) create_booking  → booking = pending (slot held)
 │ 2. create-payment-intent ──→ reads price from DB ─────────────→ PaymentIntent
 │ 3. PaymentSheet (card form) ─────────────────────────────────────→ charge
 │ 4. finalize-payment ───────→ re-reads PaymentIntent from Stripe
 │                              finalize_stripe_payment() in DB:
 │                              subscription / booking=confirmed,
 │                              payment + receipt + notification
 │                          stripe-webhook (backup, same function, runs once)
```

- The **price always comes from the database**, never from the app.
- The app never sees card numbers. Stripe's PaymentSheet handles them.
- If the member cancels or the card is declined, the pending booking is cancelled and the slot is freed.
- When a paid booking is cancelled, a trigger marks the payment `refunded` and adds a notification. The `refund-booking-payment` function then returns the money in Stripe.
- Renewals start the day after the current `end_date` (no lost days). `end_date` is inclusive.

## Database (`supabase/migrations/module4_membership_payments_notifications.sql`)

No table, policy or grant was changed. The migration only adds:

| Object | Purpose |
|---|---|
| 4 rows in `membership_plans` | Monthly $49 / Quarterly $129 / Semi-Annual $239 / Annual $449 |
| `payment_receipt_seq` | Receipt numbers `RCPT-2026-001001` |
| `finalize_stripe_payment(...)` | Records a paid PaymentIntent. **service_role only** |
| `delete_my_notification(uuid)`, `clear_my_notifications()` | Members delete their notifications |
| `create_my_expiry_reminder()` | "Membership expiring soon" (once per period, ≤ 7 days left) |
| trigger `after_booking_cancelled_refund` | Paid booking cancelled → payment `refunded` + notification |

## One-time setup

1. **Stripe account** at https://dashboard.stripe.com (Test mode).
2. **Publishable key**: put `pk_test_...` in `lib/core/config/stripe_config.dart`, or run
   `flutter run --dart-define=STRIPE_PUBLISHABLE_KEY=pk_test_...`
3. **Secret key**: Supabase Dashboard → Edge Functions → Secrets → add
   `STRIPE_SECRET_KEY = sk_test_...`
   **Never put it in the app or in Git.**
4. **Apply the migration** (SQL Editor → paste the file → Run).
5. **Deploy the functions** with the Supabase CLI:
   ```
   supabase functions deploy create-payment-intent
   supabase functions deploy finalize-payment
   supabase functions deploy refund-booking-payment
   supabase functions deploy stripe-webhook --no-verify-jwt
   ```
6. **Webhook** (optional but recommended): Stripe → Developers → Webhooks → Add endpoint
   - URL: `https://coyqimoaxhivnsttgijk.supabase.co/functions/v1/stripe-webhook`
   - Event: `payment_intent.succeeded`
   - Copy the signing secret into Supabase secrets as `STRIPE_WEBHOOK_SECRET`.

## Test cards

| Card | Result |
|---|---|
| `4242 4242 4242 4242` | Approved |
| `4000 0000 0000 0002` | Declined |
| `4000 0025 0000 3155` | Asks for 3-D Secure |

Use any future expiry date and any CVC.

Card payments run on **Android / iOS only**. On web or Windows, the rest of the app works and the Pay button explains why it is disabled.

## Android changes (needed by `flutter_stripe`)

- `MainActivity` now extends `FlutterFragmentActivity`.
- `styles.xml` (light and night) use `Theme.AppCompat` parents.
- Added `android/app/proguard-rules.pro`.

After pulling, run `flutter clean && flutter pub get`, then rebuild. Hot reload is not enough.

## Using it from other features

```dart
// Pay for something
Navigator.pushNamed(context, AppRoutes.payment,
    arguments: PaymentRequest.booking(BookingDraft(...)));

// Bell with unread badge
AppBar(actions: const [NotificationBellButton()])

// Refresh notifications after your own feature inserts one
NotificationController.instance.load();
```
