/**
 * ti.tabbar
 */

#import "TiViewProxy.h"

@interface TiTabbarViewProxy : TiViewProxy

- (NSDictionary *)visibleTabBarFrame;
- (NSDictionary *)actionButtonFrame;
- (NSDictionary *)leftActionButtonFrame;
- (NSNumber *)occupiedBottomHeight;
- (NSNumber *)tabBarHeight;
- (NSNumber *)tabBarBottomSpacing;
- (NSNumber *)safeAreaBottom;

@end
