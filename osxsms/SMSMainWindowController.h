//
//  SMSMainWindowController.h
//  osxsms
//
//  Created by Olivier PARRA on 17/08/13.
//  SPDX-FileCopyrightText: 2013 Olivier Parra
//  SPDX-License-Identifier: MIT
//

#import <Cocoa/Cocoa.h>

#import "SMSMainView.h"


@interface SMSMainWindowController : NSWindowController

@property (assign) IBOutlet SMSMainView *mainView;

@end
