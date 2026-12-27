/**
 * ti.tabbar
 *
 * Standalone UIKit tab selection. Titanium/Alloy owns navigation.
 */

#import "TiTabbarView.h"
#import "TiBase.h"
#import "TiUtils.h"
#import <TitaniumKit/ImageLoader.h>
#import <QuartzCore/QuartzCore.h>

static NSString *const TiTabbarVisibilityAnimationKey = @"ti.tabbar.visibility";

/** Carries the action button above an overlay and reports when that overlay is gone. */
@interface TiTabbarLiftedActionHost : UIView
@property (nonatomic, copy) void (^overlayRemoved)(void);
@end

@implementation TiTabbarLiftedActionHost
- (void)didMoveToWindow
{
    [super didMoveToWindow];
    if (self.window != nil) return;
    // A full-screen modal also detaches the window. Only a removed overlay counts.
    __weak TiTabbarLiftedActionHost *weakSelf = self;
    dispatch_async(dispatch_get_main_queue(), ^{
        TiTabbarLiftedActionHost *host = weakSelf;
        if (host.window == nil && host.superview.superview == nil && host.overlayRemoved != nil) host.overlayRemoved();
    });
}
@end

@implementation TiTabbarView {
    UIButton *_actionButton;
    CGRect _actionFrame;
    BOOL _actionHidden;
    TiTabbarLiftedActionHost *_liftedHost;
    NSDictionary *_liftedDefinition;
    NSUInteger _liftID;
    UILongPressGestureRecognizer *_actionLongPress;
    NSDictionary *_actionDefinition;
    UIButton *_leftActionButton;
    NSDictionary *_leftActionDefinition;
    UILongPressGestureRecognizer *_leftActionLongPress;
    BOOL _rightAlignedRow;
    BOOL _centeredTabs;
    BOOL _edgeActions;
    CGFloat _actionButtonRightPadding;
    BOOL _metricsQueued;
    NSDictionary *_lastMetrics;
    NSTimeInterval _pendingShowDuration;
    BOOL _pendingShowFade;
    NSUInteger _visibilityAnimationID;
    BOOL _visibilityAnimating;
    BOOL _visibilityTarget;
    BOOL _previousAccessibilityHidden;
    void (^_visibilityCompletion)(void);
}

#pragma mark - Lifecycle

- (void)initializeState
{
    [super initializeState];

    _selectedIndex = NSNotFound;
    _pendingSelectedIndex = NSNotFound;
    _hasExplicitSelectedIndex = NO;
    _actionButtonRightPadding = NAN;

    _tabBar = [[UITabBar alloc] initWithFrame:self.bounds];
    _tabBar.delegate = self;
    _tabBar.clipsToBounds = NO;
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

    [self layoutTabBar];
}

// Scale the complete public UITabBar uniformly; UIKit retains ownership of
// its capsule, item, icon, and label proportions. No private subviews are changed.
- (void)layoutSubviews
{
    [super layoutSubviews];
    [self layoutTabBar];
}

- (void)didMoveToWindow
{
    [super didMoveToWindow];
    _lastMetrics = nil;
    [self setNeedsLayout];
    if (self.window != nil) {
        [self startPendingShow];
    } else if (_visibilityAnimating) {
        [self finishVisibilityAnimation];
    }
}

- (void)safeAreaInsetsDidChange
{
    [super safeAreaInsetsDidChange];
    [self setNeedsLayout];
}

- (void)setVisible_:(id)value
{
    if (![TiUtils boolValue:value]) [self cancelVisibilityAnimation];
    [super setVisible_:value];
    [self startPendingShow];
    [self scheduleMetricsChange];
}

#pragma mark - Visibility Animation

- (void)prepareAnimatedShow:(NSTimeInterval)duration fade:(BOOL)fade
{
    if (_visibilityAnimating && !_visibilityTarget) {
        [self animateVisibility:YES duration:duration fade:fade completion:nil];
    } else if (self.hidden || self.window == nil) {
        _pendingShowDuration = duration;
        _pendingShowFade = fade;
    }
}

- (void)startPendingShow
{
    if (_pendingShowDuration == 0 || self.window == nil || self.hidden) return;
    NSTimeInterval duration = _pendingShowDuration;
    _pendingShowDuration = 0;
    [self animateVisibility:YES duration:duration fade:_pendingShowFade completion:nil];
}

- (BOOL)animateHide:(NSTimeInterval)duration fade:(BOOL)fade completion:(void (^)(void))completion
{
    _pendingShowDuration = 0;
    if (self.window == nil || self.hidden) return NO;
    if (!_visibilityAnimating || _visibilityTarget) {
        [self animateVisibility:NO duration:duration fade:fade completion:completion];
    }
    return YES;
}

- (void)cancelVisibilityAnimation
{
    _pendingShowDuration = 0;
    if (!_visibilityAnimating) return;
    _visibilityAnimationID++;
    _visibilityAnimating = NO;
    _visibilityCompletion = nil;
    self.accessibilityElementsHidden = _previousAccessibilityHidden;
    [self.layer removeAnimationForKey:TiTabbarVisibilityAnimationKey];
}

- (void)finishVisibilityAnimation
{
    void (^completion)(void) = _visibilityCompletion;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    if (!_visibilityTarget) self.hidden = YES;
    [self cancelVisibilityAnimation];
    if (completion != nil) completion();
    [CATransaction commit];
    [self scheduleMetricsChange];
}

- (void)animateVisibility:(BOOL)visible duration:(NSTimeInterval)duration fade:(BOOL)fade completion:(void (^)(void))completion
{
    [self layoutIfNeeded];
    CGRect row = [self visibleRowFrame];
    if (CGRectIsNull(row) || CGRectIsEmpty(row)) row = self.bounds;

    // The animation offsets position in the layer's parent coordinate space.
    // Measure to the window edge so inset hosts and full-window hosts both
    // move the entire visible row offscreen.
    UIView *parent = self.superview;
    CGRect rowInParent = [self convertRect:row toView:parent];
    CGRect windowInParent = [parent convertRect:self.window.bounds fromView:self.window];
    CGFloat travel = MAX(0, ceil(CGRectGetMaxY(windowInParent) - CGRectGetMinY(rowInParent)));

    // Keep the model position and opacity intact. Reverse from the displayed position.
    CALayer *layer = self.layer;
    CALayer *presentation = _visibilityAnimating ? layer.presentationLayer : nil;
    CGFloat y = presentation != nil ? presentation.position.y - layer.position.y : (visible ? travel : 0);

    CABasicAnimation *slide = [CABasicAnimation animationWithKeyPath:@"position.y"];
    slide.additive = YES;
    slide.fromValue = @(y);
    slide.toValue = @(visible ? 0 : travel);
    slide.duration = duration;

    CAAnimation *animation = slide;
    if (fade) {
        CGFloat opacityDelta = presentation != nil ? presentation.opacity - layer.opacity : (visible ? -layer.opacity : 0);
        CABasicAnimation *opacity = [CABasicAnimation animationWithKeyPath:@"opacity"];
        opacity.additive = YES;
        opacity.fromValue = @(opacityDelta);
        opacity.toValue = @(visible ? 0 : -layer.opacity);
        opacity.duration = duration;

        CAAnimationGroup *group = [CAAnimationGroup animation];
        group.animations = @[slide, opacity];
        group.duration = duration;
        animation = group;
    }
    animation.timingFunction = [CAMediaTimingFunction functionWithName:visible ? kCAMediaTimingFunctionEaseOut : kCAMediaTimingFunctionEaseIn];
    animation.fillMode = kCAFillModeBoth;
    animation.removedOnCompletion = NO;

    if (!_visibilityAnimating) _previousAccessibilityHidden = self.accessibilityElementsHidden;
    self.accessibilityElementsHidden = YES;
    _visibilityAnimating = YES;
    _visibilityTarget = visible;
    _visibilityCompletion = [completion copy];
    NSUInteger animationID = ++_visibilityAnimationID;
    __weak TiTabbarView *weakSelf = self;
    [CATransaction begin];
    [CATransaction setCompletionBlock:^{
        TiTabbarView *view = weakSelf;
        if (view != nil && view->_visibilityAnimationID == animationID) {
            [view finishVisibilityAnimation];
        }
    }];
    [layer addAnimation:animation forKey:TiTabbarVisibilityAnimationKey];
    [CATransaction commit];
}

#pragma mark - Layout

- (void)layoutTabBar
{
    if (_layingOutTabBar || _tabBar == nil) return;
    _layingOutTabBar = YES;
    if (_actionButton != nil) {
        [self layoutBarAndAction];
    } else {
        _leftActionButton.hidden = YES;
        if (_centeredTabs) {
            [self layoutCenteredCapsuleInSlot:[self centeredSlotWithin:[self actionLayoutBounds]]];
        } else {
            [self layoutNativeBarInRect:self.bounds limitWidth:NO];
        }
    }
    _layingOutTabBar = NO;
    [self scheduleMetricsChange];
}

- (void)layoutNativeBarInRect:(CGRect)rect limitWidth:(BOOL)limitWidth
{
    _tabBar.transform = CGAffineTransformIdentity;
    _tabBar.frame = rect;
    if ((_visibleWidth > 0 || _visibleHeight > 0) && CGRectGetWidth(rect) > 0) {
        CGSize fitting = [_tabBar sizeThatFits:CGSizeMake(CGRectGetWidth(rect), CGFLOAT_MAX)];
        if (fitting.height > 0) {
            _tabBar.bounds = CGRectMake(0, 0, CGRectGetWidth(rect), fitting.height);
            _tabBar.center = CGPointMake(CGRectGetMidX(rect), CGRectGetMaxY(rect) - fitting.height / 2);
            [_tabBar setNeedsLayout];
            [_tabBar layoutIfNeeded];
            CGRect naturalFrame = [self visibleTabBarFrame];
            if (!CGRectIsNull(naturalFrame) && !CGRectIsEmpty(naturalFrame)) {
                CGFloat scale = _visibleWidth > 0
                    ? _visibleWidth / CGRectGetWidth(naturalFrame)
                    : _visibleHeight / CGRectGetHeight(naturalFrame);
                if (limitWidth) scale = MIN(scale, CGRectGetWidth(rect) / CGRectGetWidth(naturalFrame));
                _tabBar.transform = CGAffineTransformMakeScale(scale, scale);
                _tabBar.center = CGPointMake(CGRectGetMidX(rect), CGRectGetMaxY(rect) - fitting.height * scale / 2);
                CGRect visible = [self visibleTabBarFrame];
                CGPoint center = _tabBar.center;
                center.x += CGRectGetMidX(rect) - CGRectGetMidX(visible);
                _tabBar.center = center;
            }
        }
    }
}

- (CGRect)tabSlotInRect:(CGRect)row actionSize:(CGFloat)size gap:(CGFloat)gap left:(BOOL)left right:(BOOL)right
{
    if (left) {
        row.origin.x += size + gap;
        row.size.width -= size + gap;
    }
    if (right) row.size.width -= size + gap;
    return row;
}

- (CGRect)measureBarInRow:(CGRect)row actionSize:(CGFloat *)size maximumSize:(CGFloat)maximum
    gap:(CGFloat)gap left:(BOOL)left right:(BOOL)right
{
    CGRect slot = [self tabSlotInRect:row actionSize:*size gap:gap left:left right:right];
    [self layoutNativeBarInRect:slot limitWidth:YES];
    CGRect bar = [self tabBarInteractiveFrame];
    if (CGRectIsNull(bar) || CGRectIsEmpty(bar)) return CGRectNull;

    CGFloat matchingSize = MIN(maximum, MAX(44, CGRectGetHeight(bar)));
    if (fabs(matchingSize - *size) > 0.5) {
        *size = matchingSize;
        slot = [self tabSlotInRect:row actionSize:*size gap:gap left:left right:right];
        [self layoutNativeBarInRect:slot limitWidth:YES];
        bar = [self tabBarInteractiveFrame];
    }
    return CGRectIsEmpty(bar) ? CGRectNull : bar;
}

- (CGFloat)rightEdgeForRowBounds:(CGRect)bounds within:(CGRect)row
{
    CGRect window = self.window == nil ? self.bounds : [self convertRect:self.window.bounds fromView:self.window];
    CGFloat padding = _actionButtonRightPadding;
    if (!isfinite(padding)) {
        if (self.window == nil) return CGRectGetMaxX(row);
        padding = MAX(0, CGRectGetMaxY(window) - CGRectGetMaxY(bounds));
    }
    return MIN(CGRectGetMaxX(row), CGRectGetMaxX(window) - padding);
}

- (CGRect)actionLayoutBounds
{
    UIEdgeInsets safe = self.safeAreaInsets;
    CGRect row = self.bounds;
    row.origin.x += safe.left;
    row.size.width -= safe.left + safe.right;
    if (@available(iOS 26.0, *)) return row; // UIKit supplies the floating capsule margins.
    return CGRectInset(row, 8, 0);
}

- (CGFloat)edgeActionInsetForBar:(CGRect)bar within:(CGRect)row
{
    if (self.window == nil) return 0;
    CGRect window = [self convertRect:self.window.bounds fromView:self.window];
    CGFloat bottomSpacing = MAX(0, CGRectGetMaxY(window) - CGRectGetMaxY(bar));
    CGFloat leftMargin = CGRectGetMinX(row) - CGRectGetMinX(window);
    CGFloat rightMargin = CGRectGetMaxX(window) - CGRectGetMaxX(row);
    return MAX(0, bottomSpacing - MIN(leftMargin, rightMargin));
}

- (CGRect)centeredSlotWithin:(CGRect)row
{
    CGRect window = self.window == nil ? self.bounds : [self convertRect:self.window.bounds fromView:self.window];
    CGFloat center = CGRectGetMidX(window);
    if (center <= CGRectGetMinX(row) || center >= CGRectGetMaxX(row)) return row;
    CGFloat halfWidth = MIN(center - CGRectGetMinX(row), CGRectGetMaxX(row) - center);
    return CGRectMake(center - halfWidth, CGRectGetMinY(row), 2 * halfWidth, CGRectGetHeight(row));
}

- (CGRect)layoutCenteredCapsuleInSlot:(CGRect)slot
{
    [self layoutNativeBarInRect:slot limitWidth:YES];
    CGRect frame = [self tabBarInteractiveFrame];
    if (CGRectIsNull(frame) || CGRectIsEmpty(frame)) return CGRectNull;
    CGFloat offset = CGRectGetMidX(slot) - CGRectGetMidX(frame);
    _tabBar.center = CGPointMake(_tabBar.center.x + offset, _tabBar.center.y);
    return CGRectOffset(frame, offset, 0);
}

- (void)layoutCenteredTabsWithActionInRow:(CGRect)row gap:(CGFloat)gap minimumTabWidth:(CGFloat)minimumTabWidth
{
    CGRect slot = [self centeredSlotWithin:row];
    CGRect frame = [self layoutCenteredCapsuleInSlot:slot];
    CGFloat center = CGRectGetMidX(slot);
    CGRect action = CGRectNull;

    // Measuring the constrained capsule again accounts for UIKit's size and
    // the caller's proportional visibleWidth / visibleHeight sizing.
    for (NSUInteger pass = 0; pass < 3 && !CGRectIsNull(frame); pass++) {
        CGFloat size = MAX(44, CGRectGetHeight(frame));
        if (size > CGRectGetHeight(row)) break;
        CGFloat y = MAX(CGRectGetMinY(row), MIN(CGRectGetMidY(frame) - size / 2, CGRectGetMaxY(row) - size));
        CGRect button = CGRectMake(0, y, size, size);
        CGFloat edge = [self rightEdgeForRowBounds:CGRectUnion(frame, button) within:row];
        button.origin.x = edge - size;
        CGFloat maxTabX = CGRectGetMinX(button) - gap;
        if (CGRectGetMaxX(frame) <= maxTabX) {
            action = button;
            break;
        }
        CGFloat halfWidth = maxTabX - center;
        if (2 * halfWidth < minimumTabWidth || pass == 2) break;
        CGRect smaller = CGRectMake(center - halfWidth, CGRectGetMinY(slot), 2 * halfWidth, CGRectGetHeight(slot));
        frame = [self layoutCenteredCapsuleInSlot:smaller];
    }

    if (CGRectIsNull(action)) [self layoutCenteredCapsuleInSlot:slot];
    [self placeActionButton:action];
}

- (void)layoutBarAndAction
{
    const CGFloat gap = 8;
    const CGFloat minimumActionSize = 44;
    CGRect row = [self actionLayoutBounds];
    CGFloat minimumTabWidth = MAX(1, _tabBar.items.count) * 44;
    // Use symmetric safe-area margins for the paired layout.
    CGFloat symmetricMargin = MAX(CGRectGetMinX(row) - CGRectGetMinX(self.bounds),
        CGRectGetMaxX(self.bounds) - CGRectGetMaxX(row));
    CGRect pairedRow = CGRectInset(self.bounds, symmetricMargin, 0);
    if (_edgeActions) pairedRow = [self centeredSlotWithin:pairedRow];
    BOOL paired = _leftActionButton != nil &&
        CGRectGetWidth(pairedRow) >= minimumTabWidth + 2 * (minimumActionSize + gap);
    _leftActionButton.hidden = YES;
    if (_centeredTabs && !paired) {
        [self layoutCenteredTabsWithActionInRow:row gap:gap minimumTabWidth:minimumTabWidth];
        return;
    }
    if (paired) row = pairedRow;
    NSInteger actionCount = paired ? 2 : 1;
    CGFloat maximumActionSize = MIN(CGRectGetHeight(row), (CGRectGetWidth(row) - minimumTabWidth) / actionCount - gap);
    if (maximumActionSize < minimumActionSize) {
        [self placeActionButton:CGRectNull];
        [self layoutNativeBarInRect:self.bounds limitWidth:NO];
        return;
    }

    BOOL rtl = !_rightAlignedRow && !paired &&
        self.effectiveUserInterfaceLayoutDirection == UIUserInterfaceLayoutDirectionRightToLeft;
    CGFloat size = MIN(maximumActionSize, MAX(minimumActionSize, CGRectGetWidth(_actionButton.bounds)));
    CGRect barFrame = [self measureBarInRow:row actionSize:&size maximumSize:maximumActionSize
        gap:gap left:paired || rtl right:!rtl];
    if (CGRectIsNull(barFrame)) {
        [self placeActionButton:CGRectNull];
        return;
    }

    CGFloat edgeInset = 0;
    if (paired && _edgeActions) {
        CGFloat maximumInset = (CGRectGetWidth(row) - minimumTabWidth) / 2 - minimumActionSize - gap;
        CGFloat desiredInset = MIN(MAX(0, maximumInset), [self edgeActionInsetForBar:barFrame within:row]);
        CGFloat availableInset = (CGRectGetWidth(row) - CGRectGetWidth(barFrame)) / 2 - size - gap;
        if (desiredInset > MAX(0, availableInset)) {
            CGRect insetRow = CGRectInset(row, desiredInset, 0);
            CGFloat maximum = MIN(maximumActionSize, (CGRectGetWidth(insetRow) - minimumTabWidth) / 2 - gap);
            size = MIN(size, maximum);
            barFrame = [self measureBarInRow:insetRow actionSize:&size maximumSize:maximum gap:gap left:YES right:YES];
            if (CGRectIsNull(barFrame)) {
                [self placeActionButton:CGRectNull];
                return;
            }
            availableInset = (CGRectGetWidth(row) - CGRectGetWidth(barFrame)) / 2 - size - gap;
        }
        edgeInset = MIN(MAX(0, availableInset), [self edgeActionInsetForBar:barFrame within:row]);
    }

    CGFloat y = MAX(CGRectGetMinY(row), MIN(CGRectGetMidY(barFrame) - size / 2, CGRectGetMaxY(row) - size));
    CGFloat offset = 0;
    if (paired) {
        offset = CGRectGetMidX(row) - CGRectGetMidX(barFrame);
    } else if (_rightAlignedRow) {
        CGRect button = CGRectMake(CGRectGetMaxX(barFrame) + gap, y, size, size);
        CGFloat edge = [self rightEdgeForRowBounds:CGRectUnion(barFrame, button) within:row];
        CGFloat deficit = CGRectGetWidth(barFrame) + gap + size - (edge - CGRectGetMinX(row));
        if (deficit > 0) {
            CGRect narrowerRow = row;
            narrowerRow.size.width = MAX(minimumTabWidth + gap + minimumActionSize, CGRectGetWidth(row) - deficit);
            CGFloat maximum = MIN(maximumActionSize, CGRectGetWidth(narrowerRow) - minimumTabWidth - gap);
            size = MIN(maximum, size);
            barFrame = [self measureBarInRow:narrowerRow actionSize:&size maximumSize:maximum gap:gap left:NO right:YES];
            if (CGRectIsNull(barFrame)) {
                [self placeActionButton:CGRectNull];
                return;
            }
            y = MAX(CGRectGetMinY(row), MIN(CGRectGetMidY(barFrame) - size / 2, CGRectGetMaxY(row) - size));
            button = CGRectMake(CGRectGetMaxX(barFrame) + gap, y, size, size);
            edge = [self rightEdgeForRowBounds:CGRectUnion(barFrame, button) within:row];
        }
        offset = MAX(CGRectGetMinX(row) - CGRectGetMinX(barFrame), edge - CGRectGetMaxX(button));
    }
    if (offset != 0) {
        _tabBar.center = CGPointMake(_tabBar.center.x + offset, _tabBar.center.y);
        barFrame = CGRectOffset(barFrame, offset, 0);
    }
    CGFloat x = rtl ? CGRectGetMinX(barFrame) - gap - size : CGRectGetMaxX(barFrame) + gap;
    if (paired) {
        CGFloat leftX = CGRectGetMinX(barFrame) - gap - size;
        if (_edgeActions) {
            leftX = CGRectGetMinX(row) + edgeInset;
            x = CGRectGetMaxX(row) - edgeInset - size;
        }
        _leftActionButton.frame = CGRectMake(leftX, y, size, size);
        _leftActionButton.hidden = NO;
    }
    [self placeActionButton:CGRectMake(x, y, size, size)];
}

- (void)setRowAlignment_:(id)value
{
    NSString *alignment = [TiUtils stringValue:value];
    _rightAlignedRow = [alignment isEqualToString:@"right"];
    _edgeActions = [alignment isEqualToString:@"edgeActions"];
    _centeredTabs = _edgeActions || [alignment isEqualToString:@"centeredTabs"];
    [self setNeedsLayout];
}

- (void)setActionButtonRightPadding_:(id)value
{
    CGFloat padding = [TiUtils floatValue:value def:NAN];
    _actionButtonRightPadding = isfinite(padding) && padding >= 0 ? padding : NAN;
    [self setNeedsLayout];
}

/** Records the button's slot in this view, even while the button itself is lifted. */
- (void)placeActionButton:(CGRect)frame
{
    _actionHidden = CGRectIsNull(frame);
    if (!_actionHidden) _actionFrame = frame;
    _actionButton.hidden = _actionHidden;
    if (_actionHidden) return;
    if (_liftedHost == nil) {
        _actionButton.frame = frame;
    } else {
        _liftedHost.frame = [self convertRect:frame toView:_liftedHost.superview];
        _actionButton.frame = _liftedHost.bounds;
    }
}

- (void)setVisibleWidth_:(id)value
{
    CGFloat width = [TiUtils floatValue:value def:0];
    _visibleWidth = isfinite(width) && width > 0 ? width : 0;
    [self setNeedsLayout];
}

- (void)setVisibleHeight_:(id)value
{
    CGFloat height = [TiUtils floatValue:value def:0];
    _visibleHeight = isfinite(height) && height > 0 ? height : 0;
    [self setNeedsLayout];
}

- (id)accessibilityElement
{
    return _actionButton == nil ? _tabBar : [super accessibilityElement];
}

#pragma mark - Action Button

- (UIView *)anchoredPresentationSubviewForIdentifier:(NSString *)identifier
{
    if ([identifier isEqualToString:@"leftActionButton"]) return _leftActionButton;
    return [identifier isEqualToString:@"actionButton"] ? _actionButton : nil;
}

- (void)setLeftActionButton_:(id)value
{
    _leftActionDefinition = [value isKindOfClass:NSDictionary.class] ? [value copy] : nil;
    if (_leftActionDefinition == nil) {
        [_leftActionButton removeFromSuperview];
        _leftActionButton = nil;
        _leftActionLongPress = nil;
    } else {
        if (_leftActionButton == nil) {
            _leftActionButton = [self addActionButton];
            _leftActionButton.hidden = YES;
            [self updateActionLongPress];
        }
        [self configureActionButton:_leftActionButton definition:_leftActionDefinition];
    }
    [self setNeedsLayout];
}

- (void)setActionButton_:(id)value
{
    _actionDefinition = [value isKindOfClass:NSDictionary.class] ? [value copy] : nil;
    if (_actionDefinition == nil) [self returnActionButton];
    [self refreshActionButton];
    [self setNeedsLayout];
}

- (void)refreshActionButton
{
    if (_actionDefinition == nil) {
        [_actionButton removeFromSuperview];
        _actionButton = nil;
        _actionLongPress = nil;
        return;
    }
    if (_actionButton == nil) {
        _actionButton = [self addActionButton];
        [self updateActionLongPress];
    }
    [self configureActionButton:_actionButton definition:_liftedDefinition ?: _actionDefinition];
}

- (UIButton *)addActionButton
{
    UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
    [button addTarget:self action:@selector(actionPressed:) forControlEvents:UIControlEventPrimaryActionTriggered];
    [self addSubview:button];
    return button;
}

- (void)configureActionButton:(UIButton *)button definition:(NSDictionary *)definition
{
    UIColor *backgroundTint = [TiUtils colorValue:definition[@"tintColor"]].color;
    UIColor *symbolTint = [TiUtils colorValue:definition[@"systemImageTintColor"]].color;
    // Glass above an overlay otherwise picks up the app's tint.
    if (symbolTint == nil && button == _actionButton && _liftedDefinition != nil) symbolTint = UIColor.labelColor;
    UIButtonConfiguration *configuration;
    if (@available(iOS 26.0, *)) {
        configuration = backgroundTint == nil
            ? [UIButtonConfiguration glassButtonConfiguration]
            : [UIButtonConfiguration prominentGlassButtonConfiguration];
    } else {
        configuration = backgroundTint == nil
            ? [UIButtonConfiguration grayButtonConfiguration]
            : [UIButtonConfiguration filledButtonConfiguration];
    }
    configuration.cornerStyle = UIButtonConfigurationCornerStyleCapsule;
    if (backgroundTint != nil) configuration.baseBackgroundColor = backgroundTint;
    configuration.preferredSymbolConfigurationForImage = [self symbolConfiguration:definition[@"systemImage"]
        defaultSize:23 defaultWeight:UIImageSymbolWeightMedium];
    BOOL usesCustomImage = NO;
    UIImage *image = [self imageForDefinition:definition imageKey:@"image" systemImageKey:@"systemImage"
        renderingMode:[self renderingModeForDefinition:definition] usesCustomImage:&usesCustomImage] ?: [UIImage systemImageNamed:@"plus"];
    configuration.baseForegroundColor = UIColor.labelColor;
    // Standard glass can override the foreground color of template icons.
    if (!usesCustomImage && symbolTint != nil) {
        image = [image imageWithTintColor:symbolTint renderingMode:UIImageRenderingModeAlwaysOriginal];
    }
    configuration.image = image;
    button.configuration = configuration;
    button.enabled = [TiUtils boolValue:definition[@"enabled"] def:YES];
    button.accessibilityLabel = [TiUtils stringValue:@"accessibilityLabel" properties:definition def:NSLocalizedString(@"Actions", nil)];
}

- (void)fireActionEvent:(NSString *)event button:(UIView *)button
{
    BOOL left = button == _leftActionButton;
    NSDictionary *definition = left ? _leftActionDefinition : _actionDefinition;
    NSString *fallback = left ? @"leftAction" : @"action";
    NSString *identifier = [TiUtils stringValue:@"id" properties:definition def:fallback];
    [self.proxy fireEvent:event withObject:@{ @"id": identifier ?: fallback }];
}

- (void)actionPressed:(UIButton *)button
{
    [self fireActionEvent:@"action" button:button];
}

/** Installs the recognizer only while JavaScript is listening, so taps keep their timing. */
- (void)updateActionLongPress
{
    BOOL listening = [self.proxy _hasListeners:@"actionlongpress"];
    _actionLongPress = [self longPress:_actionLongPress forButton:_actionButton listening:listening];
    _leftActionLongPress = [self longPress:_leftActionLongPress forButton:_leftActionButton listening:listening];
    _actionLongPress.enabled = _liftedHost == nil;
}

- (UILongPressGestureRecognizer *)longPress:(UILongPressGestureRecognizer *)recognizer
    forButton:(UIButton *)button listening:(BOOL)listening
{
    if (button == nil) return nil;
    if (listening && recognizer == nil) {
        recognizer = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(actionLongPressed:)];
        [button addGestureRecognizer:recognizer];
    } else if (!listening && recognizer != nil) {
        [button removeGestureRecognizer:recognizer];
        return nil;
    }
    return recognizer;
}

- (void)actionLongPressed:(UILongPressGestureRecognizer *)recognizer
{
    if (recognizer.state != UIGestureRecognizerStateBegan) return;
    [self fireActionEvent:@"actionlongpress" button:recognizer.view];
}

#pragma mark - Lifted Action Button

- (BOOL)presentActionButtonOverView:(UIView *)view options:(NSDictionary *)options animated:(BOOL)animated
{
    // Join the overlay itself, so the button outlives changes to its content.
    UIView *overlay = view.superview;
    if (_actionButton == nil || _actionHidden || overlay == nil || view.window == nil || view.window != self.window) return NO;
    _liftID++;
    if (_liftedHost.superview != overlay) {
        [_liftedHost removeFromSuperview];
        _liftedHost = [[TiTabbarLiftedActionHost alloc] initWithFrame:[self convertRect:_actionFrame toView:overlay]];
        __weak TiTabbarView *weakSelf = self;
        _liftedHost.overlayRemoved = ^{ [weakSelf returnActionButton]; };
        [overlay addSubview:_liftedHost];
        [_liftedHost addSubview:_actionButton];
        _actionButton.frame = _liftedHost.bounds;
    }
    NSMutableDictionary *definition = [_actionDefinition mutableCopy];
    [definition removeObjectForKey:@"image"];
    definition[@"systemImage"] = options[@"systemImage"] ?: @"xmark";
    [definition removeObjectForKey:@"systemImageTintColor"];
    if (options[@"systemImageTintColor"] != nil) definition[@"systemImageTintColor"] = options[@"systemImageTintColor"];
    definition[@"accessibilityLabel"] = options[@"accessibilityLabel"] ?: NSLocalizedString(@"Close", nil);
    _liftedDefinition = definition;
    [self updateActionLongPress];
    [self exchangeActionImageAnimated:animated clockwise:YES];
    return YES;
}

- (void)restoreActionButtonAnimated:(BOOL)animated
{
    if (_liftedHost == nil) return;
    NSUInteger liftID = ++_liftID;
    _liftedDefinition = nil;
    [self exchangeActionImageAnimated:animated clockwise:NO];
    if (!animated) {
        [self returnActionButton];
        return;
    }
    // Stay above the overlay until its own exit is over. Removal returns it sooner.
    __weak TiTabbarView *weakSelf = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.6 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        TiTabbarView *strongSelf = weakSelf;
        if (strongSelf != nil && strongSelf->_liftID == liftID) [strongSelf returnActionButton];
    });
}

- (void)returnActionButton
{
    if (_liftedHost == nil) return;
    _liftID++;
    TiTabbarLiftedActionHost *host = _liftedHost;
    _liftedHost = nil;
    host.overlayRemoved = nil;
    BOOL presented = _liftedDefinition != nil;
    _liftedDefinition = nil;
    if (_actionButton != nil) {
        [self addSubview:_actionButton];
        _actionButton.frame = _actionFrame;
        if (presented) [self refreshActionButton];
        [self updateActionLongPress];
    }
    [host removeFromSuperview];
}

/** Swaps the image inside the same glass button: the old one shrinks as the new one grows. */
- (void)exchangeActionImageAnimated:(BOOL)animated clockwise:(BOOL)clockwise
{
    UIImageView *current = _actionButton.imageView;
    UIImageView *outgoing = nil;
    if (animated && current.image != nil && _actionButton.window != nil) {
        outgoing = [[UIImageView alloc] initWithImage:current.image];
        outgoing.preferredSymbolConfiguration = current.preferredSymbolConfiguration;
        outgoing.tintColor = current.tintColor;
        outgoing.contentMode = current.contentMode;
        outgoing.frame = [current convertRect:current.bounds toView:_actionButton];
    }
    [self refreshActionButton];
    if (outgoing == nil) return;
    [_actionButton layoutIfNeeded];
    [_actionButton addSubview:outgoing];

    BOOL reduceMotion = UIAccessibilityIsReduceMotionEnabled();
    CGFloat angle = clockwise ? M_PI_4 : -M_PI_4;
    [UIView animateWithDuration:0.18 delay:0 options:UIViewAnimationOptionCurveEaseIn animations:^{
        outgoing.alpha = 0;
        if (!reduceMotion) outgoing.transform = CGAffineTransformRotate(CGAffineTransformMakeScale(0.4, 0.4), angle);
    } completion:^(BOOL finished) {
        [outgoing removeFromSuperview];
    }];

    // The button lays out its own image view, so animate presentation layers only.
    CALayer *incoming = _actionButton.imageView.layer;
    CABasicAnimation *fade = [CABasicAnimation animationWithKeyPath:@"opacity"];
    fade.fromValue = @0;
    fade.toValue = @1;
    fade.duration = 0.2;
    [incoming addAnimation:fade forKey:@"ti.tabbar.image.fade"];
    if (reduceMotion) return;
    CASpringAnimation *scale = [[CASpringAnimation alloc] initWithPerceptualDuration:0.38 bounce:0.25];
    scale.keyPath = @"transform.scale";
    scale.fromValue = @0.4;
    scale.toValue = @1;
    scale.duration = scale.settlingDuration;
    [incoming addAnimation:scale forKey:@"ti.tabbar.image.scale"];
    CASpringAnimation *turn = [[CASpringAnimation alloc] initWithPerceptualDuration:0.38 bounce:0.25];
    turn.keyPath = @"transform.rotation.z";
    turn.fromValue = @(-angle);
    turn.toValue = @0;
    turn.duration = turn.settlingDuration;
    [incoming addAnimation:turn forKey:@"ti.tabbar.image.turn"];
}

#pragma mark - Metrics

- (CGSize)tabBarFittingSize
{
    CGFloat width = CGRectGetWidth(_tabBar.bounds);

    if (width <= 0) {
        width = CGRectGetWidth(self.bounds);
    }

    CGSize size = [_tabBar sizeThatFits:CGSizeMake(width, CGFLOAT_MAX)];
    CGFloat scale = hypot(_tabBar.transform.a, _tabBar.transform.c);
    return CGSizeMake(size.width * scale, size.height * scale);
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

- (CGRect)actionButtonFrame
{
    if (_actionButton == nil || _actionHidden || CGRectIsEmpty(_actionFrame)) return CGRectNull;
    return _actionFrame;
}

- (CGRect)leftActionButtonFrame
{
    if (_leftActionButton == nil || _leftActionButton.hidden || CGRectIsEmpty(_leftActionButton.frame)) return CGRectNull;
    return _leftActionButton.frame;
}

- (CGRect)visibleRowFrame
{
    return CGRectUnion([self tabBarInteractiveFrame], CGRectUnion([self actionButtonFrame], [self leftActionButtonFrame]));
}

- (CGFloat)occupiedBottomHeight
{
    if (self.window == nil || self.hidden) return 0;
    CGRect row = [self visibleRowFrame];
    if (CGRectIsNull(row) || CGRectIsEmpty(row)) return 0;
    return MAX(0, CGRectGetMaxY(self.bounds) - CGRectGetMinY(row));
}

- (void)scheduleMetricsChange
{
    if (_metricsQueued || self.window == nil || ![self.proxy _hasListeners:@"metricschange"]) return;
    _metricsQueued = YES;
    __weak TiTabbarView *weakSelf = self;
    dispatch_async(dispatch_get_main_queue(), ^{
        TiTabbarView *view = weakSelf;
        if (view == nil) return;
        view->_metricsQueued = NO;
        if (view.window == nil) return;
        NSDictionary *metrics = @{
            @"tabBarHeight": @([view tabBarHeight]),
            @"tabBarBottomSpacing": @([view tabBarBottomSpacing]),
            @"safeAreaBottom": @([view safeAreaBottom]),
            @"occupiedBottomHeight": @([view occupiedBottomHeight])
        };
        if ([view->_lastMetrics isEqualToDictionary:metrics]) return;
        view->_lastMetrics = metrics;
        [view.proxy fireEvent:@"metricschange" withObject:metrics];
    });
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
    if (_visibilityAnimating || ![super pointInside:point withEvent:event]) {
        return NO;
    }

    CGRect interactiveFrame = [self tabBarInteractiveFrame];

    if (CGRectContainsPoint(interactiveFrame, point)) return YES;
    CGRect actionFrame = [self actionButtonFrame];
    CGRect leftFrame = [self leftActionButtonFrame];
    if (_actionButton.enabled && !CGRectIsNull(actionFrame) &&
        [[UIBezierPath bezierPathWithOvalInRect:actionFrame] containsPoint:point]) return YES;
    if (_leftActionButton.enabled && !CGRectIsNull(leftFrame) &&
        [[UIBezierPath bezierPathWithOvalInRect:leftFrame] containsPoint:point]) return YES;
    return CGRectIsNull(actionFrame) && CGRectIsNull(leftFrame) &&
        (CGRectIsNull(interactiveFrame) || CGRectIsEmpty(interactiveFrame));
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

- (UIImageSymbolConfiguration *)symbolConfiguration:(id)value
                                         defaultSize:(CGFloat)size
                                       defaultWeight:(UIImageSymbolWeight)weight
{
    if ([value isKindOfClass:NSDictionary.class]) {
        NSDictionary *symbol = value;
        CGFloat requestedSize = [TiUtils floatValue:symbol[@"size"] def:0];
        if (isfinite(requestedSize) && requestedSize > 0) size = requestedSize;
        NSString *name = [[TiUtils stringValue:symbol[@"weight"]] lowercaseString];
        NSDictionary<NSString *, NSNumber *> *weights = @{
            @"ultralight": @(UIImageSymbolWeightUltraLight), @"thin": @(UIImageSymbolWeightThin),
            @"light": @(UIImageSymbolWeightLight), @"regular": @(UIImageSymbolWeightRegular),
            @"medium": @(UIImageSymbolWeightMedium), @"semibold": @(UIImageSymbolWeightSemibold),
            @"bold": @(UIImageSymbolWeightBold), @"heavy": @(UIImageSymbolWeightHeavy),
            @"black": @(UIImageSymbolWeightBlack)
        };
        NSNumber *requestedWeight = name != nil ? weights[name] : nil;
        if (requestedWeight != nil) weight = requestedWeight.integerValue;
    }
    if (size > 0) {
        return weight == UIImageSymbolWeightUnspecified
            ? [UIImageSymbolConfiguration configurationWithPointSize:size]
            : [UIImageSymbolConfiguration configurationWithPointSize:size weight:weight];
    }
    return weight == UIImageSymbolWeightUnspecified ? nil
        : [UIImageSymbolConfiguration configurationWithWeight:weight];
}

- (UIImage *)imageForDefinition:(NSDictionary *)definition
                       imageKey:(NSString *)imageKey
                 systemImageKey:(NSString *)systemImageKey
                  renderingMode:(UIImageRenderingMode)renderingMode
                 usesCustomImage:(BOOL *)usesCustomImage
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
        id symbol = definition[systemImageKey];
        NSString *systemImageName = [TiUtils stringValue:[symbol isKindOfClass:NSDictionary.class] ? symbol[@"name"] : symbol];
        if (systemImageName != nil && systemImageName.length > 0) {
            UIImageSymbolConfiguration *configuration =
                [self symbolConfiguration:symbol defaultSize:0 defaultWeight:UIImageSymbolWeightUnspecified];
            image = [UIImage systemImageNamed:systemImageName withConfiguration:configuration];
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

    if (usesCustomImage != NULL) *usesCustomImage = isCustomImage;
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
                       renderingMode:renderingMode
                      usesCustomImage:NULL];

        UIImage *selectedImage =
            [self imageForDefinition:definition
                            imageKey:@"selectedImage"
                      systemImageKey:@"selectedSystemImage"
                       renderingMode:renderingMode
                      usesCustomImage:NULL];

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
    if (_actionButton != nil) [self setNeedsLayout];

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

    _pendingSelectedIndex = index;
    _hasExplicitSelectedIndex = YES;
    [self applySelectedIndex:index];

    if (![self.proxy _hasListeners:@"select"]) {
        return;
    }

    NSDictionary *definition = [self definitionAtIndex:item.tag];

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
