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
- **Account (optional):** sign in by email link through Supabase, sign out, delete the account.

A score is the number of habits done. Habits are saved on the device.

## Not built yet

- **Syncing.** The earlier code sent habits and the sign-in token to `api.lifestreak.app`. No server for it is in this repository, so that code was taken out. Syncing should use Supabase tables.
- **Friends.** The earlier screen showed sample people only, so it was taken out until there is something behind it.
- Reminders, Pro and shared habits.

## Where things are

- `lib/core`: dates, scores and streaks, storage, colours, icons, shared pieces of the interface
- `lib/features`: one folder for each part of the app
- `test/progress_test.dart`: the scoring and streak rules
- `test/app_test.dart`: the app used from the outside
- `web-app`: an earlier, separate web version, unchanged

Data saved by the first version of the app opens in this one: the storage layout is the same.
