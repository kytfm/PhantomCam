#pragma once
#import <Foundation/Foundation.h>

// AssistiveTouch-style round bubble pinned to the right edge of every app.
// Draggable vertically, tap toggles the PhantomCam settings panel.
@interface PCBubble : NSObject

+ (instancetype)shared;

// Creates the bubble window as soon as a foreground window scene exists
// (retries in the background until then). Safe to call from %ctor.
- (void)installWhenReady;

- (void)setHidden:(BOOL)hidden;

@end
