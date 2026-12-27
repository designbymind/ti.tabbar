# TiTabBar Module

`ti.tabbar` provides a standalone UIKit tab bar with optional native action
buttons. The app handles navigation in response to tab selections.

Install the iOS module ZIP from the [release page](https://github.com/designbymind/ti.tabbar/releases/tag/iOS-v1.4.6),
then add the module to your app's `tiapp.xml`.

```xml
<module platform="iphone" version="1.4.6">ti.tabbar</module>
```

Load it with `require('ti.tabbar').createView(options)`.

## Reference

### Optional action layouts (1.4.0)

- `leftActionButton` accepts the same dictionary as `actionButton` and
  requires the original button. It centers the tab capsule between two
  matching buttons when space allows. Use distinct IDs to route `action`
  and `actionlongpress`. Set it to `null` to remove it.
- In 1.4.6, `rowAlignment: 'edgeActions'` pins the two buttons to the
  physical left and right while keeping the tab capsule centered. The
  buttons use equal margins based on the measured bottom gap, subject
  to available space and safe areas.
- `rowAlignment: 'right'` aligns a single-button row to the physical right
  using its measured bottom gap, subject to safe areas and available space.
  Set `rowAlignment: 'default'` to restore standard placement.
- In 1.4.5, `rowAlignment: 'centeredTabs'` centers the tab capsule on the window
  and anchors the single action button independently to the right.
  `actionButtonRightPadding` overrides the automatic right gap in either
  single-button alignment. Specify a nonnegative number of points or pass
  `null` for automatic spacing. The centered layout omits the button if
  available space cannot fit it alongside the tabs.
- `leftActionButtonFrame` reports the optional button's rectangle in the
  wrapper after layout. Use `sourceSubview: 'leftActionButton'` to anchor
  Ti.AnchoredPresentation to that button.

```js
var bar = require('ti.tabbar').createView({
    left: 0, right: 0, bottom: 0, top: 0,
    rowAlignment: 'centeredTabs',
    items: [
        { id: 'people', title: 'People', systemImage: 'person.2' },
        { id: 'places', title: 'Places', systemImage: 'storefront' }
    ],
    actionButton: { id: 'profile', systemImage: 'person.crop.circle', accessibilityLabel: 'Profile' }
});

bar.actionButtonRightPadding = 24; // Set to null for automatic spacing.
```

The included `example/app.js` compares the action layouts and padding options.

### Visible capsule sizing (1.1.0)

`visibleTabBarFrame` is a read-only `{ x, y, width, height }` rectangle in the
Titanium view's coordinates, measured after native layout. It is `null` before
attachment or when UIKit has not produced a visible frame. Read it after
`postlayout`; it describes the capsule, not the wrapper or individual items.

`visibleWidth` optionally requests the visible capsule width in points. The
module uniformly scales the complete native control to the requested width and
centers the capsule within its Titanium view. Height, icons, labels, and touch
targets scale proportionally. Give the Titanium view at least this width.

`visibleHeight` optionally requests the visible capsule height in points. UIKit
has no separate capsule-height setter: this option uniformly scales the entire
native bar, including icons, labels, spacing, and touch targets. Use this instead
of `visibleWidth` to size by height. If both are positive, `visibleWidth` takes
precedence so the control is never stretched. Smaller values reduce touch
targets. Neither option sets the wrapper height. Allow the measured
`tabBarHeight + tabBarBottomSpacing` points for the wrapper.

Both sizing properties accept positive numbers; zero, negative, nonfinite, or
unset values disable that sizing request. With both unset, default behavior remains
unchanged. Measurements reflect actual UIKit layout; do not assume a requested
size before a valid frame is available.

```javascript
var tabs = require('ti.tabbar').createView({
    width: 200,
    height: Ti.UI.FILL,
    bottom: 0,
    visibleWidth: 200,
    // To size by height instead, omit visibleWidth and set visibleHeight.
    items: [
        { id: 'people', title: 'People', systemImage: 'person.fill' },
        { id: 'places', title: 'Places', systemImage: 'storefront.fill' }
    ],
    selectedIndex: 0
});
tabs.addEventListener('postlayout', function () {
    Ti.API.info(tabs.visibleTabBarFrame);
});
```

Alloy uses the same properties:

```xml
<View module="ti.tabbar" width="200" visibleWidth="200" bottom="0" />
```

### Native bar with Action button (1.2.1)

The optional `actionButton` dictionary adds a separate button beside the
standalone UITabBar. It takes `id`, `systemImage`, `image`,
`systemImageTintColor`, `tintColor`, `accessibilityLabel`, and `enabled`.
Starting in 1.2.3, `tintColor` colors the button background and uses prominent Liquid Glass on
iOS 26 and later. `systemImageTintColor` colors the SF Symbol or fallback
plus. Custom images retain their existing rendering behavior. Omit both
colors to use the system background and adaptive label color.
Tap emits `action` with the action's
`id` and preserves selection. Set the dictionary to `null` to remove it.
Use a symbol name or `{ name, size, weight }` for `systemImage` on a
tab or action button, or `selectedSystemImage` on a tab. Size is in points.
Weight accepts `ultralight`, `thin`, `light`, `regular`, `medium`,
`semibold`, `bold`, `heavy`, and `black`. The action symbol defaults to
23 points and medium weight. Tabs use UIKit defaults for omitted settings.

To anchor a Ti.AnchoredPresentation 1.2.2+ popover to the actual button,
call `popover.show({ sourceView: tabBar, sourceSubview: 'actionButton' })`.
Read `actionButtonFrame` for an anchor in wrapper coordinates. It is
`null` when the button is absent or the available width is insufficient.

`occupiedBottomHeight` reports the visible row's bottom obstruction for a
bottom-docked wrapper and is zero after `hide()`. Listen to `metricschange` or
`postlayout` when applying it to the host layout. The existing height,
spacing, window safe-area, and capsule frame getters remain available.

### Lifted Action button (1.3.0)

Keep the Action button above an overlay that covers the bar, and show a close
symbol in it until the overlay closes:

```js
tabBar.presentActionButton({
  overlayView: overlay,
  systemImage: { name: 'xmark', size: 20, weight: 'semibold' },
  accessibilityLabel: 'Close'
});

tabBar.restoreActionButton();
```

`presentActionButton` returns `false` when the button can't be lifted. Both
methods accept `animated: false`. `systemImageTintColor` is optional. The button
stays at the same screen position and still emits `action` when tapped.
`actionButtonFrame` and `occupiedBottomHeight` do not change while it is lifted,
and changes to `actionButton` appear once it is restored. The button restores
itself if the overlay is removed.

`actionlongpress` fires when the Action button is held. It does not also emit
`action`. The gesture is added only while there is a listener, and is off while
the button is lifted.

### Animated visibility

Call `show({ animated: true })` or `hide({ animated: true })` to animate the
whole row across the bottom edge of the window at its configured opacity.
Set `fade: true` to add an opacity fade and `duration` to override the
default 250 milliseconds. Calls without options and calls with Reduce
Motion enabled are immediate. Animated hide finishes before Titanium
releases the row's layout space.
