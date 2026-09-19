/**
 * ti.tabbar
 */

#import "TiTabbarViewProxy.h"
#import "TiTabbarView.h"

@implementation TiTabbarViewProxy

- (NSNumber *)tabBarHeight
{
    __block CGFloat height = 0;

    if ([self viewAttached]) {
        TiThreadPerformOnMainThread(^{
            height = [(TiTabbarView *)[self view] tabBarHeight];
        }, YES);
    }

    return @(height);
}

- (NSNumber *)tabBarBottomSpacing
{
    __block CGFloat spacing = 0;

    if ([self viewAttached]) {
        TiThreadPerformOnMainThread(^{
            spacing = [(TiTabbarView *)[self view] tabBarBottomSpacing];
        }, YES);
    }

    return @(spacing);
}

- (NSNumber *)safeAreaBottom
{
    __block CGFloat inset = 0;

    if ([self viewAttached]) {
        TiThreadPerformOnMainThread(^{
            inset = [(TiTabbarView *)[self view] safeAreaBottom];
        }, YES);
    }

    return @(inset);
}

@end
