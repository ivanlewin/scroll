# Scroll

A personal macOS menu bar app, inspired by UnnaturalScrollWheels. It reverses the scroll direction of mouse wheels only. The trackpad keeps "Natural" scrolling.

## Install

1. `./install.sh` (builds, signs with a local identity, copies to `/Applications/Scroll.app`, starts it)
2. Grant **Accessibility** in System Settings → Privacy & Security.
3. Scroll with the mouse wheel.

Menu bar icon → **Settings…** turns each feature on or off. With the icon hidden, open Scroll from Applications to see the settings.

## Features and where to turn them on or off

| Feature | Where | Default |
|---|---|---|
| Scroll is on (main switch) | Settings, menu bar | on |
| Reverse vertical wheel scrolling | Settings, menu bar | on |
| Reverse horizontal wheel scrolling | Settings | off |
| Fixed scroll distance (no scroll acceleration), 1–10 lines a notch | Settings, menu bar | off, 3 lines |
| Wheel detection: standard or alternate | Settings | alternate |
| Turn off pointer acceleration | Settings | off |
| Open at login | Settings | on |
| Show menu bar icon | Settings | on |

## How it works

- **Wheel or trackpad:** a CGEvent tap on scroll events. Standard detection uses the "continuous" flag (0 for wheels with notches). Alternate detection uses the scroll phase and momentum fields, which only trackpads set. Use it when a mouse driver marks wheel events as continuous.
- **Reverse:** Scroll reverses the line, fixed-point and pixel deltas. Setting only the line delta makes macOS calculate the pixel delta again, and the speed changes.
- **Fixed distance:** Scroll sets the line delta to ±N, and macOS calculates the pixel delta from it.
- **Robust tap:** the tap runs on its own thread. Scroll turns it on again after sleep and when macOS turns it off, and makes a new tap if macOS invalidated it.
- **Pointer acceleration:** IOHIDEventSystemClient. Scroll keeps the old value and puts it back when you turn the setting off or quit Scroll.
- **Signing:** a local self-signed identity (`scripts/make-signing-cert.sh`, in `.signing/`, not the login keychain), so macOS keeps the permission across rebuilds.

## Language

English only, by choice. No localization.
