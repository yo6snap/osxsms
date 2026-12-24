//
//  OALBuffer.m
//  iossms
//
//  Created by Olivier PARRA on 28/11/12.
//  SPDX-FileCopyrightText: 2012 Olivier Parra
//  SPDX-License-Identifier: MIT
//

#import "OALBuffer.h"


typedef ALvoid AL_APIENTRY (*alBufferDataStaticProcPtr) (const ALint bid,
ALenum format, const ALvoid* data, ALsizei size, ALsizei freq);

ALvoid alBufferDataStaticProc(const ALint bid, ALenum format,
                              const ALvoid* data, ALsizei size, ALsizei freq) {
  static alBufferDataStaticProcPtr proc = NULL;
  
  if (proc == NULL) {
    proc = (alBufferDataStaticProcPtr)alcGetProcAddress(NULL, (const ALCchar *)"alBufferDataStatic");
    if (proc == NULL) {
      NSLog(@"Fatal error: OpenAL: Can't get proc address");
      exit(1);
    }
  }

  proc(bid, format, data, size, freq);
}


@interface OALBuffer ()
@property (retain)  NSMutableData *samples;
@end


@implementation OALBuffer
@synthesize capacity = _capacity;
@synthesize format = _format;
@synthesize frequency = _frequency;
@synthesize name = _name;
@synthesize samples = _samples;


- (id)initWithCapacity:(ALsizei)capacity
                format:(ALenum)format
             frequency:(ALsizei)frequency {
  
  if ((self = [super init]) != nil) {
    // store samples properties
    _format = format;
    _frequency = frequency;
    
    // associate an OpenAL buffer
    AL(alGenBuffers(1, &_name));
    
    // associate a samples buffer
    self.samples = [NSMutableData dataWithCapacity:capacity];
  }
  return self;
}

// -----------------------------------------------------------------------------
- (void)dealloc {
  // release associated samples buffer
  [_samples release];
  
  // delete associated OpenAL buffer
  AL(alDeleteBuffers(1, &_name));
  
  [super dealloc];
}

// -----------------------------------------------------------------------------
- (void *)bytes {
  void *mutableBytes = [self.samples mutableBytes];
  if (mutableBytes == NULL) {
    NSLog(@"Fatal error: Can't allocate memory");
    exit(1);
  }
  return mutableBytes;
}

// -----------------------------------------------------------------------------
- (void)setSize:(ALsizei)size {
  AL(alBufferDataStaticProc(_name, _format, self.bytes, size, _frequency));
}
@end
