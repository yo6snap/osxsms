//
//  OALSourceQueue.m
//  iossms
//
//  Created by Olivier PARRA on 28/11/12.
//  SPDX-FileCopyrightText: 2012 Olivier Parra
//  SPDX-FileContributor: Claude (Anthropic)
//  SPDX-License-Identifier: MIT
//

#import "OALSourceQueue.h"


@interface OALSourceQueue ()
@property (retain) NSMutableArray *queue;
@property (retain) NSMutableSet *freeBuffers;
@end


@implementation OALSourceQueue

@synthesize capacity = _capacity;
@synthesize queue = _queue;
@synthesize freeBuffers = _freeBuffers;

- (id)initWithCapacity:(int)capacity
        bufferCapacity:(ALsizei)bufferCapacity
                format:(ALenum)format
             frequency:(ALsizei)frequency {
  
  if ((self = [super init]) != nil) {
    // store capacity
    _capacity = capacity;
    
    // associate an OpenAL source
    AL(alGenSources(1, &_name));
    
    // create arrays
    self.queue = [NSMutableArray arrayWithCapacity:capacity];
    self.freeBuffers = [NSMutableSet setWithCapacity:capacity];
    
    // create buffers and put them to free buffer array
    int i;
    for (i = 0; i < capacity; i++) {
      OALBuffer *oalBuffer = [[OALBuffer alloc] initWithCapacity:bufferCapacity
                                                          format:format
                                                       frequency:frequency];
      [self.freeBuffers addObject:oalBuffer];
    }
  }
  return self;
}

// -----------------------------------------------------------------------------
- (void)dealloc {
  // stop playing source
  AL(alSourceStop(_name));

  // release buffers
  for (id buffer in self.freeBuffers) {
    [buffer release];
  }
  for (id buffer in self.queue) {
    [buffer release];
  }
  
  // delete arrays
  [_freeBuffers release];
  [_queue release];
  
  // delete associated OpenAL source
  AL(alDeleteSources(1, &_name));
  [super dealloc];
}

// -----------------------------------------------------------------------------
- (void)unqueueHeadBuffer {
  ALuint headBufferName;
  
  // get head
  OALBuffer *headBuffer = [self.queue objectAtIndex:0];
  headBufferName = headBuffer.name;

  // remove it from queue
  AL(alSourceUnqueueBuffers(_name, 1, &headBufferName));
  [self.queue removeObject:headBuffer];

  // add it to free buffers set
  [self.freeBuffers addObject:headBuffer];
}

// -----------------------------------------------------------------------------
- (void)unqueuePlayedBuffers {
  ALint nbBuffersProcessed;

  // get number of played buffer
  AL(alGetSourcei(_name, AL_BUFFERS_PROCESSED, &nbBuffersProcessed));
  
  // unqueue all played buffer
  while (nbBuffersProcessed > 0) {
    [self unqueueHeadBuffer];
    nbBuffersProcessed--;
  }
}

// -----------------------------------------------------------------------------
- (OALBuffer *)allocBuffer {
  // get a buffer from free buffer set
  OALBuffer *buffer = [self.freeBuffers anyObject];
  [self.freeBuffers removeObject:buffer];
  return buffer;
}

// -----------------------------------------------------------------------------
- (void)enqueueBuffer:(OALBuffer *)buffer {
  ALuint bufferName = buffer.name;
  [self.queue addObject:buffer];
  AL(alSourceQueueBuffers(_name, 1, &bufferName));
}

// -----------------------------------------------------------------------------
- (void)play {
  ALint sourceState;
  AL(alGetSourcei(_name, AL_SOURCE_STATE, &sourceState));
  switch (sourceState) {
    case AL_INITIAL:
    case AL_PAUSED:
    case AL_STOPPED:
      AL(alSourcePlay(_name));
      break;
    case AL_PLAYING:
      break;
    default:
      NSLog(@"Internal error: unknown source state=%d", sourceState);
      exit(1);
  }
}

// -----------------------------------------------------------------------------
// The queued buffers stay, and play leaves off where pause stopped.
- (void)pause {
  AL(alSourcePause(_name));
}

// -----------------------------------------------------------------------------
// Stops the sound and empties the queue: a stopped source has played all its
// buffers.
- (void)clear {
  AL(alSourceStop(_name));
  [self unqueuePlayedBuffers];
}

// -----------------------------------------------------------------------------
- (int)size {
  return (int)[self.queue count];
}

// -----------------------------------------------------------------------------
- (bool)isFull {
  return self.size == self.capacity;  
}

@end
