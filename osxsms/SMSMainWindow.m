// SPDX-FileCopyrightText: 2026 Olivier Parra
// SPDX-FileContributor: Claude (Anthropic)
// SPDX-License-Identifier: MIT

#import "SMSMainWindow.h"

// In the settings of osxsms: whether the window covers the screen, and where the
// ordinary window is
static NSString *const kFullScreen = @"FullScreen";
static NSString *const kFrame = @"Game";

@implementation SMSMainWindow {
  BOOL _coversScreen;
}

// -----------------------------------------------------------------------------
- (void)awakeFromNib
{
  [super awakeFromNib];
  self.backgroundColor = [NSColor blackColor];
  self.animationBehavior = NSWindowAnimationBehaviorNone;
  self.collectionBehavior = NSWindowCollectionBehaviorMoveToActiveSpace |
                            NSWindowCollectionBehaviorFullScreenPrimary |
                            NSWindowCollectionBehaviorFullScreenDisallowsTiling;

  NSUserDefaults *settings = [NSUserDefaults standardUserDefaults];
  [settings registerDefaults:@{kFullScreen: @YES}];
  _coversScreen = [settings boolForKey:kFullScreen];
  [self takePlace];

  [[NSNotificationCenter defaultCenter]
   addObserver:self
      selector:@selector(screensDidChange:)
          name:NSApplicationDidChangeScreenParametersNotification
        object:nil];
}

// -----------------------------------------------------------------------------
- (void)dealloc
{
  [[NSNotificationCenter defaultCenter] removeObserver:self];
  [super dealloc];
}

// -----------------------------------------------------------------------------
// A window without a title bar takes no key, unless it says so.
- (BOOL)canBecomeKeyWindow
{
  return YES;
}

// -----------------------------------------------------------------------------
- (BOOL)canBecomeMainWindow
{
  return YES;
}

// -----------------------------------------------------------------------------
// The menu and the green button. macOS does nothing here: this is our own full
// screen, without its Space.
- (void)toggleFullScreen:(id)sender
{
  _coversScreen = !_coversScreen;
  [[NSUserDefaults standardUserDefaults] setBool:_coversScreen
                                          forKey:kFullScreen];
  [self takePlace];
}

// -----------------------------------------------------------------------------
- (BOOL)validateMenuItem:(NSMenuItem *)menuItem
{
  if ([menuItem action] == @selector(toggleFullScreen:)) {
    menuItem.title = _coversScreen ? @"Exit Full Screen" : @"Enter Full Screen";
    return YES;
  }
  return [super validateMenuItem:menuItem];
}

// -----------------------------------------------------------------------------
- (void)takePlace
{
  if (_coversScreen) {
    // The frame of the ordinary window stays in the settings as it is
    [self setFrameAutosaveName:@""];
    [self wear:NSWindowStyleMaskBorderless];
    [self coverScreen:self.screen];
    NSApp.presentationOptions = NSApplicationPresentationAutoHideDock |
                                NSApplicationPresentationAutoHideMenuBar;
  } else {
    [self wear:NSWindowStyleMaskTitled | NSWindowStyleMaskMiniaturizable |
               NSWindowStyleMaskResizable];
    if (![self setFrameUsingName:kFrame]) {
      [self setContentSize:NSMakeSize(3 * 256, 3 * 192)];
      [self center];
    }
    [self setFrameAutosaveName:kFrame];
    NSApp.presentationOptions = NSApplicationPresentationDefault;
  }
}

// -----------------------------------------------------------------------------
// When its style changes, a window takes the keyboard away from its view.
- (void)wear:(NSWindowStyleMask)style
{
  NSResponder *view = self.firstResponder;
  self.styleMask = style;
  [self makeFirstResponder:view];
}

// -----------------------------------------------------------------------------
// A window that is not on a screen yet goes to the one of the player.
- (void)coverScreen:(NSScreen *)screen
{
  [self setFrame:(screen ?: [NSScreen mainScreen]).frame display:YES];
}

// -----------------------------------------------------------------------------
// A game comes in front, on the screen where the player chose it.
- (void)makeKeyAndOrderFront:(id)sender
{
  if (_coversScreen) {
    [self coverScreen:[NSScreen mainScreen]];
  }
  [super makeKeyAndOrderFront:sender];
}

// -----------------------------------------------------------------------------
- (void)screensDidChange:(NSNotification *)notification
{
  if (_coversScreen) {
    [self coverScreen:self.screen];
  }
}

@end
