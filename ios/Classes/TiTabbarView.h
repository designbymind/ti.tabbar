/**
 * ti.tabbar
 */

#import "TiUIView.h"
#import <UIKit/UIKit.h>

@interface TiTabbarView : TiUIView <UITabBarDelegate>
{
@private
    UITabBar *_tabBar;
    NSArray *_itemDefinitions;

    NSInteger _selectedIndex;
    NSInteger _pendingSelectedIndex;
    BOOL _hasExplicitSelectedIndex;
}

- (CGFloat)tabBarHeight;
- (CGFloat)tabBarBottomSpacing;
- (CGFloat)safeAreaBottom;

@end
