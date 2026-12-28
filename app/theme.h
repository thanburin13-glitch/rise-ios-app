#pragma once

#import <UIKit/UIKit.h>

// The colors of the pages, after the player's "theme".
UIColor* AccentColor();
// Text on the accent color.
UIColor* InkColor();
// The track of a switch that is on.
UIColor* SwitchColor();

// The picture of the game: cover.png or cover.jpg of the app's folder in the Files app, or the one
// a private copy of the app comes with.
UIImage* CoverImage();

// A wall behind the settings, made from the cover: darkened, and far out of focus unless it is sharp.
@interface Backdrop : UIView
- (instancetype)initWithShade:(CGFloat)shade sharp:(BOOL)sharp;
@end
