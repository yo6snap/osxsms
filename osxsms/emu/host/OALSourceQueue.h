//
//  OALSourceQueue.h
//  iossms
//
//  Created by Olivier PARRA on 28/11/12.
//  SPDX-FileCopyrightText: 2012 Olivier Parra
//  SPDX-FileContributor: Claude (Anthropic)
//  SPDX-License-Identifier: MIT
//

#import <Foundation/Foundation.h>

#import "OALSoundSystem.h"
#import "OALBuffer.h"


@interface OALSourceQueue : NSObject

- (id)initWithCapacity:(int)capacity
        bufferCapacity:(ALsizei)bufferCapacity
                format:(ALenum)format
             frequency:(ALsizei)frequency;
- (void)dealloc;

- (void)unqueuePlayedBuffers;
- (OALBuffer *)allocBuffer;
- (void)enqueueBuffer:(OALBuffer *)buffer;
- (void)play;
- (void)pause;
- (void)clear;

@property (assign, readonly) int capacity;
@property (readonly) int size;
@property (readonly) bool isFull;
@property (assign, readonly) ALuint name;

@end
