#pragma once

#import <UIKit/UIKit.h>

// The colors of the pages: amber and near black.
UIColor* AccentColor();
// Text on the accent color.
UIColor* InkColor();

// The picture of the game: cover.png or cover.jpg of the app's folder in the Files app, or the one
// a private copy of the app comes with.
UIImage* CoverImage();

// A wall behind the settings, made from the cover: far out of focus and darkened.
@interface Backdrop : UIView
- (instancetype)initWithShade:(CGFloat)shade;
@end
