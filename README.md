# Lifestreak

One tap. One grid. Build streaks. A habit tracker for iPhone, Android and the web, made with Flutter.

## Run it

```
flutter pub get
flutter run
flutter test
```

Needs Flutter 3.50.4 or newer. `flutter build web --dart-define=PREVIEW=true` makes the browser preview, which offers sample habits and leaves accounts out.

## What works

- **Today:** one tap marks a habit done, a second tap undoes it. Hold a habit to edit it.
- **Heatmap:** last 90 days, week, month, quarter and year, in green or red to green. Pick a past day and use the pen to correct it.
- **Streaks:** per habit and per day, with bronze, silver and gold at 7, 30 and 100 days.
- **Rewards:** a full-screen moment once a day when every habit is done, a perfect week after seven of those, and a card on the day a streak badge is earned.
- **Reminders:** a message at the times you choose, quiet once every habit is done. On iPhone and Android only.
- **Lifestreak Pro:** free for 3 habits and 1 reminder, without limits with the yearly plan. If Pro ends, nothing already there is taken away.
- **Settings:** light, dark or system look, heatmap colours, first day of the week.
- **Account (optional):** sign in with an email and password through Firebase, choose a new password by email, sign out, delete the account.
- **Syncing (optional):** while signed in, habits and ticks are kept the same on every device. The app works offline and catches up later. If two devices change the same thing, the later change wins.

A score is the number of habits done. Habits are always saved on the device; syncing adds a copy in the account.

## Setting up Firebase

Accounts and syncing use Firebase Authentication and Cloud Firestore, on the free plan and without Cloud Functions.

The project is `lifestreak-ddd98`, with its database in Singapore. The web, iPhone and Android apps are registered there, and their public values are in `lib/firebase_config.dart`.

`firestore.rules` lets each person reach only their own habits. After changing it, publish it with `firebase deploy --only firestore:rules --project lifestreak-ddd98`.

To try it on one computer without the real project, run `firebase emulators:start --project demo-lifestreak`, then `flutter run -d chrome --dart-define=EMULATOR=true`.

## Selling Pro

The plan's name in the App Store and Google Play is `lifestreak_pro_yearly`. The app shows whatever price the store gives.

To try buying it without a real account or money, open `ios/Runner.xcworkspace` in Xcode and press Run: `ios/Runner/Pro.storekit` stands in for the App Store. It isn't used by `flutter run`.

The app asks the store on the phone whether Pro is active. There is no server that checks it as well.

## The icon

`design/icon-light.svg` is the source, with dark and tinted versions for iPhone beside it. The images made from it are in `ios/Runner/Assets.xcassets`, `android/app/src/main/res` and `web`.

## Not built yet

- **Friends.** The earlier screen showed sample people only, so it was taken out until there is something behind it.
- Shared habits.
- Buying Pro and reminders on Android are written but not tried yet.
- Reminders are planned up to 30 days ahead. Where clocks change in summer, they can be an hour off until the app is next opened.

## Where things are

- `lib/core`: dates, scores and streaks, storage, colours, icons, shared pieces of the interface
- `lib/features`: one folder for each part of the app
- `test/progress_test.dart`: the scoring and streak rules
- `test/app_test.dart`: the app used from the outside
- `lib/features/welcome/preview.dart`: what stands in for the store and reminders in the browser preview
- `test/sync_test.dart`: syncing between devices, with a pretend cloud
- `docs`: the help page, Privacy Policy and Terms for the web, which the App Store asks for. `test/website_test.dart` keeps the last two the same as in the app. They are online at https://irafiqzfie.github.io/lifestreak/, from the `gh-pages` branch; after changing `docs`, update it with `git subtree push --prefix docs origin gh-pages`
- `web-app`: an earlier, separate web version, unchanged

Data saved by the first version of the app opens in this one: the storage layout is the same.
