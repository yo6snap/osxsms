<!--
SPDX-FileCopyrightText: 2026 Olivier Parra
SPDX-FileContributor: Claude (Anthropic)
SPDX-License-Identifier: MIT
-->

# 0009. Mouse, trackpad and keys come from AppKit

Status: accepted on 2026-12-17

## Context

With SwiftUI gestures on macOS 27, the player cannot turn around the shelf and
zoom at the same time: one gesture blocks or cancels the other. And the emulator
reads the keys as characters, so its two buttons are side by side on a French
keyboard, and far apart on an American one. They are also crossed: the key
meant for button 1 sends button 2, because the core calls `INPUT_BUTTON1` the
bit of button 2.

## Decision

- The shelf and the game read AppKit events, where a drag and a pinch do not
  know each other. The mouse wheel zooms like a pinch.
- The keys of the game are positions on the keyboard, not characters:

| Console | Position, US keyboard | Same key, French keyboard |
|---|---|---|
| Direction pad | arrows | arrows |
| Button 1 | Z | W |
| Button 2 | X | X |
| Pause | P | P |
| Reset | R | R |
| Back to the shelf | Escape | Échap |

- Buttons 1 and 2 sit as on the pad of the console: 1 on the left, 2 on the
  right.

## Consequences

- The app draws its window with SwiftUI and handles its input itself.
- The keys are the same for everybody. Choosing them is for later, with the
  gamepad.
