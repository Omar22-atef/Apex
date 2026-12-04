![Apex Logo](assets/images/apex_logo.png)

# Apex – Club Management Application

**Apex** is a Flutter-based club management application designed to simplify the way members interact with club services. It provides a centralized platform for managing memberships, booking facilities, discovering events, inviting guests, and making payments.

The application also includes an administrative dashboard for managing club operations.

## Features

### Member Features

- **Authentication:** Register and log in using email/password or Google Sign-In.
- **Profile Management:** View and update personal information and profile pictures.
- **Membership Management:** Browse membership plans, view subscription details, renew memberships, and check membership history.
- **Facility Booking:** Explore available facilities, check booking availability, make reservations, and manage bookings.
- **Event Management:** Browse upcoming events, view event details, register, and manage event registrations.
- **Guest Passes:** Create guest invitations with selected access permissions, generate QR-based passes, and view invitation history.
- **Online Payments:** Pay for bookings and memberships securely through Stripe.
- **Payment History:** View previous transactions and payment receipts.
- **Notifications:** Receive updates about bookings, payments, and membership activities.

### Admin Features

The application provides a dedicated administration dashboard for managing:

- Members and account statuses.
- Membership plans and subscriptions.
- Club facilities.
- Events and registrations.
- Facility bookings.
- Guest invitations.
- Payments and transactions.

## Technology Stack

| Category | Technologies |
|---|---|
| Mobile Development | Flutter, Dart |
| Backend | Supabase |
| Database | PostgreSQL |
| Authentication | Supabase Auth, Google Sign-In |
| Storage | Supabase Storage |
| Serverless Functions | Supabase Edge Functions |
| Payment Integration | Stripe, Flutter Stripe |
| QR Code Generation | qr_flutter |
| PDF Generation | pdf, printing |
| Image Handling | image_picker |
| UI Typography | Outfit Font |

## Project Structure

The project follows a feature-based architecture to keep the code organized, modular, and maintainable.

```text
lib/
├── core/
│   ├── config/
│   ├── constants/
│   ├── routes/
│   ├── theme/
│   ├── utils/
│   └── widgets/
│
├── features/
│   ├── admin/
│   ├── auth/
│   ├── booking/
│   ├── events/
│   ├── guests/
│   ├── home/
│   ├── notifications/
│   ├── payments/
│   ├── profile/
│   ├── splash/
│   └── subscriptions/
│
└── shared/
    └── widgets/

supabase/
├── functions/
└── migrations/

assets/
├── fonts/
└── images/

docs/
```

## Getting Started

### Prerequisites

Before running the application, ensure you have:

- Flutter SDK installed.
- Dart SDK compatible with the project requirements.
- Android Studio or Visual Studio Code.
- A configured Android or iOS emulator, or a physical device.
- A Supabase project.
- Stripe account (for testing payments).

### 1. Clone the Repository

```bash
git clone https://github.com/Omar22-atef/Apex.git
```

Navigate to the project directory:

```bash
cd Apex
```

### 2. Install Dependencies

```bash
flutter pub get
```

### 3. Configure Supabase

Configure your Supabase project credentials and Google OAuth client IDs in the application configuration.

Enable the required authentication providers and configure the database, storage buckets, and permissions.

### 4. Apply Database Migrations

Link the project to your Supabase instance:

```bash
supabase login
supabase link --project-ref YOUR_PROJECT_REF
```

Apply the database migrations:

```bash
supabase db push
```

### 5. Configure Stripe

The application uses Stripe in Test Mode for membership and booking payments.

Provide your Stripe publishable key:

```bash
flutter run --dart-define=STRIPE_PUBLISHABLE_KEY=pk_test_YOUR_KEY
```

Configure the Stripe secret key securely through Supabase Edge Function secrets. Never expose the secret key in the Flutter application.

Deploy the required Edge Functions:

```bash
supabase functions deploy create-payment-intent
supabase functions deploy finalize-payment
supabase functions deploy refund-booking-payment
supabase functions deploy stripe-webhook --no-verify-jwt
```

For additional payment configuration details, refer to:

`docs/membership_payments_notifications.md`

### 6. Run the Application

Start an emulator or connect a physical device, then execute:

```bash
flutter run
```

## Payment Integration

Apex integrates Stripe PaymentSheet to process membership and facility booking payments.

The payment workflow includes:

1. Creating a payment request.
2. Retrieving the payment amount from the database through a server-side function.
3. Processing the transaction using Stripe PaymentSheet.
4. Confirming the payment through Supabase Edge Functions.
5. Recording the transaction and generating the payment receipt.
6. Updating the relevant membership or booking status.

**Note:** Card payments through Stripe PaymentSheet are supported on Android and iOS. Other supported Flutter platforms can run the application without the in-app card checkout functionality.

## Useful Commands

```bash
# Install dependencies
flutter pub get

# Run the application
flutter run

# Analyze the project
flutter analyze

# Run automated tests
flutter test

# Clean build files
flutter clean
```

## Security

- Stripe secret keys must remain on the server side.
- Supabase service-role keys must never be exposed in client-side code.
- Database access is controlled through Supabase Row Level Security (RLS).
- Stripe Test Mode should be used during development and testing.

---

**Apex – Simplifying Club Management Through Technology.**
