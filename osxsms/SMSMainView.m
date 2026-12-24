//
//  SMSMainView.m
//  osxsms
//
//  Created by Olivier PARRA on 17/08/13.
//  SPDX-FileCopyrightText: 2013 Olivier Parra
//  SPDX-FileContributor: Claude (Anthropic)
//  SPDX-License-Identifier: MIT
//

#include <Carbon/Carbon.h>  // the places of the keys: kVK_ANSI_Z...
#include <stdatomic.h>
#include <unistd.h>

#import "SMSMainView.h"
#import "SMSConfig.h"

#include "fit.h"
#include "oglh.h"
#include "log.h"

#import "OALSoundSystem.h"
#import "OALSourceQueue.h"

#import "shared.h"
#import "saves.h"

// Sega Master System specs
#define SMS_SCR_W 256
#define SMS_SCR_H 192

// Samples per second: a choice of osxsms, the console has no such rate.
// Frames per second: those of the region of the console.
#define VM_SOUND_FREQUENCY 22050
#if ( !((VM_SOUND_FREQUENCY == 22050) || (VM_SOUND_FREQUENCY == 44100)) )
#  error "VM_SOUND_FREQUENCY bad value"
#endif


// OSX
#define OSX_NB_SND_BUFFERS 15

#define TEX_W SMS_SCR_W
#define TEX_H SMS_SCR_H


#define BUF_OFF(i) (((int8_t *)0) + (i))

#define CHECK_GL_ERROR { \
  GLenum err = glGetError(); \
  if (err != GL_NO_ERROR) { \
    printf("%d:GL Error: 0x%04X\n", __LINE__, err); \
    exit(1); \
  } \
} while (0)


/* texture attribute index */
enum {
  ATTRIB_TEX_POSITION,
  ATTRIB_TEX_TEXCOORDS,
  ATTRIB_TEX_NB
};
static const char *attrib_tex_names[ATTRIB_TEX_NB] = {
  "position",
  "texcoords"
};

/* texture uniform index */
enum {
  UNIFORM_TEX_MATRIX,
  UNIFORM_TEX_SAMPLER,
  UNIFORM_TEX_NB
};
static const char *uniform_tex_names[UNIFORM_TEX_NB] = {
  "matrix",
  "sampler"
};

typedef enum {  
  kOSXKeyLeft,
  kOSXKeyRight,
  kOSXKeyUp,
  kOSXKeyDown,

  kOSXKeyButton1,
  kOSXKeyButton2,
  kOSXKeyPause,
  kOSXKeyReset,

  kOSXKeyNB
} OSXKey;

// The keys cross from the main thread to the frames in one atomic word. Its
// low half holds the keys held, its high half the keys pressed since the last
// frame, so that a key pressed and released between two frames still counts.
#define KEY_BIT(key) (1u << (key))
#define KEYS_HELD    0xFFFFu

@implementation SMSMainView {
  oglh_program_t *_oglh_tex_program;
  
  /* texture */
  GLuint _texVAO;
  GLuint _textureId;
  GLuint _texVertexBuffer;
  
  CVDisplayLinkRef _displayLink;
  atomic_bool _framesAllowed;  // false: the main thread owns the console
  atomic_bool _inFrame;        // a frame may be touching the console
  double _hostClockFrequency;  // of the host time of the display link
  double _lastFrameTime;       // in seconds of host time: on its thread only
  
  SMSConfig *_conf;
  
  // video
  uint32_t _textureData[TEX_W * TEX_H];
  uint32_t _palette[256];
  
  // audio
  OALSoundSystem *_oalSS;
  OALSourceQueue *_oalSQ;
  int _oalSQSamples;
  BOOL _systemReady;  // system_init ran: system_shutdown comes before another
  
  // control
  _Atomic uint32_t _keys;
  
  // The place of the picture in the view: like the OpenGL context, it is under
  // the lock of this context
  fit_t _fit;
}

// -----------------------------------------------------------------------------
- (BOOL)acceptsFirstResponder {
  return YES;
}

// -----------------------------------------------------------------------------
- (void)keyDown:(NSEvent *)theEvent
{
  OSXKey key;
  // With Command, a key belongs to the menus
  if (([theEvent modifierFlags] & NSEventModifierFlagCommand) != 0) {
    [super keyDown:theEvent];
  } else if ([theEvent keyCode] == kVK_Escape) {
    // Back to the shelf: osxsms freezes the game when it is not in front. A
    // held key repeats, and the one that closed a panel must not come here.
    if (![theEvent isARepeat]) {
      [NSApp hide:nil];
    }
  } else if ([[self class] handleKey:theEvent osxKey:&key] == YES) {
    atomic_fetch_or(&_keys, KEY_BIT(key) | KEY_BIT(key) << 16);
    [NSCursor setHiddenUntilMouseMoves:YES];
  } else {
    [super keyDown:theEvent];
  }
}

// -----------------------------------------------------------------------------
- (void)keyUp:(NSEvent *)theEvent
{
  OSXKey key;
  if ([[self class] handleKey:theEvent osxKey:&key] == YES) {
    atomic_fetch_and(&_keys, ~KEY_BIT(key));
  } else {
    [super keyUp:theEvent];
  }
}

// -----------------------------------------------------------------------------
// The keys of the game are places on the keyboard, not characters, and they
// are named after a US keyboard: button 1 is Z there, and W on a French one
// (docs/adr/0009-input-from-appkit.md).
+ (BOOL)handleKey:(NSEvent *)theEvent osxKey:(OSXKey *)osxKey
{
  switch ([theEvent keyCode]) {
    case kVK_LeftArrow:
      *osxKey = kOSXKeyLeft;
      break;
    case kVK_RightArrow:
      *osxKey = kOSXKeyRight;
      break;
    case kVK_UpArrow:
      *osxKey = kOSXKeyUp;
      break;
    case kVK_DownArrow:
      *osxKey = kOSXKeyDown;
      break;
    case kVK_ANSI_Z:
      *osxKey = kOSXKeyButton1;
      break;
    case kVK_ANSI_X:
      *osxKey = kOSXKeyButton2;
      break;
    case kVK_ANSI_P:
      *osxKey = kOSXKeyPause;
      break;
    case kVK_ANSI_R:
      *osxKey = kOSXKeyReset;
      break;
    default:
      return NO;
  }
  return YES;
}

// -----------------------------------------------------------------------------
// The save states are unplugged: no key reaches them in the first version.
// They touch the console while its frames run, so they come back with a
// design of their own (docs/adr/0005-one-core-one-owner.md). The keys were 1
// to 4 to save, and the same keys of a French keyboard, & é " ', to load.
- (void)saveStateInSlot:(NSUInteger)slot
{
  [self createSavesFolder];
  save_state([self stateFileWithSlot:slot]);
}

// -----------------------------------------------------------------------------
- (void)loadStateFromSlot:(NSUInteger)slot
{
  load_state([self stateFileWithSlot:slot]);
}

// -----------------------------------------------------------------------------
- (const char *)stateFileWithSlot:(NSUInteger)slot {
  NSString *romFilename = [[_conf.romURL path] lastPathComponent];
  NSString *saveFilename = [NSString stringWithFormat:@"%@.%ld.sav",
                            romFilename, slot];
  return [[[self savesFolder]
           stringByAppendingPathComponent:saveFilename]
          UTF8String];
}

// -----------------------------------------------------------------------------
- (NSString *)savesFolder {
  return [[[_conf.romURL path]
           stringByDeletingLastPathComponent]
          stringByAppendingPathComponent:@"saves"];
}

// -----------------------------------------------------------------------------
- (void)createSavesFolder {
  [[NSFileManager defaultManager] createDirectoryAtPath:[self savesFolder]
                            withIntermediateDirectories:YES
                                             attributes:nil
                                                  error:nil];
}

// This is the renderer output callback function
static CVReturn MyDisplayLinkCallback(CVDisplayLinkRef displayLink,
                                      const CVTimeStamp *now,
                                      const CVTimeStamp *outputTime,
                                      CVOptionFlags flagsIn,
                                      CVOptionFlags *flagsOut,
                                      void *displayLinkContext)
{
  SMSMainView *view = (SMSMainView *)displayLinkContext;
  
  // There is no autorelease pool when this method is called
	// because it will be called from a background thread.
	// It's important to create one or app can leak objects.
  @autoreleasepool {
    [view runFrameAt:outputTime];
  }
  return kCVReturnSuccess;
}

// -----------------------------------------------------------------------------
// On the thread of the display link. From startFrames to stopFrames, the
// console belongs to this thread (docs/adr/0005-one-core-one-owner.md).
- (void)runFrameAt:(const CVTimeStamp *)outputTime
{
  atomic_store(&_inFrame, true);
  if (atomic_load(&_framesAllowed) && [self isTimeForFrame:outputTime]) {
    [[self openGLContext] makeCurrentContext];

    // We draw on a secondary thread through the display link. The main
    // thread takes the same lock when it changes the context, in -update.
    CGLLockContext([[self openGLContext] CGLContextObj]);

    [self generateFrame];

    CGLFlushDrawable([[self openGLContext] CGLContextObj]);
    CGLUnlockContext([[self openGLContext] CGLContextObj]);
  }
  atomic_store(&_inFrame, false);
}

// -----------------------------------------------------------------------------
// One frame of the console every N refreshes of the display, N being the rate
// of the display over that of the console, rounded: 1 at 60 Hz, 2 at 120 Hz.
// outputTime: when the picture of this refresh is shown.
- (BOOL)isTimeForFrame:(const CVTimeStamp *)outputTime
{
  double refresh = 1.0 / 60;
  if ((outputTime->flags & kCVTimeStampVideoRefreshPeriodValid) != 0 &&
      outputTime->videoRefreshPeriod > 0 && outputTime->videoTimeScale > 0) {
    refresh = (double)outputTime->videoRefreshPeriod / outputTime->videoTimeScale;
  }
  uint64_t hostTime = (outputTime->flags & kCVTimeStampHostTimeValid) != 0 ?
    outputTime->hostTime : CVGetCurrentHostTime();
  double time = hostTime / _hostClockFrequency;

  if (time - _lastFrameTime < 1.0 / region->frames_per_second - refresh / 2) {
    return NO;
  }
  _lastFrameTime = time;
  return YES;
}

// -----------------------------------------------------------------------------
- (void)awakeFromNib
{
  _conf = [[SMSConfig alloc] init];
  _hostClockFrequency = CVGetHostClockFrequency();

  [self setupGL];
  [self setupAL];
  [self setupControls];
}

// -----------------------------------------------------------------------------
- (void)setupGL {
  NSOpenGLPixelFormatAttribute attrs[] =
	{
		NSOpenGLPFADoubleBuffer,
		NSOpenGLPFADepthSize, 24,
		NSOpenGLPFAOpenGLProfile,
		NSOpenGLProfileVersion3_2Core,
		0
	};
	
	NSOpenGLPixelFormat *pf = [[[NSOpenGLPixelFormat alloc]
                              initWithAttributes:attrs] autorelease];
	
	if (!pf) {
		NSLog(@"No OpenGL pixel format");
	}
  
  NSOpenGLContext* context = [[[NSOpenGLContext alloc] initWithFormat:pf
                                                         shareContext:nil]
                              autorelease];
  
  [self setPixelFormat:pf];
  [self setOpenGLContext:context];
}

// -----------------------------------------------------------------------------
- (void)prepareOpenGL
{
	[super prepareOpenGL];
	
  // The reshape function may have changed the thread to which our OpenGL
	// context is attached before prepareOpenGL and initGL are called.  So call
	// makeCurrentContext to ensure that our OpenGL context current to this
	// thread (i.e. makeCurrentContext directs all OpenGL calls on this thread
	// to [self openGLContext])
	[[self openGLContext] makeCurrentContext];
  CHECK_GL_ERROR;
  
  _oglh_tex_program =
  oglh_load_program([[[NSBundle mainBundle] pathForResource:@"texture"
                                                     ofType:@"vsh"] UTF8String],
                    [[[NSBundle mainBundle] pathForResource:@"texture"
                                                     ofType:@"fsh"] UTF8String],
                    ATTRIB_TEX_NB, attrib_tex_names,
                    UNIFORM_TEX_NB, uniform_tex_names);
  CHECK_GL_ERROR;

  // create a texture
  glGenTextures(1, &_textureId);
  
  // create VBO
  glGenBuffers(1, &_texVertexBuffer);
  glBindBuffer(GL_ARRAY_BUFFER, _texVertexBuffer);
  glBufferData(GL_ARRAY_BUFFER,
               4 * 4 * sizeof(GLfloat), NULL, GL_DYNAMIC_DRAW);
  CHECK_GL_ERROR;
  
  //
  // VAOs
  //
  GLuint *attribs, attrib;

  // tex VAO
  glGenVertexArrays(1, &_texVAO);
	glBindVertexArray(_texVAO);
  CHECK_GL_ERROR;
  
  attribs = _oglh_tex_program->attribs;
  attrib = attribs[ATTRIB_TEX_POSITION];
  glVertexAttribPointer(attrib, 2, GL_FLOAT, GL_FALSE, 16, BUF_OFF(0));
  glEnableVertexAttribArray(attrib);
  CHECK_GL_ERROR;
  
  attrib = attribs[ATTRIB_TEX_TEXCOORDS];
  glVertexAttribPointer(attrib, 2, GL_FLOAT, GL_FALSE, 16, BUF_OFF(8));
  glEnableVertexAttribArray(attrib);
  CHECK_GL_ERROR;
  
	// Synchronize buffer swaps with VBL ?
	GLint swapInt = 1; // 0 = DO NOT SYNC, 1=VBL
  [[self openGLContext] setValues:&swapInt forParameter:NSOpenGLCPSwapInterval];
	
	// Create a display link capable of being used with all active displays
	CVDisplayLinkCreateWithActiveCGDisplays(&_displayLink);
	CVDisplayLinkSetOutputCallback(_displayLink, &MyDisplayLinkCallback, self);
	CGLContextObj cglContext = [[self openGLContext] CGLContextObj];
	CGLPixelFormatObj cglPixelFormat = [[self pixelFormat] CGLPixelFormatObj];
	CVDisplayLinkSetCurrentCGDisplayFromOpenGLContext(_displayLink,
                                                    cglContext,
                                                    cglPixelFormat);
	
	// Register to be notified when the window closes
	[[NSNotificationCenter defaultCenter]
   addObserver:self
   selector:@selector(windowWillClose:)
   name:NSWindowWillCloseNotification
   object:[self window]];
}

// -----------------------------------------------------------------------------
- (void)setupAL {
  if ((_oalSS = [OALSoundSystem instance]) == nil) {
    exit(1);
  }
}

// -----------------------------------------------------------------------------
// A buffer holds the sound of a frame, whose length depends on the region:
// the queue is made once the core knows it.
- (void)setupSoundQueue {
  if (_oalSQSamples == snd.bufsize) {
    return;
  }
  [_oalSQ release];
  if ((_oalSQ = [[OALSourceQueue alloc]
                 initWithCapacity:OSX_NB_SND_BUFFERS
                 bufferCapacity:snd.bufsize * 4
                 format:AL_FORMAT_STEREO16
                 frequency:VM_SOUND_FREQUENCY]) == nil) {
    exit(1);
  }
  _oalSQSamples = snd.bufsize;
}

// -----------------------------------------------------------------------------
- (void)setupControls {
  atomic_store(&_keys, 0);
}

// -----------------------------------------------------------------------------
- (void)releaseKeys {
  atomic_store(&_keys, 0);
}

// -----------------------------------------------------------------------------
- (void)freeze {
  [self stopFrames];
  // A key released while osxsms is not in front would stay held: its release
  // goes to another program
  [self releaseKeys];
  [_oalSQ pause];
}

// -----------------------------------------------------------------------------
- (void)thaw {
  [NSCursor setHiddenUntilMouseMoves:YES];
  [_oalSQ play];
  [self startFrames];
}

// -----------------------------------------------------------------------------
- (void)startFrames {
  atomic_store(&_framesAllowed, true);
  if (CVDisplayLinkIsRunning(_displayLink)) {
    return;
  }

  // Activate the display link
  CVReturn ret = CVDisplayLinkStart(_displayLink);
  if (ret != kCVReturnSuccess) {
    NSLog(@"Fatal Error: can't start CVDisplayLink");
    exit(1);
  }
}

// -----------------------------------------------------------------------------
// When it returns, no frame runs, and none will before startFrames: the main
// thread owns the console. Never call it while holding the lock of the OpenGL
// context, which the frame in progress needs to end.
- (void)stopFrames {
  atomic_store(&_framesAllowed, false);
  CVDisplayLinkStop(_displayLink);

  // CVDisplayLinkStop waits for the end of the frame in progress, as we
  // measured, but its documentation does not promise it.
  while (atomic_load(&_inFrame)) {
    usleep(100);
  }
}

// -----------------------------------------------------------------------------
- (NSString *)playGame:(NSURL *)url {
  NSLog(@"Loading ROM:%@", url);

  // Set up VM: its picture, once for all the games
  if (bitmap.data == NULL) {
    memset(&bitmap, 0, sizeof(bitmap_t));
    bitmap.width = SMS_SCR_W;
    bitmap.height = SMS_SCR_H;
    bitmap.depth = 8;
    bitmap.pitch = SMS_SCR_W * (8 >> 3);
    bitmap.data = malloc( bitmap.pitch * SMS_SCR_H );
    if ( !bitmap.data ) {
      return @"not enough memory";
    }
  }
  
  // The region first: a game that cannot run takes the place of none
  const char *reason;
  if (region_values(_conf.region, &reason) == NULL) {
    return [NSString stringWithUTF8String:reason];
  }

  // Load ROM: a file that cannot be loaded leaves the game before
  if ((reason = load_rom(url.path.fileSystemRepresentation)) != NULL) {
    return [NSString stringWithUTF8String:reason];
  }
  _conf.romURL = url;

  // The game before goes, and its sound with it
  if (_systemReady) {
    [_oalSQ clear];
    system_shutdown();
  }
  
  sms.use_fm = _conf.useFM == true ? 1 : 0;
  
  system_init(_conf.isSoundEnabled ? VM_SOUND_FREQUENCY : 0, _conf.region);
  _systemReady = YES;
  [self setupSoundQueue];
  
  memcpy(_palette, bitmap.pal.color, 256 * 4);
  return nil;
}

// -----------------------------------------------------------------------------
+ (void)indexedPixels:(uint8_t *)srcPixels
          withPalette:(uint32_t *)palette
         toRGBAPixels:(uint32_t *)dstPixels {
  const int nb_pixels = SMS_SCR_W * SMS_SCR_H;
  int offset;
  for (offset = 0; offset < nb_pixels; offset++) {
    dstPixels[offset] = palette[srcPixels[offset]];
  }
}

// -----------------------------------------------------------------------------
- (void)genTexture {
  // convert emulator 8bits indexed texture to RGBA one
  [[self class] indexedPixels:bitmap.data
                  withPalette:_palette
                 toRGBAPixels:_textureData];
  
  // Initialize Texture part
  glBindTexture(GL_TEXTURE_2D, _textureId);        // Choose this texture
  
  // The texture minifying function is used whenever the pixel being
  // textured maps to an area greater than one texture element
  glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_NEAREST);
  
  // The texture magnification function is used when the pixel being
  // textured maps to an area less than or equal to one texture element
  glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_NEAREST);
  
  // Send Texture to GPU
  glTexImage2D(GL_TEXTURE_2D, 0, GL_RGBA, TEX_W, TEX_H,
               0, GL_RGBA, GL_UNSIGNED_BYTE, _textureData);
}

// -----------------------------------------------------------------------------
- (void)drawEmulatedScreen {
  [self genTexture];
  
  glClearColor(0, 0, 0, 0);
  glClear(GL_COLOR_BUFFER_BIT | GL_DEPTH_BUFFER_BIT);
  glViewport(_fit.x, _fit.y, _fit.width, _fit.height);
  
  const GLfloat vertices[] = {
    -1, -1, 0, 1,
    -1,  1, 0, 0,
    1, -1, 1, 1,
    1,  1, 1, 0
  };
  
  const GLfloat mat4Identity[] = {
    1, 0, 0, 0,
    0, 1, 0, 0,
    0, 0, 1, 0,
    0, 0, 0, 1
  };
  
  glUseProgram(_oglh_tex_program->program);
  glBindVertexArray(_texVAO);
  
  GLint *uniforms = _oglh_tex_program->uniforms;
  glUniform1i(uniforms[UNIFORM_TEX_SAMPLER], 0);
  glUniformMatrix4fv(uniforms[UNIFORM_TEX_MATRIX], 1, 0, mat4Identity);
  
  glBindBuffer(GL_ARRAY_BUFFER, _texVertexBuffer);
  glBufferSubData(GL_ARRAY_BUFFER, 0, sizeof(vertices), vertices);
    
  glDrawArrays(GL_TRIANGLE_STRIP, 0, 4);
}

// -----------------------------------------------------------------------------
+ (void)interleaveLeftSamples:(const short *)leftSamples
                 rightSamples:(const short *)rightSamples
                    nbSamples:(int)nbSamples
                    toSamples:(short *)outSamples {
  
  int i;
  for ( i = 0; i < nbSamples; i++ ) {
    *outSamples++ = *leftSamples++;
    *outSamples++ = *rightSamples++;
  }
}

// -----------------------------------------------------------------------------
- (void)genAudioSamples:(void *)samples nbSamples:(int *)nbSamples {
  [[self class] interleaveLeftSamples:&snd.buffer[0][0]
                         rightSamples:&snd.buffer[1][0]
                            nbSamples:snd.bufsize
                            toSamples:samples];
  *nbSamples = snd.bufsize;
}

// -----------------------------------------------------------------------------
- (void)updateSound {
  [_oalSQ unqueuePlayedBuffers];
  
  if (!_oalSQ.isFull) {
    // enqueue simulated sound buffer
    int nbSamples;
    OALBuffer *buffer = [_oalSQ allocBuffer];
    [self genAudioSamples:buffer.bytes nbSamples:&nbSamples];
    [buffer setSize:nbSamples * 4];
    [_oalSQ enqueueBuffer:buffer];
  }
  
  [_oalSQ play];
}

// -----------------------------------------------------------------------------
// Just before a frame: the keys held, and those pressed since the last frame.
- (void)readKeys {
  uint32_t word = atomic_fetch_and(&_keys, KEYS_HELD);
  uint32_t keys = (word | word >> 16) & KEYS_HELD;

  // clear VM controls
  memset(&input, 0, sizeof(input_t));
  
  if (keys & KEY_BIT(kOSXKeyUp)) {
    input.pad[0] |= INPUT_UP;
  }
  if (keys & KEY_BIT(kOSXKeyDown)) {
    input.pad[0] |= INPUT_DOWN;
  }
  if (keys & KEY_BIT(kOSXKeyLeft)) {
    input.pad[0] |= INPUT_LEFT;
  }
  if (keys & KEY_BIT(kOSXKeyRight)) {
    input.pad[0] |= INPUT_RIGHT;
  }
  if (keys & KEY_BIT(kOSXKeyButton1)) {
    input.pad[0] |= INPUT_BUTTON1;
  }
  if (keys & KEY_BIT(kOSXKeyButton2)) {
    input.pad[0] |= INPUT_BUTTON2;
  }
  if (keys & KEY_BIT(kOSXKeyReset)) {
    input.system |= INPUT_HARD_RESET;
  }
  if (keys & KEY_BIT(kOSXKeyPause)) {
    input.system |= INPUT_PAUSE;
  }
}

// -----------------------------------------------------------------------------
- (void)generateFrame
{
  // controls, just before the frame
  [self readKeys];

  // simulate one frame
  sms_frame();
  
  // video
  [self drawEmulatedScreen];
  
  // audio
  [self updateSound];
}

// -----------------------------------------------------------------------------
// The main thread updates the context when the view moves or changes size,
// under the lock that a frame takes to draw.
- (void)update
{
  CGLLockContext([[self openGLContext] CGLContextObj]);
  [super update];
  [self fitPicture];
  CGLUnlockContext([[self openGLContext] CGLContextObj]);
}

// -----------------------------------------------------------------------------
// In pixels of the display, below the camera of a MacBook.
- (void)fitPicture
{
  NSRect view = [self convertRectToBacking:[self bounds]];
  NSScreen *screen = [[self window] screen];
  CGFloat hidden = 0;
  if (screen != nil) {
    NSRect place = [[self window] convertRectToScreen:
                    [self convertRect:[self bounds] toView:nil]];
    CGFloat lowest = NSMaxY([screen frame]) - [screen safeAreaInsets].top;
    hidden = MAX(0, NSMaxY(place) - lowest) * [screen backingScaleFactor];
  }
  _fit = fit_picture(SMS_SCR_W, SMS_SCR_H, (int)NSWidth(view),
                     (int)NSHeight(view), (int)lround(hidden));
}

// -----------------------------------------------------------------------------
- (void)windowWillClose:(NSNotification*)notification
{
	// Stop the display link when the window is closing because default
	// OpenGL render buffers will be destroyed.  If display link continues to
	// fire without renderbuffers, OpenGL draw calls will set errors.
  [self stopFrames];
}

// -----------------------------------------------------------------------------
- (void)dealloc
{
	// Stop the display link BEFORE releasing anything in the view
  // otherwise the display link thread may call into the view and crash
  // when it encounters something that has been release
  [self stopFrames];
	CVDisplayLinkRelease(_displayLink);
  
  glDeleteTextures(1, &_textureId);
  glDeleteBuffers(1, &_texVertexBuffer);
  
  glDeleteVertexArrays(1, &_texVAO);
  
  oglh_unload_program(_oglh_tex_program);
  
	[super dealloc];
}

@end
