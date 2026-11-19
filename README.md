# CCD Raffle App

A staff-operated mobile app (Flutter, iOS + Android) that lets a Cars & Coffee Darien ticket seller take Square Tap to Pay payments in person and have each sale land as a real WooCommerce order on carsandcoffeedarien.com — so the existing `ccd-raffle` plugin's ticket numbering, pot tracking, and winner SMS all fire automatically, the same as a web purchase.

See `C:\Users\richm\.claude\plans\parallel-plotting-moonbeam.md` for the full project plan (context, architecture, setup checklist, phased roadmap).

## Layout

- `docs/` — API contract and Eric's account-setup checklist, kept in sync with what's actually implemented/done.
- `wordpress-plugin-patch/` — the files this project adds to or modifies on the live `ccd-raffle` plugin on `bitnami@52.207.187.104` (`class-ccd-raffle-app-api.php` is new; `class-ccd-raffle-meta-box.php` is the plugin's existing event meta box, extended with the day-of parking product picker). This is the canonical source; the rest of the live plugin itself is not tracked here.
- `mobile/` — the Flutter app.

## Status

Live and running on Eric's physical iPhone. Core sale flow (raffle tickets + day-of parking passes), real Square Tap to Pay SDK wired on both platforms, branded with Cars & Coffee Darien's logo. Blocked only on Apple granting the Tap to Pay on iPhone entitlement before a real charge can go through — see `docs/setup-checklist.md`.
