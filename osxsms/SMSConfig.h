//
//  SMSConfig.h
//  iossms
//
//  Created by Olivier PARRA on 25/11/12.
//  SPDX-FileCopyrightText: 2012 Olivier Parra
//  SPDX-FileContributor: Claude (Anthropic)
//  SPDX-License-Identifier: MIT
//

#import <Foundation/Foundation.h>

#include "region.h"

@interface SMSConfig : NSObject
@property (assign) bool useFM;
@property (assign) region_t region;
@property (assign) bool isSoundEnabled;
@property (retain) NSURL *romURL;

- (id)init;

@end
