//
//  SMSAppDelegate.m
//  osxsms
//
//  Created by Olivier PARRA on 17/08/13.
//  SPDX-FileCopyrightText: 2013 Olivier Parra
//  SPDX-FileContributor: Claude (Anthropic)
//  SPDX-License-Identifier: MIT
//

#import "SMSAppDelegate.h"
#import "SMSMainWindowController.h"


@implementation SMSAppDelegate {
  SMSMainWindowController *_mainWindowController;
  BOOL _hasGame;
  id _gameFile;          // the file of the game: NSURLFileResourceIdentifierKey
  BOOL _launched;
  NSURL *_pendingURL;    // a file that came when osxsms could not take it
  NSOpenPanel *_panel;   // while osxsms asks for a file
}

// -----------------------------------------------------------------------------
- (void)dealloc
{
  [_gameFile release];
  [_pendingURL release];
  [super dealloc];
}

// -----------------------------------------------------------------------------
- (NSURL *)selectROM
{
  NSOpenPanel *panel = [NSOpenPanel openPanel];
  [panel setAllowsMultipleSelection:NO];
  [panel setCanChooseDirectories:NO];
  [panel setAllowedFileTypes:[NSArray arrayWithObjects:@"sms", @"zip", nil]];
  
  _panel = panel;
  NSInteger result = [panel runModal];
  _panel = nil;
  if (result == NSFileHandlingPanelOKButton) {
    return [panel URL];
  } else {
    return nil;
  }
}

// -----------------------------------------------------------------------------
// The window stays hidden until a game plays in it.
- (void)loadMainWindow
{
  if (_mainWindowController == nil) {
    _mainWindowController =
    [[SMSMainWindowController alloc] initWithWindowNibName:@"MainWindow"];
    _mainWindowController.window.delegate = self;
  }
}

// -----------------------------------------------------------------------------
- (void)applicationDidFinishLaunching:(NSNotification *)aNotification
{
  // A file that starts osxsms comes just before: then it asks for none
  NSURL *romURL = [self takePendingURL];
  if (romURL == nil) {
    romURL = [self selectROM];
    // A file opened while the panel was asking closed it, and comes first
    NSURL *opened = [self takePendingURL];
    if (opened != nil) {
      romURL = opened;
    }
  }
  _launched = YES;
  if (romURL == nil) {
    [[NSApplication sharedApplication] terminate:self];
  } else {
    [self openGame:romURL];
  }
}

// -----------------------------------------------------------------------------
// A game opened from outside: dropped on the icon of osxsms, opened from the
// Finder, or given by the shelf. osxsms plays one game: the first file.
- (void)application:(NSApplication *)application openURLs:(NSArray<NSURL *> *)urls
{
  NSURL *url = nil;
  for (NSURL *each in urls) {
    if ([each isFileURL]) {
      url = each;
      break;
    }
  }
  if (url == nil) {
    return;
  }
  // While osxsms launches, asks for a file, or says why a game cannot be played
  if (!_launched || [NSApp modalWindow] != nil) {
    [_pendingURL release];
    _pendingURL = [url retain];
    [_panel cancel:self];
    return;
  }
  [self openGame:url];
}

// -----------------------------------------------------------------------------
- (NSURL *)takePendingURL
{
  NSURL *url = [_pendingURL autorelease];
  _pendingURL = nil;
  return url;
}

// -----------------------------------------------------------------------------
// File > Open…. The game waits behind the panel, and goes on if no other one
// takes its place.
- (IBAction)openDocument:(id)sender
{
  [self freezeGame];
  NSURL *url = [self selectROM];
  if (url != nil) {
    [self playGame:url];
  }
  // A file from outside, which came meanwhile, comes next
  NSURL *next = [self takePendingURL];
  if (next != nil) {
    [self openGame:next];
  } else {
    [self thawGameIfInFront];
  }
}

// -----------------------------------------------------------------------------
// Not while osxsms already asks for a file, or says why a game cannot be played.
- (BOOL)validateMenuItem:(NSMenuItem *)menuItem
{
  return [NSApp modalWindow] == nil;
}

// -----------------------------------------------------------------------------
// A game that comes from outside, or at launch.
- (void)openGame:(NSURL *)url
{
  if (![self playGame:url]) {
    [self giveWay];
  }
}

// -----------------------------------------------------------------------------
// The same game goes on, another one takes its place (docs/ARCHITECTURE.md).
// Returns NO, after a message, if the game cannot be played.
- (BOOL)playGame:(NSURL *)url
{
  [self loadMainWindow];
  id file = nil;
  [url getResourceValue:&file forKey:NSURLFileResourceIdentifierKey error:NULL];

  if (!_hasGame || file == nil || ![file isEqual:_gameFile]) {
    // The frames stop while the game changes (docs/adr/0005-one-core-one-owner.md)
    [self freezeGame];
    NSString *reason = [_mainWindowController.mainView playGame:url];
    if (reason != nil) {
      [self tellWhyGame:url cannotBePlayed:reason];
      return NO;
    }
    _hasGame = YES;
    [_gameFile release];
    _gameFile = [file retain];
  }
  [_mainWindowController showWindow:_mainWindowController];
  [NSApp activate];
  [self thawGameIfInFront];
  return YES;
}

// -----------------------------------------------------------------------------
// After a game that cannot be played. A file that came meanwhile comes next.
// Otherwise osxsms gives way to the shelf: hidden with the game before, or gone
// without one.
- (void)giveWay
{
  NSURL *next = [self takePendingURL];
  if (next != nil) {
    [self openGame:next];
  } else if (_hasGame) {
    [NSApp hide:self];
  } else {
    [[NSApplication sharedApplication] terminate:self];
  }
}

// -----------------------------------------------------------------------------
// osxsms plays when it is in front, and freezes when it is not: hidden by
// Escape, behind another program, or in the Dock.
- (void)freezeGame
{
  if (_hasGame) {
    [_mainWindowController.mainView freeze];
  }
}

// -----------------------------------------------------------------------------
// Nor behind a panel or a message: they activate osxsms, and the game before
// waits behind them.
- (void)thawGameIfInFront
{
  if (_hasGame && [NSApp isActive] && [NSApp modalWindow] == nil &&
      ![_mainWindowController.window isMiniaturized]) {
    [_mainWindowController.mainView thaw];
  }
}

// -----------------------------------------------------------------------------
- (void)applicationDidResignActive:(NSNotification *)notification
{
  [self freezeGame];
}

// -----------------------------------------------------------------------------
- (void)applicationDidBecomeActive:(NSNotification *)notification
{
  [self thawGameIfInFront];
}

// -----------------------------------------------------------------------------
- (void)windowWillMiniaturize:(NSNotification *)notification
{
  [self freezeGame];
}

// -----------------------------------------------------------------------------
- (void)windowDidDeminiaturize:(NSNotification *)notification
{
  [self thawGameIfInFront];
}

// -----------------------------------------------------------------------------
// The keys go to another window of osxsms, an About panel for instance.
- (void)windowDidResignKey:(NSNotification *)notification
{
  [_mainWindowController.mainView releaseKeys];
}

// -----------------------------------------------------------------------------
// No frame runs while osxsms quits.
- (void)applicationWillTerminate:(NSNotification *)notification
{
  [self freezeGame];
}

// -----------------------------------------------------------------------------
// The reasons of the core are pieces of sentences: "the game is damaged".
- (void)tellWhyGame:(NSURL *)url cannotBePlayed:(NSString *)reason
{
  [NSApp activate];
  NSAlert *alert = [[[NSAlert alloc] init] autorelease];
  alert.messageText =
  [NSString stringWithFormat:@"“%@” cannot be played.", url.lastPathComponent];
  alert.informativeText =
  [NSString stringWithFormat:@"%@%@.", [reason substringToIndex:1].uppercaseString,
   [reason substringFromIndex:1]];
  [alert runModal];
}
@end
