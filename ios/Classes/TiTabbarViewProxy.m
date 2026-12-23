/**
 * ti.tabbar
 */

#import "TiTabbarViewProxy.h"
#import "TiTabbarView.h"
#import "TiUtils.h"

// TiProxy's subclass hooks are not part of TitaniumKit's public headers.
@interface TiViewProxy (TiTabbarListenerHooks)
- (void)_listenerAdded:(NSString *)type count:(int)count;
- (void)_listenerRemoved:(NSString *)type count:(int)count;
@end

@implementation TiTabbarViewProxy

- (void)show:(id)args
{
    [self setTabBarVisible:YES arguments:args];
}

- (void)hide:(id)args
{
    [self setTabBarVisible:NO arguments:args];
}

- (void)setTitaniumVisibility:(BOOL)visible arguments:(id)args
{
    if (visible) [super show:args];
    else [super hide:args];
}

- (void)setTabBarVisible:(BOOL)visible arguments:(id)args
{
    id firstArgument = [args isKindOfClass:NSArray.class] ? [args firstObject] : args;
    NSDictionary *options = [firstArgument isKindOfClass:NSDictionary.class] ? firstArgument : nil;
    BOOL animated = [TiUtils boolValue:@"animated" properties:options def:NO];
    BOOL fade = [TiUtils boolValue:@"fade" properties:options def:NO];
    CGFloat milliseconds = [TiUtils floatValue:options[@"duration"] def:250];
    NSTimeInterval duration = animated && isfinite(milliseconds) && milliseconds > 0 ? milliseconds / 1000.0 : 0;

    TiThreadPerformOnMainThread(^{
        TiTabbarView *view = [self viewInitialized] ? (TiTabbarView *)[self view] : nil;
        if (duration == 0 || view == nil || UIAccessibilityIsReduceMotionEnabled()) {
            [view cancelVisibilityAnimation];
        } else if (visible) {
            [view prepareAnimatedShow:duration fade:fade];
        } else {
            // Titanium can detach the view on hide. Keep it attached until the
            // exit animation has completed, then forward the original call.
            __weak TiTabbarViewProxy *weakSelf = self;
            if ([view animateHide:duration fade:fade completion:^{
                [weakSelf setTitaniumVisibility:NO arguments:args];
            }]) return;
        }
        [self setTitaniumVisibility:visible arguments:args];
    }, NO);
}

- (void)_listenerAdded:(NSString *)type count:(int)count
{
    [super _listenerAdded:type count:count];
    [self listenersChanged:type];
}

- (void)_listenerRemoved:(NSString *)type count:(int)count
{
    [super _listenerRemoved:type count:count];
    [self listenersChanged:type];
}

- (void)listenersChanged:(NSString *)type
{
    if (![type isEqualToString:@"actionlongpress"]) return;
    TiThreadPerformOnMainThread(^{
        if ([self viewInitialized]) [(TiTabbarView *)[self view] updateActionLongPress];
    }, NO);
}

- (NSNumber *)presentActionButton:(id)args
{
    id firstArgument = [args isKindOfClass:NSArray.class] ? [args firstObject] : args;
    NSDictionary *options = [firstArgument isKindOfClass:NSDictionary.class] ? firstArgument : nil;
    TiViewProxy *overlay = [options[@"overlayView"] isKindOfClass:TiViewProxy.class] ? options[@"overlayView"] : nil;
    BOOL animated = [TiUtils boolValue:@"animated" properties:options def:YES];
    __block BOOL presented = NO;
    TiThreadPerformOnMainThread(^{
        if (![self viewAttached] || ![overlay viewAttached]) return;
        presented = [(TiTabbarView *)[self view] presentActionButtonOverView:[overlay view] options:options animated:animated];
    }, YES);
    return @(presented);
}

- (void)restoreActionButton:(id)args
{
    id firstArgument = [args isKindOfClass:NSArray.class] ? [args firstObject] : args;
    NSDictionary *options = [firstArgument isKindOfClass:NSDictionary.class] ? firstArgument : nil;
    BOOL animated = [TiUtils boolValue:@"animated" properties:options def:YES];
    TiThreadPerformOnMainThread(^{
        if ([self viewInitialized]) [(TiTabbarView *)[self view] restoreActionButtonAnimated:animated];
    }, YES);
}

- (NSDictionary *)readFrame:(CGRect (^)(TiTabbarView *view))read
{
    __block CGRect frame = CGRectNull;
    if ([self viewAttached]) {
        TiThreadPerformOnMainThread(^{
            TiTabbarView *view = (TiTabbarView *)[self view];
            [view layoutIfNeeded];
            frame = read(view);
        }, YES);
    }
    if (CGRectIsNull(frame) || CGRectIsEmpty(frame)) return nil;
    return @{ @"x": @(frame.origin.x), @"y": @(frame.origin.y),
              @"width": @(frame.size.width), @"height": @(frame.size.height) };
}

- (NSDictionary *)visibleTabBarFrame
{
    return [self readFrame:^CGRect(TiTabbarView *view) { return [view visibleTabBarFrame]; }];
}

- (NSDictionary *)actionButtonFrame
{
    return [self readFrame:^CGRect(TiTabbarView *view) { return [view actionButtonFrame]; }];
}

- (NSDictionary *)leftActionButtonFrame
{
    return [self readFrame:^CGRect(TiTabbarView *view) { return [view leftActionButtonFrame]; }];
}

- (NSNumber *)occupiedBottomHeight
{
    __block CGFloat height = 0;
    if ([self viewAttached]) {
        TiThreadPerformOnMainThread(^{
            TiTabbarView *view = (TiTabbarView *)[self view];
            [view layoutIfNeeded];
            height = [view occupiedBottomHeight];
        }, YES);
    }
    return @(height);
}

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
