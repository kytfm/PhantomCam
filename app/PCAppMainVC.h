#pragma once
#import <UIKit/UIKit.h>
#import <PhotosUI/PhotosUI.h>

@interface PCAppMainVC : UIViewController <PHPickerViewControllerDelegate>

+ (instancetype)shared;
- (void)beginPickWithType:(NSString *)type;   // @"video" | @"photo"

@end
