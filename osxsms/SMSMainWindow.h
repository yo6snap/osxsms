// SPDX-FileCopyrightText: 2026 Olivier Parra
// SPDX-FileContributor: Claude (Anthropic)
// SPDX-License-Identifier: MIT

#import <Cocoa/Cocoa.h>

// The window of the game. It covers the screen where the player is, on black,
// and stays in the same Space: the full screen of macOS has a Space of its own,
// and the game would slide in from the side. View > Exit Full Screen makes it an
// ordinary window, and osxsms remembers what the player chose.
@interface SMSMainWindow : NSWindow
@end
