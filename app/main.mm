#import <Metal/Metal.h>
#import <UIKit/UIKit.h>
#include <sys/utsname.h>
#include "tests.h"

@interface ViewController : UIViewController
@end
@implementation ViewController {
  UITextView* _text;
  NSMutableString* _log;
  NSURL* _file;
}
- (void)viewDidLoad {
  [super viewDidLoad];
  self.view.backgroundColor = UIColor.blackColor;
  _log = [NSMutableString string];
  NSURL* documents = [NSFileManager.defaultManager URLsForDirectory:NSDocumentDirectory inDomains:NSUserDomainMask].firstObject;
  _file = [documents URLByAppendingPathComponent:@"vita-port-test.txt"];
  _text = [[UITextView alloc] initWithFrame:CGRectZero];
  _text.editable = NO;
  _text.backgroundColor = UIColor.blackColor;
  _text.textColor = UIColor.whiteColor;
  _text.font = [UIFont monospacedSystemFontOfSize:14 weight:UIFontWeightRegular];
  _text.translatesAutoresizingMaskIntoConstraints = NO;
  [self.view addSubview:_text];
  UILayoutGuide* safe = self.view.safeAreaLayoutGuide;
  [NSLayoutConstraint activateConstraints:@[
    [_text.topAnchor constraintEqualToAnchor:safe.topAnchor constant:12],
    [_text.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor],
    [_text.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:12],
    [_text.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-12],
  ]];
  struct utsname name;
  uname(&name);
  [self add:[NSString stringWithFormat:@"Vita port test 1\n%s, iOS %@", name.machine, UIDevice.currentDevice.systemVersion]];
  id<MTLDevice> gpu = MTLCreateSystemDefaultDevice();
  BOOL bc = NO;
  if (@available(iOS 16.4, *)) bc = gpu.supportsBCTextureCompression;
  [self add:[NSString stringWithFormat:@"INFO  GPU: %@, BC textures: %@, raster order groups: %@", gpu.name ?: @"none",
                                       bc ? @"yes" : @"no", gpu.rasterOrderGroupsSupported ? @"yes" : @"no"]];
  NSString* module = [NSBundle.mainBundle.bundlePath stringByAppendingPathComponent:@"vt_module.dylib"];
  dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
    __block int failed = 0;
    run_tests(module.UTF8String, [&](const std::string& test, Result result, const std::string& detail) {
      if (result == Result::Fail) failed++;
      const char* mark = result == Result::Pass ? "PASS" : result == Result::Fail ? "FAIL" : "INFO";
      NSString* line = [NSString stringWithFormat:@"%s  %s: %s", mark, test.c_str(), detail.c_str()];
      dispatch_sync(dispatch_get_main_queue(), ^{ [self add:line]; });
    });
    const int count = failed;
    dispatch_async(dispatch_get_main_queue(), ^{
      [self add:count ? [NSString stringWithFormat:@"\nDONE: %d failed", count] : @"\nDONE: all passed"];
    });
  });
}
- (void)add:(NSString*)line {
  [_log appendFormat:@"%@\n", line];
  _text.text = _log;
  [_log writeToURL:_file atomically:YES encoding:NSUTF8StringEncoding error:nil];
}
@end

@interface AppDelegate : UIResponder <UIApplicationDelegate>
@property(nonatomic, strong) UIWindow* window;
@end
@implementation AppDelegate
- (BOOL)application:(UIApplication*)application didFinishLaunchingWithOptions:(NSDictionary*)options {
  self.window = [[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
  self.window.rootViewController = [ViewController new];
  [self.window makeKeyAndVisible];
  return YES;
}
@end

int main(int argc, char** argv) {
  @autoreleasepool {
    return UIApplicationMain(argc, argv, nil, NSStringFromClass(AppDelegate.class));
  }
}
