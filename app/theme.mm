#import "theme.h"

#import <CoreImage/CoreImage.h>

#include <iterator>

// settings_panel.h
float Setting(NSString* key);

namespace {

UIColor* Color(int rgb, CGFloat alpha) {
  return [UIColor colorWithRed:((rgb >> 16) & 255) / 255.0
                         green:((rgb >> 8) & 255) / 255.0
                          blue:(rgb & 255) / 255.0
                         alpha:alpha];
}

struct Theme {
  int accent, ink, on;
  int wall[3];  // from the top left to the bottom right
};
// In the order of the options of the row "theme".
const Theme kThemes[] = {
    {0xFF5A48, 0x1C0504, 0xD9382E, {0x3A1014, 0x1D090C, 0x0B0506}},  // red corner
    {0x6FB2FF, 0x04122A, 0x2F7DE0, {0x10264C, 0x0A1730, 0x040A16}},  // blue corner
    {0xFFC04A, 0x1D1202, 0xC98A1B, {0x3A2A0C, 0x1E1608, 0x0B0804}},  // champion's gold
    {0x7FE08A, 0x05200C, 0x2FA24A, {0x0E3319, 0x081C0F, 0x040D07}},  // green
    {0xF2F2F2, 0x111111, 0x8C8C8C, {0x2C2C2C, 0x181818, 0x080808}},  // black and white
};

const Theme& CurrentTheme() {
  const int chosen = static_cast<int>(Setting(@"theme"));
  return kThemes[chosen >= 0 && chosen < static_cast<int>(std::size(kThemes)) ? chosen : 0];
}

UIImage* Blurred(UIImage* image) {
  CIImage* input = [[CIImage alloc] initWithImage:image];
  if (!input) {
    return nil;
  }
  const CGRect extent = input.extent;
  CIImage* output = [[input imageByClampingToExtent]
      imageByApplyingGaussianBlurWithSigma:extent.size.width * 0.07];
  CGImageRef made = [[CIContext context] createCGImage:output fromRect:extent];
  UIImage* result = made ? [UIImage imageWithCGImage:made] : nil;
  CGImageRelease(made);
  return result;
}

}  // namespace

UIColor* AccentColor() {
  return Color(CurrentTheme().accent, 1);
}

UIColor* InkColor() {
  return Color(CurrentTheme().ink, 1);
}

UIColor* SwitchColor() {
  return Color(CurrentTheme().on, 1);
}

UIImage* CoverImage() {
  static UIImage* cover;
  static dispatch_once_t once;
  dispatch_once(&once, ^{
    NSString* documents =
        NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
    for (NSString* folder in @[ documents, NSBundle.mainBundle.bundlePath ]) {
      for (NSString* name in @[ @"cover.png", @"cover.jpg", @"cover.jpeg" ]) {
        cover = cover ?: [UIImage imageWithContentsOfFile:[folder stringByAppendingPathComponent:name]];
      }
    }
    cover = cover ?: [UIImage new];
  });
  return cover;
}

@implementation Backdrop {
  UIImageView* _picture;
  CAGradientLayer* _shade;
}

- (instancetype)initWithShade:(CGFloat)shade sharp:(BOOL)sharp {
  if ((self = [super initWithFrame:CGRectZero])) {
    static UIImage* blurred;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
      blurred = Blurred(CoverImage());
    });
    const Theme& theme = CurrentTheme();
    self.backgroundColor = Color(theme.wall[1], 1);
    self.userInteractionEnabled = NO;
    self.clipsToBounds = YES;
    _picture = [[UIImageView alloc] initWithImage:sharp ? CoverImage() : blurred];
    _picture.contentMode = UIViewContentModeScaleAspectFill;
    [self addSubview:_picture];
    _shade = [CAGradientLayer layer];
    _shade.colors = @[
      (id)Color(theme.wall[0], shade).CGColor, (id)Color(theme.wall[1], MIN(1, shade + 0.12)).CGColor,
      (id)Color(theme.wall[2], MIN(1, shade + 0.2)).CGColor
    ];
    _shade.startPoint = CGPointMake(0.1, 0);
    _shade.endPoint = CGPointMake(0.9, 1);
    [self.layer addSublayer:_shade];
  }
  return self;
}

- (void)layoutSubviews {
  [super layoutSubviews];
  _picture.frame = self.bounds;
  [CATransaction begin];
  [CATransaction setDisableActions:YES];
  _shade.frame = self.bounds;
  [CATransaction commit];
}
@end
