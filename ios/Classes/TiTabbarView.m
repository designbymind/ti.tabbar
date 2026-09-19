/**
 * ti.tabbar
 *
 * A standalone UITabBar. It does NOT use UITabBarController and therefore
 * performs no navigation. Titanium/Alloy decides what a selection means.
 */

#import "TiTabbarView.h"
#import "TiBase.h"
#import "TiUtils.h"
#import <TitaniumKit/ImageLoader.h>

@implementation TiTabbarView

#pragma mark - Lifecycle

- (void)initializeState
{
    [super initializeState];

    _selectedIndex = NSNotFound;
    _pendingSelectedIndex = NSNotFound;
    _hasExplicitSelectedIndex = NO;

    _tabBar = [[UITabBar alloc] initWithFrame:self.bounds];
    _tabBar.delegate = self;
    _tabBar.autoresizingMask =
        UIViewAutoresizingFlexibleWidth |
        UIViewAutoresizingFlexibleHeight;

    [self addSubview:_tabBar];
}

- (void)dealloc
{
    _tabBar.delegate = nil;
}

#pragma mark - Layout

- (void)frameSizeChanged:(CGRect)frame bounds:(CGRect)bounds
{
    [super frameSizeChanged:frame bounds:bounds];

    _tabBar.frame = bounds;
}

- (id)accessibilityElement
{
    return _tabBar;
}

#pragma mark - Metrics

- (CGSize)tabBarFittingSize
{
    CGFloat width = CGRectGetWidth(_tabBar.bounds);

    if (width <= 0) {
        width = CGRectGetWidth(self.bounds);
    }

    return [_tabBar sizeThatFits:CGSizeMake(width, CGFLOAT_MAX)];
}

- (CGRect)visibleTabBarFrame
{
    [_tabBar layoutIfNeeded];

    if (@available(iOS 26.0, *)) {
        CGRect tabBarBounds =
            [_tabBar convertRect:_tabBar.bounds toView:self];
        CGRect visibleFrame = CGRectNull;

        for (UIView *subview in _tabBar.subviews) {
            if (subview.hidden || subview.alpha <= 0) {
                continue;
            }

            CGRect subviewFrame =
                [subview convertRect:subview.bounds toView:self];
            subviewFrame =
                CGRectIntersection(tabBarBounds, subviewFrame);

            if (CGRectIsNull(subviewFrame) || CGRectIsEmpty(subviewFrame)) {
                continue;
            }

            visibleFrame = CGRectIsNull(visibleFrame)
                ? subviewFrame
                : CGRectUnion(visibleFrame, subviewFrame);
        }

        if (!CGRectIsNull(visibleFrame) && !CGRectIsEmpty(visibleFrame)) {
            return visibleFrame;
        }
    }

    return CGRectNull;
}

- (CGFloat)tabBarHeight
{
    CGSize fittingSize = [self tabBarFittingSize];
    CGRect visibleFrame = [self visibleTabBarFrame];

    if (!CGRectIsNull(visibleFrame) &&
        CGRectGetHeight(visibleFrame) <= fittingSize.height) {
        return CGRectGetHeight(visibleFrame);
    }

    return MAX(0, fittingSize.height - [self safeAreaBottom]);
}

- (CGFloat)tabBarBottomSpacing
{
    CGSize fittingSize = [self tabBarFittingSize];

    return MAX(0, fittingSize.height - [self tabBarHeight]);
}

- (CGFloat)safeAreaBottom
{
    UIWindow *window = _tabBar.window ?: self.window;

    if (window != nil) {
        return MAX(0, window.safeAreaInsets.bottom);
    }

    return MAX(0, _tabBar.safeAreaInsets.bottom);
}

#pragma mark - Hit Testing

- (CGRect)tabBarInteractiveFrame
{
    CGRect visibleFrame = [self visibleTabBarFrame];

    if (!CGRectIsNull(visibleFrame) && !CGRectIsEmpty(visibleFrame)) {
        return visibleFrame;
    }

    CGRect tabBarFrame =
        [_tabBar convertRect:_tabBar.bounds toView:self];
    CGSize fittingSize = [self tabBarFittingSize];
    CGFloat fittingHeight =
        MIN(CGRectGetHeight(tabBarFrame), fittingSize.height);
    CGFloat visibleHeight =
        MIN(fittingHeight, [self tabBarHeight]);

    if (visibleHeight <= 0 || fittingHeight <= 0) {
        return CGRectNull;
    }

    return CGRectMake(
        CGRectGetMinX(tabBarFrame),
        CGRectGetMaxY(tabBarFrame) - fittingHeight,
        CGRectGetWidth(tabBarFrame),
        visibleHeight
    );
}

- (BOOL)pointInside:(CGPoint)point withEvent:(UIEvent *)event
{
    if (![super pointInside:point withEvent:event]) {
        return NO;
    }

    CGRect interactiveFrame = [self tabBarInteractiveFrame];

    if (CGRectIsNull(interactiveFrame) || CGRectIsEmpty(interactiveFrame)) {
        return YES;
    }

    return CGRectContainsPoint(interactiveFrame, point);
}

#pragma mark - Helpers

- (void)applySelectedIndex:(NSInteger)index
{
    if (_tabBar.items.count == 0) {
        _selectedIndex = NSNotFound;
        _tabBar.selectedItem = nil;
        return;
    }

    if (index < 0 || index >= (NSInteger)_tabBar.items.count) {
        return;
    }

    _tabBar.selectedItem = [_tabBar.items objectAtIndex:index];
    _selectedIndex = index;

    [self.proxy replaceValue:@(index)
                      forKey:@"selectedIndex"
                notification:NO];
}

- (NSDictionary *)definitionAtIndex:(NSInteger)index
{
    if (index < 0 || index >= (NSInteger)_itemDefinitions.count) {
        return nil;
    }

    id value = [_itemDefinitions objectAtIndex:index];

    if (![value isKindOfClass:[NSDictionary class]]) {
        return nil;
    }

    return (NSDictionary *)value;
}

#pragma mark - Rendering Mode

- (UIImageRenderingMode)renderingModeForDefinition:(NSDictionary *)definition
{
    NSString *renderingMode =
        [TiUtils stringValue:@"renderingMode"
                  properties:definition
                         def:@"automatic"];

    if ([renderingMode caseInsensitiveCompare:@"template"] == NSOrderedSame) {
        return UIImageRenderingModeAlwaysTemplate;
    }

    if ([renderingMode caseInsensitiveCompare:@"original"] == NSOrderedSame) {
        return UIImageRenderingModeAlwaysOriginal;
    }

    return UIImageRenderingModeAutomatic;
}

#pragma mark - Image Loading

- (UIImage *)loadImageFromValue:(id)value
{
    if (value == nil || value == [NSNull null]) {
        return nil;
    }

    NSURL *url = [TiUtils toURL:value proxy:self.proxy];

    if (url == nil) {
        NSLog(@"[WARN] ti.tabbar: Could not resolve image resource: %@", value);
        return nil;
    }

    UIImage *image = [[ImageLoader sharedLoader] loadImmediateImage:url];

    // Titanium's ImageLoader should handle local resources. This keeps direct
    // file URLs usable as a fallback.
    if (image == nil && url.isFileURL) {
        image = [UIImage imageWithContentsOfFile:url.path];
    }

    if (image == nil) {
        NSLog(@"[WARN] ti.tabbar: Could not load image resource: %@", value);
    }

    return image;
}

#pragma mark - Image Resizing

- (UIImage *)scaledImage:(UIImage *)image toFitSize:(CGSize)targetSize
{
    if (image == nil) {
        return nil;
    }

    if (targetSize.width <= 0 || targetSize.height <= 0) {
        return image;
    }

    CGSize imageSize = image.size;

    if (imageSize.width <= targetSize.width &&
        imageSize.height <= targetSize.height) {
        return image;
    }

    CGFloat widthRatio = targetSize.width / imageSize.width;
    CGFloat heightRatio = targetSize.height / imageSize.height;
    CGFloat scale = MIN(widthRatio, heightRatio);

    CGSize newSize =
        CGSizeMake(
            floor(imageSize.width * scale),
            floor(imageSize.height * scale)
        );

    UIGraphicsImageRendererFormat *format =
        [UIGraphicsImageRendererFormat defaultFormat];

    format.scale = [UIScreen mainScreen].scale;
    format.opaque = NO;

    UIGraphicsImageRenderer *renderer =
        [[UIGraphicsImageRenderer alloc] initWithSize:newSize
                                               format:format];

    return [renderer imageWithActions:^(UIGraphicsImageRendererContext *context) {
        [image drawInRect:CGRectMake(0, 0, newSize.width, newSize.height)];
    }];
}

- (UIImage *)circularImage:(UIImage *)image
{
    if (image == nil) {
        return nil;
    }

    CGSize size = image.size;

    if (size.width <= 0 || size.height <= 0) {
        return image;
    }

    UIGraphicsImageRendererFormat *format =
        [UIGraphicsImageRendererFormat defaultFormat];

    format.scale = [UIScreen mainScreen].scale;
    format.opaque = NO;

    UIGraphicsImageRenderer *renderer =
        [[UIGraphicsImageRenderer alloc] initWithSize:size
                                               format:format];

    return [renderer imageWithActions:^(UIGraphicsImageRendererContext *context) {
        CGRect rect = CGRectMake(0, 0, size.width, size.height);
        UIBezierPath *circle = [UIBezierPath bezierPathWithOvalInRect:rect];

        [circle addClip];
        [image drawInRect:rect];
    }];
}

- (CGFloat)iconSizeForDefinition:(NSDictionary *)definition
{
    CGFloat iconSize =
        [TiUtils floatValue:[definition objectForKey:@"iconSize"]
                        def:28.0];

    if (iconSize <= 0) {
        return 28.0;
    }

    return iconSize;
}

#pragma mark - Image Creation

- (UIImage *)imageForDefinition:(NSDictionary *)definition
                       imageKey:(NSString *)imageKey
                 systemImageKey:(NSString *)systemImageKey
                  renderingMode:(UIImageRenderingMode)renderingMode
{
    UIImage *image = nil;
    BOOL isCustomImage = NO;

    id imageValue = [definition objectForKey:imageKey];

    if (imageValue != nil && imageValue != [NSNull null]) {
        image = [self loadImageFromValue:imageValue];

        if (image != nil) {
            isCustomImage = YES;
        }
    }

    if (image == nil) {
        NSString *systemImageName =
            [TiUtils stringValue:systemImageKey
                      properties:definition
                             def:nil];

        if (systemImageName != nil && systemImageName.length > 0) {
            image = [UIImage systemImageNamed:systemImageName];
        }
    }

    if (image != nil && isCustomImage) {
        CGFloat iconSize = [self iconSizeForDefinition:definition];

        image =
            [self scaledImage:image
                    toFitSize:CGSizeMake(iconSize, iconSize)];

        BOOL circular =
            [TiUtils boolValue:[definition objectForKey:@"circular"]
                           def:NO];

        if (circular) {
            image = [self circularImage:image];
        }
    }

    if (image != nil) {
        image = [image imageWithRenderingMode:renderingMode];
    }

    return image;
}

#pragma mark - Image Insets

- (UIEdgeInsets)imageInsetsForDefinition:(NSDictionary *)definition
{
    id imageInsetsValue = [definition objectForKey:@"imageInsets"];

    if (![imageInsetsValue isKindOfClass:[NSDictionary class]]) {
        return UIEdgeInsetsZero;
    }

    NSDictionary *insets = (NSDictionary *)imageInsetsValue;

    CGFloat top = [TiUtils floatValue:[insets objectForKey:@"top"] def:0];
    CGFloat left = [TiUtils floatValue:[insets objectForKey:@"left"] def:0];
    CGFloat bottom = [TiUtils floatValue:[insets objectForKey:@"bottom"] def:0];
    CGFloat right = [TiUtils floatValue:[insets objectForKey:@"right"] def:0];

    return UIEdgeInsetsMake(top, left, bottom, right);
}

#pragma mark - Title Position

- (UIOffset)titlePositionAdjustmentForDefinition:(NSDictionary *)definition
{
    id adjustmentValue =
        [definition objectForKey:@"titlePositionAdjustment"];

    if (![adjustmentValue isKindOfClass:[NSDictionary class]]) {
        return UIOffsetZero;
    }

    NSDictionary *adjustment = (NSDictionary *)adjustmentValue;

    CGFloat horizontal =
        [TiUtils floatValue:[adjustment objectForKey:@"horizontal"] def:0];

    CGFloat vertical =
        [TiUtils floatValue:[adjustment objectForKey:@"vertical"] def:0];

    return UIOffsetMake(horizontal, vertical);
}

#pragma mark - Titanium Properties

- (void)setItems_:(id)value
{
    ENSURE_TYPE(value, NSArray);

    _itemDefinitions = [(NSArray *)value copy];

    NSMutableArray *nativeItems =
        [NSMutableArray arrayWithCapacity:_itemDefinitions.count];

    NSInteger index = 0;

    for (id rawDefinition in _itemDefinitions) {
        if (![rawDefinition isKindOfClass:[NSDictionary class]]) {
            index++;
            continue;
        }

        NSDictionary *definition = (NSDictionary *)rawDefinition;

        NSString *title =
            [TiUtils stringValue:@"title"
                      properties:definition
                             def:nil];

        UIImageRenderingMode renderingMode =
            [self renderingModeForDefinition:definition];

        UIImage *image =
            [self imageForDefinition:definition
                            imageKey:@"image"
                      systemImageKey:@"systemImage"
                       renderingMode:renderingMode];

        UIImage *selectedImage =
            [self imageForDefinition:definition
                            imageKey:@"selectedImage"
                      systemImageKey:@"selectedSystemImage"
                       renderingMode:renderingMode];

        UITabBarItem *item =
            [[UITabBarItem alloc] initWithTitle:title
                                         image:image
                                 selectedImage:selectedImage];

        item.tag = index;
        item.imageInsets = [self imageInsetsForDefinition:definition];
        item.titlePositionAdjustment =
            [self titlePositionAdjustmentForDefinition:definition];

        id enabledValue = [definition objectForKey:@"enabled"];

        if (enabledValue != nil && enabledValue != [NSNull null]) {
            item.enabled = [TiUtils boolValue:enabledValue def:YES];
        }

        id badgeValue = [definition objectForKey:@"badge"];

        if (badgeValue != nil && badgeValue != [NSNull null]) {
            item.badgeValue = [TiUtils stringValue:badgeValue];
        }

        [nativeItems addObject:item];

        index++;
    }

    [_tabBar setItems:nativeItems animated:NO];

    if (_tabBar.items.count == 0) {
        _selectedIndex = NSNotFound;
        _tabBar.selectedItem = nil;
        return;
    }

    // Titanium may apply creation properties in any order. If selectedIndex
    // arrived before items, honor that pending value now.
    if (_hasExplicitSelectedIndex &&
        _pendingSelectedIndex != NSNotFound &&
        _pendingSelectedIndex >= 0 &&
        _pendingSelectedIndex < (NSInteger)_tabBar.items.count) {
        [self applySelectedIndex:_pendingSelectedIndex];
    } else {
        [self applySelectedIndex:0];
    }
}

- (void)setSelectedIndex_:(id)value
{
    NSInteger index = [TiUtils intValue:value];

    _hasExplicitSelectedIndex = YES;
    _pendingSelectedIndex = index;

    if (_tabBar.items.count == 0) {
        return;
    }

    [self applySelectedIndex:index];
}

#pragma mark - UITabBarDelegate

- (void)tabBar:(UITabBar *)tabBar didSelectItem:(UITabBarItem *)item
{
    NSUInteger itemIndex = [tabBar.items indexOfObject:item];

    if (itemIndex == NSNotFound) {
        return;
    }

    NSInteger index = (NSInteger)itemIndex;
    NSInteger previousIndex = _selectedIndex;

    _selectedIndex = index;
    _pendingSelectedIndex = index;
    _hasExplicitSelectedIndex = YES;

    [self.proxy replaceValue:@(index)
                      forKey:@"selectedIndex"
                notification:NO];

    if (![self.proxy _hasListeners:@"select"]) {
        return;
    }

    NSDictionary *definition = [self definitionAtIndex:index];

    NSMutableDictionary *event =
        [NSMutableDictionary dictionaryWithObjectsAndKeys:
            @(index), @"index",
            nil];

    if (previousIndex != NSNotFound) {
        [event setObject:@(previousIndex) forKey:@"previousIndex"];
    } else {
        [event setObject:[NSNull null] forKey:@"previousIndex"];
    }

    if (definition != nil) {
        id identifier = [definition objectForKey:@"id"];

        if (identifier != nil && identifier != [NSNull null]) {
            [event setObject:[TiUtils stringValue:identifier] forKey:@"id"];
        }

        id title = [definition objectForKey:@"title"];

        if (title != nil && title != [NSNull null]) {
            [event setObject:[TiUtils stringValue:title] forKey:@"title"];
        }
    }

    [self.proxy fireEvent:@"select" withObject:event];
}

@end
