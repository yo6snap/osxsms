//
//  SMSMainView.h
//  osxsms
//
//  Created by Olivier PARRA on 17/08/13.
//  SPDX-FileCopyrightText: 2013 Olivier Parra
//  SPDX-FileContributor: Claude (Anthropic)
//  SPDX-License-Identifier: MIT
//

#import <Cocoa/Cocoa.h>


@interface SMSMainView : NSOpenGLView

// Loads a game into the console. Returns nil, or the reason why it cannot.
- (NSString *)playGame:(NSURL *)url;
// Freezes the game, picture and sound, until thaw. It is not the pause of the
// console: nothing of the console moves (docs/adr/0005-one-core-one-owner.md).
- (void)freeze;
- (void)thaw;
// Releases the keys held, when the window no longer gets them.
- (void)releaseKeys;

@end

