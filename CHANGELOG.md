# Changelog

## v0.1.0 – 2026-12-15

First release of `ucd`, which gets macOS Universal Clipboard working again and shows whether it works.

- Restarts the per-user agents behind the clipboard (`pboard`, `useractivityd`, `sharingd`), checks the result, and lets you prove the transfer in both directions (`ucd test`, `ucd test --check`).
- Works at user level only: no `sudo`, no change to system settings, managed preferences or profiles, and no clipboard content printed except its own test marker.
