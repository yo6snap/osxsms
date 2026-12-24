/*
 * SPDX-FileCopyrightText: 2026 Olivier Parra
 * SPDX-FileContributor: Claude (Anthropic)
 * SPDX-License-Identifier: MIT
 *
 * A tiny application that plays the part of the emulator, for
 * EmulatorTests.swift. For each file that macOS gives it, it adds a line to
 * Stub.app.txt, next to itself: its process, the file, and its command line.
 * It shows nothing, and quits by itself after 20 seconds.
 */

#import <Cocoa/Cocoa.h>

@interface Stub : NSObject <NSApplicationDelegate>
@end

@implementation Stub

- (void)application:(NSApplication *)application openURLs:(NSArray<NSURL *> *)urls {
  NSString *log = [NSBundle.mainBundle.bundlePath stringByAppendingPathExtension:@"txt"];
  FILE *file = fopen( log.fileSystemRepresentation, "a" );
  for ( NSURL *url in urls ) {
    fprintf( file, "%d\t%s", getpid(), url.path.UTF8String );
    for ( NSString *argument in NSProcessInfo.processInfo.arguments )
      fprintf( file, "\t%s", argument.UTF8String );
    fprintf( file, "\n" );
  }
  fclose( file );
}

@end

int main( void ) {
  @autoreleasepool {
    Stub *stub = [Stub new];
    NSApplication.sharedApplication.delegate = stub;
    dispatch_after( dispatch_time( DISPATCH_TIME_NOW, 20 * NSEC_PER_SEC ), dispatch_get_main_queue(), ^{
      [NSApp terminate:nil];
    } );
    [NSApp run];
  }
  return 0;
}
