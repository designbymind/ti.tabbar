/**
 * ti.tabbar
 */

#import "TiUIView.h"
#import <UIKit/UIKit.h>

@interface TiTabbarView : TiUIView <UITabBarDelegate>
{
@private
    UITabBar *_tabBar;
    CGFloat _visibleWidth;
    CGFloat _visibleHeight;
    BOOL _layingOutTabBar;
    NSArray *_itemDefinitions;

    NSInteger _selectedIndex;
    NSInteger _pendingSelectedIndex;
    BOOL _hasExplicitSelectedIndex;
}

- (CGRect)visibleTabBarFrame;
- (CGRect)actionButtonFrame;
- (CGFloat)occupiedBottomHeight;
- (CGFloat)tabBarHeight;
- (CGFloat)tabBarBottomSpacing;
- (CGFloat)safeAreaBottom;
- (void)cancelVisibilityAnimation;
- (void)prepareAnimatedShow:(NSTimeInterval)duration fade:(BOOL)fade;
- (BOOL)animateHide:(NSTimeInterval)duration fade:(BOOL)fade completion:(void (^)(void))completion;

@end
