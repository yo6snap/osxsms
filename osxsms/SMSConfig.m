//
//  SMSConfig.m
//  iossms
//
//  Created by Olivier PARRA on 25/11/12.
//  SPDX-FileCopyrightText: 2012 Olivier Parra
//  SPDX-FileContributor: Claude (Anthropic)
//  SPDX-License-Identifier: MIT
//

#import "SMSConfig.h"

@implementation SMSConfig
@synthesize useFM = _useFM;
@synthesize region = _region;
@synthesize isSoundEnabled = _isSoundEnabled;
@synthesize romURL = _romURL;

- (id)init {
  if ((self = [super init]) != nil) {
    self.useFM = false;
    self.region = REGION_US;
    self.isSoundEnabled = true;
    self.romURL = nil;
  }
  return self;
}
@end
