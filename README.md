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

- **First steps:** a new person picks up to three habits, tries a tap that doesn't count, and can choose a reminder time. Nothing is saved until the last step. Signing in skips it.
- **Today:** one tap marks a habit done, a second tap undoes it. Hold a habit to edit it.
- **Days that count:** a habit counts every day, or on the days of the week picked for it. Other days are rest days: they never break a streak, lower a score or spoil a perfect day, and the heatmap leaves them blank when nothing was planned. Doing a habit on its rest day counts as usual. Changed days hold from today on.
- **Pausing:** a paused habit counts on no day until it's started again. Its history stays and its streak waits. It still counts as one of the 3 free habits.
- **Order:** drag habits into your own order, from Arrange on Today or from Settings. On Today, finished habits move to the end and are muted, a second after the last tap. Unticked ones go back to their place, and each day starts in your own order.
- **Heatmap:** last 90 days, week, month, quarter and year, in green or red to green, with a button on the card to swap. Pick a past day and use the pen to correct it.
- **Streaks:** per habit and per day, with bronze, silver and gold at 7, 30 and 100 days.
- **Rewards:** a full-screen moment once a day when every habit is done, a perfect week after seven of those, and a card on the day a streak badge is earned.
- **Daily message:** one short line on Today after the first tick, the same all day.
- **Last week:** a card on Today when a new week starts, until it is opened. Later it is under Your week.
- **Rounds:** a stretch of 7, 14 or 30 days over all habits, started from Your week. When it ends, look back and start again, or don't.
- **Statistics:** how much of what you could do you did, over 30 days, 90 days, a year or everything, with the best and hardest weekday, every habit on its own, and your records. They stop at yesterday, as today isn't over.
- **Challenges:** a number to reach in 7, 14 or 30 days: habits done, perfect days, or one habit. Started from Your week.
- **Challenges with a friend:** who does the most, who has the most perfect days, or a number to reach together. It starts on the day the friend says yes, and only counts what friends already see of each other.
- **Titles:** names such as Reader or Steady One, earned by what you keep doing. Pick one to go by; friends see that one.
- **Export:** a spreadsheet (CSV) with every day and every habit, from Settings. Comes with Pro.
- **Meaningful days:** the star on the heatmap marks a day. Friends never see these.
- **When a streak ends:** after three days or more, a card on Today opens a page to look back and close it, or to fill in a forgotten yesterday.
- **Reminders:** a message at the times you choose, quiet once every habit is done. A habit can also have a reminder of its own, which says its name and is quiet on its rest days and once it's done. Up to 6 a day for everything and 12 in all, kept on each device. On iPhone and Android only.
- **Friends:** swap a code, say yes, and compare your day, week, month, quarter and year, or see every day on a full heatmap. Friends see daily totals, streaks and your name, never the names of your habits. Removing a friend also changes your code.
- **Shared habits:** offer a new habit, or one you already have, to a friend, who can join or say no. A habit you already had keeps its history, which the friend can see. One tick counts for both, or you each tick your own: then you see each other's ticks and score only yours. Either of you can change that for both, from that day on. Where one tick counts for both and both ticked, undoing asks first and undoes both. Rest days and pauses are each person's own. Whoever stops sharing leaves the other a copy with its history.
- **Snooze:** one gentle reminder a day to a friend about an unfinished shared habit. It shows inside their app; there is no message on the lock screen, because that needs a server.
- **Lifestreak Pro:** free for 3 habits and 1 reminder, without limits and with friends and exporting in the yearly plan. The free reminder can be a daily one or a habit's own. If Pro ends, nothing already there is taken away.
- **Motion:** every kind of action moves in its own way, the same on every page. The list is at the top of `lib/core/motion.dart`. Nothing moves when the phone is set to reduce motion.
- **Home Screen widgets (iPhone, iOS 17 or newer):** Today, in three sizes, with the half ring, the streak and habits to tick without opening the app. Heatmap, in two sizes, with the last weeks.
- **Settings:** light, dark or system look, heatmap colours, first day of the week.
- **Account (optional):** sign in with an email and password through Firebase, choose a new password by email, sign out, delete the account.
- **Syncing (optional):** while signed in, habits, ticks, rounds and meaningful days are kept the same on every device. The app works offline and catches up later. If two devices change the same thing, the later change wins.

A score is the number of habits done. Habits are always saved on the device; syncing adds a copy in the account.

## Setting up Firebase

Accounts and syncing use Firebase Authentication and Cloud Firestore, on the free plan and without Cloud Functions.

The project is `lifestreak-ddd98`, with its database in Singapore. The web, iPhone and Android apps are registered there, and their public values are in `lib/firebase_config.dart`.

`firestore.rules` lets each person reach only their own habits, and lets two people who agreed to be friends reach their totals and shared habits. The notes in `lib/features/friends/friends_remote.dart` say what is kept where. After changing the rules, publish them with `firebase deploy --only firestore:rules --project lifestreak-ddd98`.

To try it on one computer without the real project, run `firebase emulators:start --project demo-lifestreak`, then `flutter run -d chrome --dart-define=EMULATOR=true`.

## Switching on Sign in with Apple

It is written, but off: Apple only gives this ability to apps in its paid Developer Program. Until then the button doesn't show, and everything else works as before. To switch it on:

1. On developer.apple.com, turn on Sign in with Apple for `app.lifestreak.my`, then make a Services ID and a Sign in with Apple key.
2. In the Firebase console, under Authentication, Sign-in method, turn on Apple. Fill in the Services ID, the team ID, the key ID and the key: without them, Apple isn't told when someone deletes their account. The key is a secret, so never put it in this repository.
3. In Xcode, add the Sign in with Apple capability to Runner.
4. Build with `--dart-define=APPLE_SIGN_IN=true`.
5. Try it on a real iPhone: signing in, closing Apple's window, hiding the email address, and deleting the account.

It is for iPhone only. Someone who hides their email address from Lifestreak gets a new account, even if they already had one with a password. For password reset emails to reach hidden addresses, add Firebase's sender address to Apple's private email relay.

## Selling Pro

The plan's name in the App Store and Google Play is `lifestreak_pro_yearly`. The app shows whatever price the store gives.

To try buying it without a real account or money, open `ios/Runner.xcworkspace` in Xcode and press Run: `ios/Runner/Pro.storekit` stands in for the App Store. It isn't used by `flutter run`.

The app asks the store on the phone whether Pro is active. There is no server that checks it as well.

## The widgets

They are a small separate program, in `ios/LifestreakWidget`. The app leaves it a picture of the habits (`lib/features/home_widget`), and it leaves the app what was tapped. The app takes those taps in when it next opens, so other devices and friends see them from then on. Until then the widget counts them itself, also over midnight. A shared habit that a friend ticked opens the app instead, as undoing that needs a question.

App and widget share a small storage that Apple calls an App Group, named after `LIFESTREAK_ID` in `ios/Flutter/App.xcconfig`. To sign a copy with another name or team, leave the project file alone and make `ios/Flutter/Own.xcconfig`, which git ignores:

```
LIFESTREAK_ID = your.own.name
DEVELOPMENT_TEAM = YOURTEAMID
```

## Habit icons

`habitIcons` in `lib/core/icons.dart` lists the 48 icons a habit can have. Most come from [Tabler Icons](https://tabler.io/icons) (MIT licence). Their names are saved with habits, so they must stay. A version of the app that doesn't know an icon shows a star.

## The icon

`design/icon-light.svg` is the source, with dark and tinted versions for iPhone beside it. The images made from it are in `ios/Runner/Assets.xcassets`, `android/app/src/main/res` and `web`.

## Not built yet

- Sign in with Apple is written but not switched on or tried on an iPhone.
- Snoozes on the lock screen.
- Buying Pro and reminders on Android are written but not tried yet.
- Reminders are planned up to 30 days ahead, or 5 with 12 a day, as iPhones keep at most 64. Opening the app plans them again. Where clocks change in summer, they can be an hour off until the app is next opened.

## Where things are

- `lib/core`: dates, scores and streaks, storage, colours, icons, shared pieces of the interface
- `lib/features`: one folder for each part of the app
- `lib/core/plan.dart`: on which days a habit counts, and since when. Kept with the marks, so syncing needed no new rules
- `test/plan_test.dart`: rest days, pausing, order and a habit's own reminder
- `test/extras_test.dart`: statistics, challenges, titles and exporting
- `test/motion_test.dart`: how things move, and that they don't with reduced motion
- `test/progress_test.dart`: the scoring and streak rules
- `test/app_test.dart`: the app used from the outside
- `lib/features/welcome/first_steps.dart`: what a new person sees
- `test/first_steps_test.dart`: the same, from the outside
- `lib/features/welcome/preview.dart`: what stands in for the store, reminders and friends in the browser preview
- `test/friends_test.dart`: friends and shared habits on two phones, with a pretend cloud
- `test/home_widget_test.dart`: what the app and the widgets tell each other
- `test/sync_test.dart`: syncing between devices, with a pretend cloud
- `docs`: the help page, Privacy Policy and Terms for the web, which the App Store asks for. `test/website_test.dart` keeps the last two the same as in the app. They are online at https://irafiqzfie.github.io/lifestreak/, from the `gh-pages` branch; after changing `docs`, update it with `git subtree push --prefix docs origin gh-pages`
- `web-app`: an earlier, separate web version, unchanged

Data saved by the first version of the app opens in this one: the storage layout is the same.
