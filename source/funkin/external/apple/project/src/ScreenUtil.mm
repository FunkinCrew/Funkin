#import "ScreenUtil.hpp"

#import <TargetConditionals.h>
#if TARGET_OS_IOS
#import <UIKit/UIKit.h>
#endif
#import <Foundation/Foundation.h>

#if TARGET_OS_IOS
static UIWindow *Apple_ScreenUtil_KeyWindow()
{
	UIWindow *fallback = nil;

	for (UIScene *scene in UIApplication.sharedApplication.connectedScenes)
	{
		if (![scene isKindOfClass:UIWindowScene.class])
			continue;

		for (UIWindow *window in ((UIWindowScene *)scene).windows)
		{
			if (window.isKeyWindow)
			{
				if (scene.activationState == UISceneActivationStateForegroundActive)
					return window;

				fallback = window;
			}
		}
	}

	return fallback;
}
#endif

void Apple_ScreenUtil_GetSafeAreaInsets(double* top, double* bottom, double* left, double* right)
{
  #if TARGET_OS_IOS
  if (@available(iOS 11, *))
  {
    UIWindow *window = Apple_ScreenUtil_KeyWindow();
    if (window)
    {
      UIEdgeInsets insets = window.safeAreaInsets;
      CGFloat scale = window.screen.nativeScale;

      (*top) = (double)(insets.top * scale);
      (*bottom) = (double)(insets.bottom * scale);
      (*left) = (double)(insets.left * scale);
      (*right)  = (double)(insets.right * scale);
      return;
    }
  }
  #endif

  (*top) = 0.0;
  (*bottom) = 0.0;
  (*left) = 0.0;
  (*right) = 0.0;
}

void Apple_ScreenUtil_GetScreenSize(double* width, double* height)
{
  #if TARGET_OS_IOS
  if (@available(iOS 11, *))
  {
    UIWindow *window = Apple_ScreenUtil_KeyWindow();
    if (window && window.rootViewController)
    {
      UIView *view = window.rootViewController.view;
      CGSize size = view.bounds.size;
      CGFloat scale = window.screen.nativeScale;

      (*width) = (double)((int)(size.width  * scale));
      (*height) = (double)((int)(size.height * scale));
      return;
    }
  }
  #endif

  (*width) = 0.0;
  (*height) = 0.0;
}
