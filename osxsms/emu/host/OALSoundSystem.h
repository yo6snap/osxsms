//
//  OALSoundSystem.h
//  iossms
//
//  Created by Olivier PARRA on 28/11/12.
//  SPDX-FileCopyrightText: 2012 Olivier Parra
//  SPDX-License-Identifier: MIT
//

#import <Foundation/Foundation.h>

#import <OpenAL/al.h>
#import <OpenAL/alc.h>


#define AL(call) do { \
  ALenum err; \
  call; \
  if ((err = alGetError()) != AL_NO_ERROR) { \
    NSLog(@"%s:%d:%s error: %s", __FILE__, __LINE__, #call, alGetString(err)); \
    exit(1); \
  } \
} while (0)


@interface OALSoundSystem : NSObject

+ (OALSoundSystem *)instance;

@end
