//
//  OALBuffer.h
//  iossms
//
//  Created by Olivier PARRA on 28/11/12.
//  SPDX-FileCopyrightText: 2012 Olivier Parra
//  SPDX-License-Identifier: MIT
//

#import <Foundation/Foundation.h>

#import "OALSoundSystem.h"


@interface OALBuffer : NSObject

- (id)initWithCapacity:(ALsizei)capacity
                format:(ALenum)format
             frequency:(ALsizei)frequency;
- (void)dealloc;

- (void *)bytes;
- (void)setSize:(ALsizei)size;

@property (assign, readonly) ALsizei capacity;
@property (assign, readonly) ALenum format;
@property (assign, readonly) ALsizei frequency;
@property (assign, readonly) ALuint name;
@end
