/**
 * ti.tabbar
 */

#import "TiViewProxy.h"

@interface TiTabbarViewProxy : TiViewProxy

- (NSDictionary *)visibleTabBarFrame;
- (NSDictionary *)actionButtonFrame;
- (NSNumber *)occupiedBottomHeight;
- (NSNumber *)tabBarHeight;
- (NSNumber *)tabBarBottomSpacing;
- (NSNumber *)safeAreaBottom;

@end
