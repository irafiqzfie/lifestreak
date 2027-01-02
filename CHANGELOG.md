# Changelog

## Unreleased

- New design for every screen, with titles and scores in Archivo at its normal width
- Scores are now the number of habits done, as the PRD says (they were 0 to 3 for each day)
- The app opens without an account; signing in is optional
- Accounts moved from Supabase to Firebase, with an email and password instead of an emailed link
- Syncing between devices, for people who sign in
- App icon and opening screens
- Daily reminders, quiet once every habit is done
- Perfect Day, Perfect Week and new badge moments
- Lifestreak Pro: 3 habits and 1 reminder are free, a yearly plan lifts the limits
- Small movements and touches, one for each kind of action, on every page
- Statistics, challenges alone or with a friend, titles, and exporting to a spreadsheet
- Home Screen widgets for iPhone: Today, with habits to tick, and Heatmap
- Heatmaps follow the dark look, with colours made for it, and swap between green and red to green with a button
- Finished habits move to the end of Today and step back
- Privacy Policy and Terms rewritten to match the app
- Help page, Privacy Policy and Terms as web pages
- Made for iPhone; on an iPad it opens as an iPhone app
- Removed the sample Friends screen and the earlier sync code that had no server (see README)
- Now needs Flutter 3.50.4, iOS 15

- feat: Add `HabitLoggerScreen` UI (one-tap completion)
- feat: Wire UI to in-memory `flutter_riverpod` provider (`habitListProvider`)
- chore: Wire `ProviderScope` in `lib/main.dart`
- docs: Add brief plan and TODOs for Riverpod integration
- test: Verified running on Chrome (UI-only)

