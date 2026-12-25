# Changelog

## Unreleased

- New design for every screen
- Scores are now the number of habits done, as the PRD says (they were 0 to 3 for each day)
- The app opens without an account; signing in is optional
- Syncing between devices through Supabase, for people who sign in
- Deleting an account no longer writes the request, with its sign-in token, to the server log
- Removed the sample Friends screen and the earlier sync code that had no server (see README)
- Now needs Flutter 3.50, iOS 15

- feat: Add `HabitLoggerScreen` UI (one-tap completion)
- feat: Wire UI to in-memory `flutter_riverpod` provider (`habitListProvider`)
- chore: Wire `ProviderScope` in `lib/main.dart`
- docs: Add brief plan and TODOs for Riverpod integration
- test: Verified running on Chrome (UI-only)

