# Field Visits

A small Flutter take-home app for logging shop visits when connectivity is unreliable.

## Run

Install Flutter, then from this directory run:

```sh
flutter pub get && flutter run
```

Run the tests with `flutter test`.

## What it does

- **Today's visits:** displays the visits logged on the current local date, including outcome, note, time, and sync state.
- **Log a visit:** validates a shop name and captures an outcome and optional note.
- **Offline persistence:** serializes visits to local app preferences immediately; they remain after an app restart.
- **Sync demo:** a local stub marks visits as synced after a short delay. No network or real server is used. To demonstrate retry, enter a shop name containing `[fail]`; the stub will fail deterministically and the visit remains saved as pending. Use Retry sync on that visit or the sync icon to retry pending visits.

## Design notes

Local persistence is the source of truth. A visit is saved before the sync attempt, so sync failure cannot lose a visit. The stub is deliberately small and replaceable with a real API client and durable outbox later. The current UI shows today's visits and retains older visits on device for future history support.

## With more time

I would add connectivity-aware background sync with exponential backoff and idempotency keys, then add a shop-front photo flow. The current retry is manual and the local stub only simulates server outcomes.
