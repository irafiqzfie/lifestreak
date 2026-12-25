# Lifestreak

One tap. One grid. Build streaks. A habit tracker for iPhone, Android and the web, made with Flutter.

## Run it

```
flutter pub get
flutter run
flutter test
```

Needs Flutter 3.50 or newer. `flutter build web --dart-define=PREVIEW=true` makes the browser preview, which offers sample habits and leaves accounts out.

## What works

- **Today:** one tap marks a habit done, a second tap undoes it. Hold a habit to edit it.
- **Heatmap:** last 90 days, week, month, quarter and year, in green or red to green. Pick a past day and use the pen to correct it.
- **Streaks:** per habit and per day, with bronze, silver and gold at 7, 30 and 100 days.
- **Settings:** light, dark or system look, heatmap colours, first day of the week.
- **Account (optional):** sign in with an email and password through Firebase, choose a new password by email, sign out, delete the account. Hidden until `lib/firebase_config.dart` is filled in.
- **Syncing (optional):** while signed in, habits and ticks are kept the same on every device. The app works offline and catches up later. If two devices change the same thing, the later change wins.

A score is the number of habits done. Habits are always saved on the device; syncing adds a copy in the account.

## Setting up Firebase

Accounts and syncing use Firebase Authentication and Cloud Firestore, on the free plan and without Cloud Functions.

1. In the Firebase project, turn on Email/Password sign-in and create a Firestore database.
2. Publish `firestore.rules`. They let each person reach only their own habits.
3. Register the web, iPhone and Android apps, and put their values in `lib/firebase_config.dart`. A platform without values runs without accounts.

To try it on one computer without the real project, run `firebase emulators:start --project demo-lifestreak`, then `flutter run -d chrome --dart-define=EMULATOR=true`.

## Not built yet

- **Friends.** The earlier screen showed sample people only, so it was taken out until there is something behind it.
- Reminders, Pro and shared habits.

## Where things are

- `lib/core`: dates, scores and streaks, storage, colours, icons, shared pieces of the interface
- `lib/features`: one folder for each part of the app
- `test/progress_test.dart`: the scoring and streak rules
- `test/app_test.dart`: the app used from the outside
- `test/sync_test.dart`: syncing between devices, with a pretend cloud
- `web-app`: an earlier, separate web version, unchanged

Data saved by the first version of the app opens in this one: the storage layout is the same.
