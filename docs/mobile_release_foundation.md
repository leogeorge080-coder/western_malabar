# Mobile Release Foundation

This app is not ready for Play Store / App Store upload until the release foundation below is finished and verified.

## Stable app identities

- Android package id: `com.malabarhub.app`
- iOS bundle id: `com.westernmalabar.westernMalabar`

Do not change these casually once store records, payment setup, and deep links are tied to them.

## Android release signing

The Android release build now supports a local `key.properties` file.

1. Copy [android/key.properties.example](/C:/Users/leoge/western_malabar/android/key.properties.example) to `android/key.properties`
2. Fill in:
   - `storeFile`
   - `storePassword`
   - `keyAlias`
   - `keyPassword`
3. Place your upload keystore at the referenced path

Current behavior:
- if `android/key.properties` exists, release uses the real upload key
- if it does not exist, release falls back to debug signing for local testing only

That fallback is not acceptable for store upload.

## Android network security

Global cleartext traffic is now disabled in [AndroidManifest.xml](/C:/Users/leoge/western_malabar/android/app/src/main/AndroidManifest.xml).

If any API or asset still depends on plain `http://`, migrate it to HTTPS before release.

## Crash and error monitoring plan

Choose one provider before release:
- Firebase Crashlytics
- Sentry

Minimum production setup:
1. capture Flutter uncaught errors
2. capture platform errors
3. capture Stripe payment failures
4. capture Supabase Edge Function failures
5. tag environment: `dev`, `staging`, `prod`
6. tag app version and build number

Recommended event set:
- checkout_started
- payment_sheet_opened
- payment_sheet_failed
- payment_intent_created
- order_placed
- order_place_failed
- promo_apply_failed
- saved_card_added
- saved_card_removed

## Monitoring note

The app now has an internal monitoring wrapper at [error_monitoring.dart](/C:/Users/leoge/western_malabar/lib/app/error_monitoring.dart), but third-party crash SDK activation is deferred until the Android plugin matrix is stabilized.

Reason:
- the current mobile plugin set, especially barcode scanning, is sensitive to Kotlin/Gradle compatibility
- forcing Sentry immediately caused Android build instability

Recommendation:
- keep the wrapper
- re-enable Sentry or Crashlytics after dependency stabilization

## Payments

Saved cards and Google Pay groundwork are implemented.

Still required before final iOS release:
- add `STRIPE_MERCHANT_IDENTIFIER` to `.env`
- configure Apple Pay capability in Xcode
- create `Runner.entitlements` with Apple Pay merchant id if Apple Pay is part of launch scope

## Final pre-upload checklist

1. real Android release key configured
2. release APK/AAB builds successfully
3. iOS archive builds successfully
4. privacy policy URL is ready
5. support email/URL is ready
6. payments tested on real devices
7. Google sign-in tested in release mode
8. camera/location permissions tested in release mode
9. Supabase production env values confirmed
10. crash monitoring enabled
