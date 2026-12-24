//
//  OALSoundSystem.m
//  iossms
//
//  Created by Olivier PARRA on 28/11/12.
//  SPDX-FileCopyrightText: 2012 Olivier Parra
//  SPDX-License-Identifier: MIT
//

#import "OALSoundSystem.h"


static id oalSoundSystemInstance = nil;


@interface OALSoundSystem () {
  ALCcontext *_context;
  ALCdevice *_device;
}
@end


@implementation OALSoundSystem

- (id)init {
  if ((self = [super init]) != nil) {
    // create a new OpenAL Device : NULL specifies the default output device
    if ((_device = alcOpenDevice(NULL)) == NULL) {
      NSLog(@"Can't open audio device");
    } else {
      // create a new OpenAL Context
      if ((_context = alcCreateContext(_device, 0)) == NULL) {
        NSLog(@"Can't create audio context");
      } else {
        // make the new context the Current OpenAL Context
        if (alcMakeContextCurrent(_context) == ALC_FALSE) {
          NSLog(@"Can't make current context to OpenAL context");
        } else {
          // OpenAL initialization succeed !
          return self;
        }
      }
    }
  }
  [self release];
  return nil;
}

// -----------------------------------------------------------------------------
- (void)dealloc {
  // disconnect from device, if needed
  if (_device != NULL) {
    // destroy context, if needed
    if (_context != NULL) {
      alcMakeContextCurrent(NULL);
      alcDestroyContext(_context);
    }
    alcCloseDevice(_device);
  }
  
  [super dealloc];
}

// -----------------------------------------------------------------------------
+ (OALSoundSystem *)instance {
  if (oalSoundSystemInstance == nil) {
    oalSoundSystemInstance = [[OALSoundSystem alloc] init];
  }
  return oalSoundSystemInstance;
}

@end
