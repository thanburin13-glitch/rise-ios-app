#import "theme.h"

#import <CoreImage/CoreImage.h>

namespace {

UIColor* Color(int rgb, CGFloat alpha) {
  return [UIColor colorWithRed:((rgb >> 16) & 255) / 255.0
                         green:((rgb >> 8) & 255) / 255.0
                          blue:(rgb & 255) / 255.0
                         alpha:alpha];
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
  return Color(0xFFB23E, 1);
}

UIColor* InkColor() {
  return Color(0x170A08, 1);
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

- (instancetype)initWithShade:(CGFloat)shade {
  if ((self = [super initWithFrame:CGRectZero])) {
    static UIImage* blurred;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
      blurred = Blurred(CoverImage());
    });
    self.backgroundColor = Color(0x1B1113, 1);
    self.userInteractionEnabled = NO;
    self.clipsToBounds = YES;
    _picture = [[UIImageView alloc] initWithImage:blurred];
    _picture.contentMode = UIViewContentModeScaleAspectFill;
    [self addSubview:_picture];
    _shade = [CAGradientLayer layer];
    _shade.colors = @[
      (id)Color(0x3A1418, shade).CGColor, (id)Color(0x1D0D10, MIN(1, shade + 0.12)).CGColor,
      (id)Color(0x0C0708, MIN(1, shade + 0.2)).CGColor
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
