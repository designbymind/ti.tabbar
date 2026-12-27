# Ti.TabBar

`ti.tabbar` is a Titanium iOS native module with a standalone `UITabBar`,
optional Action buttons, and configurable row alignment.

### Action button (1.2.1+)

Set `actionButton` to place a separate native button beside the `UITabBar`.
UIKit lays out the tab items and supplies their selection behavior. The
button uses system glass on iOS 26+ and standard UIKit styling on earlier
supported versions.

```js
const bar = require('ti.tabbar').createView({
    top: 0, bottom: 0, left: 0, right: 0,
    items: [
        { id: 'home', title: 'Home', systemImage: 'house' },
        { id: 'profile', title: 'Profile', systemImage: 'person.crop.circle' }
    ],
    actionButton: {
        id: 'create',
        systemImage: { name: 'plus', size: 24, weight: 'semibold' },
        systemImageTintColor: '#FFFFFF',
        tintColor: '#5856D6',
        accessibilityLabel: 'Create'
    }
})

bar.addEventListener('action', (event) => {
    Ti.API.info(event.id) // 'create', with the selected tab unchanged
})
```

The live `actionButton` dictionary accepts `id`, `systemImage`, `image`,
`systemImageTintColor`, `tintColor`, `accessibilityLabel`, and `enabled`.

In 1.2.4, `systemImage` accepts either a symbol name or
`{ name, size, weight }`. This applies to the action button and tab items,
including each item's `selectedSystemImage`. Use a positive size in points
and a weight of `ultralight`, `thin`, `light`, `regular`, `medium`,
`semibold`, `bold`, `heavy`, or `black`. Omit either option to keep its
default. The action symbol defaults to 23 points and medium weight.

With Ti.AnchoredPresentation 1.2.2 or later, present a custom-content popover
from the native glass button using
`popover.show({ sourceView: tabBar, sourceSubview: 'actionButton' })`.

Starting in 1.2.3:

- `tintColor` colors the button background and uses prominent Liquid Glass on iOS 26 and later.
- `systemImageTintColor` colors the SF Symbol, including the fallback plus.
  A custom `image` takes precedence and keeps its rendering behavior.

Both colors accept Titanium colors. Omit them for the default glass
background and adaptive label color. Reassign the dictionary to change the
button or set it to `null` to remove it and restore the full width to the bar. The
visible size options apply to the tabs and are constrained to the available
width when the Action button is present. If the wrapper is too narrow for
the tabs and a usable button, the native tabs take the full width.

### Optional action layouts (1.4.0)

Set `leftActionButton` alongside `actionButton` to center the tab capsule
between two matching glass buttons. Both buttons use the same measured
diameter and the same gap to the capsule. The left button accepts the
same configuration as the existing button and emits `action` and
`actionlongpress` with its own `id` (default `leftAction`). Set it to
`null` to return to one button. On narrow views the left button is
omitted first.

```js
tabbar.leftActionButton = {
    id: 'search',
    systemImage: 'magnifyingglass',
    accessibilityLabel: 'Search'
}
```

In 1.4.6, set `rowAlignment: 'edgeActions'` with both action buttons to
keep the capsule centered and pin the buttons to the physical left and
right. On a full-width, bottom-docked view, both side margins match the
measured gap under the capsule wherever available width and safe areas
allow.

For a single button, set `rowAlignment: 'right'` to move the capsule and
button together to the physical right. On a full-width, bottom-docked view
the right gap matches the measured gap underneath the row wherever space
and the safe area allow. Set `rowAlignment: 'default'` for standard
placement. The paired layout takes precedence while both buttons fit.

```js
tabbar.leftActionButton = null
tabbar.rowAlignment = 'right'
```

In 1.4.5, set `rowAlignment: 'centeredTabs'` for a single action button with the tab
capsule centered on the window and the button anchored to the physical
right. The default right gap matches the measured bottom gap. Set
`actionButtonRightPadding` to a nonnegative number of points to override it
in either single-button alignment. Set it to `null` to restore automatic
spacing. Layout respects the horizontal safe area and the wrapper bounds.
When room is limited, the capsule is narrowed symmetrically. If the action
cannot fit alongside usable tabs, only the centered capsule is shown.

```js
tabbar.leftActionButton = null
tabbar.rowAlignment = 'centeredTabs'
tabbar.actionButtonRightPadding = 24
```

Use `leftActionButtonFrame` after layout to read the left button's frame in
the wrapper, or use `sourceSubview: 'leftActionButton'` to anchor a popover.
`actionButton` continues to identify the original button for presentation
and overlay lifting.

When updating a 1.2.0 prototype, remove the `mode` property from the view
configuration. The standalone UIKit tab bar now handles all tab selection.

| Read-only property | Meaning |
| --- | --- |
| `tabBarHeight` | Visible capsule height in points, excluding bottom spacing. |
| `tabBarBottomSpacing` | Gap beneath the capsule within the bar's fitting region. |
| `safeAreaBottom` | Bottom safe-area inset of the hosting window. |
| `visibleTabBarFrame` | Capsule rectangle in the Titanium wrapper's coordinates. |
| `actionButtonFrame` | Action rectangle in the same coordinates, or `null` when absent or space is insufficient. |
| `leftActionButtonFrame` | Left action rectangle in the same coordinates, or `null` when absent or space is insufficient. |
| `occupiedBottomHeight` | Distance from the bottom-docked wrapper's bottom to the top of the row, including the action when present. Zero when the wrapper is hidden. |

Read the layout after `postlayout`. The `metricschange` event reports changed
height, spacing, safe area, and obstruction. Use the measured obstruction
from a wrapper that reaches the layout's bottom edge. A safe-area-aware host
should account for the inset it already reserves.

`show()` and `hide()` control the row together and retain selection.
Hit testing accepts the native bar and enabled action button separately so the
gap and transparent wrapper pass touches through. For a
`NavigationWindow`, have the app's navigation host apply the visible window's
`tabBarHidden` policy. Keyboard-aware hosts can reserve the measured resting
height in the composer's parent and let KeyboardControl move the composer
during keyboard transitions. Keep that resting reservation during temporary
keyboard-driven hiding so the composer has a stable return position.

It is intended for apps that need iOS-native tab bar styling and selection
behavior without adopting `UITabBarController`, `Ti.UI.TabGroup`, or a
navigation-controller-driven app structure.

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

## Why This Module Exists

Titanium's built-in tab APIs are useful when the tab bar owns app navigation.
Some apps need the visual language of a native iOS tab bar while keeping layout,
navigation, maps, bottom sheets, drawers, and screen state under JavaScript or
Alloy control.

`ti.tabbar` solves that by wrapping only `UITabBar`.

- It does not create or manage view controllers.
- It does not push, pop, open, or close windows.
- It does not require a `UITabBarController`.
- It behaves like a Titanium view that can be added to any window or layout.
- Selection is reported through a `select` event so the app decides what to do.

This makes it a good fit for interfaces such as a persistent map with a
floating or docked bottom sheet, where the tab bar changes app mode while the
map stays alive behind it. In fact, Apple's "Find My" app for iOS was the main inspiration for the creation of this module.

## Requirements

- iOS only.
- Titanium SDK with native iOS module support.
- Xcode and the iOS SDK required by your Titanium SDK.
- JavaScript, Classic Titanium, or Alloy app code.
- SF Symbols require an iOS version that supports the requested symbol name.

This module is not a replacement for `Ti.UI.TabGroup`. Use `Ti.UI.TabGroup` when
you want Titanium to manage tab-based navigation. Use `ti.tabbar` when the tab
bar is only a control in your own layout.

## Installation

Download the module ZIP from the [iOS v1.4.6 release](https://github.com/designbymind/ti.tabbar/releases/tag/iOS-v1.4.6),
then install it as you would any Titanium iOS module.

Add the module to your app's `tiapp.xml`:

```xml
<modules>
  <module platform="iphone" version="1.4.6">ti.tabbar</module>
</modules>
```

Then rebuild the app:

```sh
ti clean
ti build -p ios
```

Run the [Classic example](example/app.js) to cycle through paired actions,
edge-aligned actions, a right-aligned row, and centered tabs with a right
action. In either single-action alignment, use **Right padding** to cycle
through automatic, 0, 24, and 48 points.

## Building The Module

From a complete Titanium module repository, build the iOS module using the
project's normal Titanium module build workflow.

Common commands:

```sh
ti build -p ios --build-only
```

The build output is typically a versioned module ZIP that can be copied into an
app's `modules/iphone/ti.tabbar/<version>/` directory or installed through your
normal module distribution process.

## Importing The Module

```js
const Tabbar = require('ti.tabbar')
```

## Creating A Tab Bar

```js
const tabbar = Tabbar.createView({
	// NOTE: The 'width' property can be set (but it should be left to the OS to determine automatically)
	// IMPORTANT: Do not set 'height' property (automatically determined by the OS)
	selectedIndex: 0,
	items: [
		{
			id: 'map',
			title: 'Map',
			systemImage: 'map',
			selectedSystemImage: 'map.fill'
		},
		{
			id: 'events',
			title: 'Events',
			systemImage: 'calendar',
			selectedSystemImage: 'calendar.badge.plus'
		},
		{
			id: 'profile',
			title: 'Profile',
			systemImage: 'person.crop.circle',
			selectedSystemImage: 'person.crop.circle.fill'
		}
	]
})

tabbar.addEventListener('select', (event) => {
	Ti.API.info(`selected ${event.id} at index ${event.index}`)
})

win.add(tabbar)
```

## Core Concepts

### Standalone Architecture

The native implementation creates a `UITabBar` inside a Titanium view. The
module sets itself as the `UITabBarDelegate`, mirrors selection into the
Titanium `selectedIndex` property, and fires a Titanium `select` event.

Because there is no `UITabBarController`, selection does not automatically
change windows or controllers.

```js
tabbar.addEventListener('select', (event) => {
	switch (event.id) {
		case 'map':
			showMapMode()
			break
		case 'events':
			showEventsSheet()
			break
		case 'profile':
			showProfilePanel()
			break
	}
})
```

### `items`

The `items` property is an array of tab item definitions. Each definition maps
to one native `UITabBarItem`.

```js
tabbar.items = [
	{id: 'home', title: 'Home', systemImage: 'house'},
	{id: 'search', title: 'Search', systemImage: 'magnifyingglass'}
]
```

When `items` is set:

- Existing native tab bar items are replaced.
- Invalid entries that are not objects are skipped.
- If `selectedIndex` was already provided and is valid, it is applied.
- Otherwise the first item, index `0`, is selected.
- If the array is empty, no item is selected.

### `selectedIndex`

`selectedIndex` is the zero-based selected tab index.

```js
tabbar.selectedIndex = 2
```

Notes:

- Valid values are `0` through `items.length - 1`.
- Out-of-range values are ignored.
- If set before `items`, the value is remembered and applied after items are
  created if it is valid.
- Programmatic selection updates the native selected item and the Titanium
  property.
- Programmatic selection does not fire the `select` event; the event is fired
  when the user taps a tab.

## Select Event

The module fires `select` when the user selects a tab.

```js
tabbar.addEventListener('select', (event) => {
	Ti.API.info({
		id: event.id,
		title: event.title,
		index: event.index,
		previousIndex: event.previousIndex
	})
})
```

Event fields:

| Field           | Type               | Description                                                              |
| --------------- | ------------------ | ------------------------------------------------------------------------ |
| `index`         | `Number`           | Zero-based index of the selected tab.                                    |
| `previousIndex` | `Number` or `null` | Previously selected index, or `null` if there was no previous selection. |
| `id`            | `String`           | The selected item `id`, when provided.                                   |
| `title`         | `String`           | The selected item `title`, when provided.                                |

## Item Properties

Each object in `items` can use the following properties.

| Property                  | Type                                             | Default                                    | Description                                                                             |
| ------------------------- | ------------------------------------------------ | ------------------------------------------ | --------------------------------------------------------------------------------------- |
| `id`                      | `String`                                         | none                                       | App-defined stable identifier returned in `select` events.                              |
| `title`                   | `String`                                         | `null`                                     | Text label shown below the icon. Omit for icon-only tabs.                               |
| `image`                   | `String` / `Ti.Filesystem.File` / resource value | none                                       | Custom unselected image. Takes precedence over `systemImage`.                           |
| `selectedImage`           | `String` / `Ti.Filesystem.File` / resource value | none                                       | Custom selected image. Takes precedence over `selectedSystemImage`.                     |
| `systemImage`             | `String` / `Object`                              | none                                       | SF Symbol name or configuration for the unselected image.                               |
| `selectedSystemImage`     | `String`                                         | none                                       | SF Symbol name for the selected image.                                                  |
| `renderingMode`           | `String`                                         | `automatic`                                | `automatic`, `template`, or `original`. Applied to both selected and unselected images. |
| `iconSize`                | `Number`                                         | `28`                                       | Maximum point size for custom images. Custom images larger than this are scaled down.   |
| `circular`                | `Boolean`                                        | `false`                                    | Masks custom images into a circle while preserving transparency.                        |
| `imageInsets`             | `Object`                                         | `{ top: 0, left: 0, bottom: 0, right: 0 }` | Native `UITabBarItem.imageInsets`.                                                      |
| `titlePositionAdjustment` | `Object`                                         | `{ horizontal: 0, vertical: 0 }`           | Native `UITabBarItem.titlePositionAdjustment`.                                          |
| `enabled`                 | `Boolean`                                        | native default                             | Enables or disables the tab item.                                                       |
| `badge`                   | `String` / `Number`                              | none                                       | Badge value shown on the tab item.                                                      |

## Image Behavior

### Precedence

For the unselected image:

1. `image`
2. `systemImage`
3. no image

For the selected image:

1. `selectedImage`
2. `selectedSystemImage`
3. no selected image

If a custom image value is provided but cannot be resolved or loaded, the module
logs a warning and falls back to the matching SF Symbol property when present.

### Custom PNG And WebP Images

Custom image values are resolved through Titanium's image loading system. This
means local app resources and file URLs can be used in the same style as other
Titanium image properties.

PNG is the safest format for tab bar assets. WebP may work when the active
Titanium/iOS image pipeline can decode it. If a WebP cannot be decoded, the
module logs a warning and falls back to `systemImage` or `selectedSystemImage`
when provided.

```js
{
  id: 'photos',
  title: 'Photos',
  image: '/images/photos.png',
  selectedImage: '/images/photos-selected.png'
}
```

### Retina Rendering

Custom images are resized with `UIGraphicsImageRenderer` using the device screen
scale from `UIScreen.mainScreen.scale`. This keeps generated tab icons sharp on
Retina displays.

Only custom images are resized by `iconSize`. SF Symbols are left to UIKit.

### Rendering Mode

`renderingMode` controls how iOS renders the item image.

| Value       | Native mode                          | Use case                                                                     |
| ----------- | ------------------------------------ | ---------------------------------------------------------------------------- |
| `automatic` | `UIImageRenderingModeAutomatic`      | Let UIKit choose.                                                            |
| `template`  | `UIImageRenderingModeAlwaysTemplate` | Let the tab bar tint the icon. Best for monochrome glyphs.                   |
| `original`  | `UIImageRenderingModeAlwaysOriginal` | Preserve the asset's original colors. Best for avatars or multicolor images. |

Example:

```js
{
  id: 'avatar',
  image: '/images/user-avatar.webp',
  selectedImage: '/images/user-avatar.webp',
  renderingMode: 'original',
  circular: true,
  iconSize: 30
}
```

## Examples

### SF Symbols

```js
const tabbar = Tabbar.createView({
	items: [
		{
			id: 'nearby',
			title: 'Nearby',
			systemImage: 'location',
			selectedSystemImage: 'location.fill'
		},
		{
			id: 'calendar',
			title: 'Calendar',
			systemImage: 'calendar',
			selectedSystemImage: 'calendar.badge.clock'
		},
		{
			id: 'messages',
			title: 'Messages',
			systemImage: 'bubble.left.and.bubble.right',
			selectedSystemImage: 'bubble.left.and.bubble.right.fill'
		}
	]
})
```

### Custom Images

```js
const tabbar = Tabbar.createView({
	items: [
		{
			id: 'map',
			title: 'Map',
			image: '/tabbar/map.png',
			selectedImage: '/tabbar/map-selected.png',
			renderingMode: 'template'
		},
		{
			id: 'discover',
			title: 'Discover',
			image: '/tabbar/discover.webp',
			selectedImage: '/tabbar/discover-selected.webp',
			systemImage: 'safari',
			selectedSystemImage: 'safari.fill',
			renderingMode: 'template'
		}
	]
})
```

In the second item, the custom WebP assets are attempted first. If either image
cannot be loaded, the matching SF Symbol is used as a fallback.

### Circular Profile-Style Icons

```js
const tabbar = Tabbar.createView({
	items: [
		{
			id: 'feed',
			title: 'Feed',
			systemImage: 'list.bullet'
		},
		{
			id: 'me',
			title: 'Me',
			image: '/avatars/current-user.webp',
			selectedImage: '/avatars/current-user.webp',
			renderingMode: 'original',
			circular: true,
			iconSize: 30
		}
	]
})
```

The circular mask is applied after resizing. Transparency is preserved because
the image renderer is configured as non-opaque.

### Icon-Only Tabs

Omit `title` to create icon-only tab items.

```js
const tabbar = Tabbar.createView({
	items: [
		{
			id: 'map',
			systemImage: 'map',
			selectedSystemImage: 'map.fill',
			imageInsets: {top: 6, left: 0, bottom: -6, right: 0}
		},
		{
			id: 'create',
			systemImage: 'plus.circle',
			selectedSystemImage: 'plus.circle.fill',
			imageInsets: {top: 6, left: 0, bottom: -6, right: 0}
		},
		{
			id: 'chat',
			systemImage: 'message',
			selectedSystemImage: 'message.fill',
			imageInsets: {top: 6, left: 0, bottom: -6, right: 0}
		}
	]
})
```

### Title Position Adjustment

```js
{
  id: 'places',
  title: 'Places',
  systemImage: 'mappin.and.ellipse',
  titlePositionAdjustment: {
    horizontal: 0,
    vertical: -2
  }
}
```

### Badges

```js
tabbar.items = [
	{
		id: 'messages',
		title: 'Messages',
		systemImage: 'message',
		selectedSystemImage: 'message.fill',
		badge: 3
	},
	{
		id: 'alerts',
		title: 'Alerts',
		systemImage: 'bell',
		selectedSystemImage: 'bell.fill',
		badge: '!'
	}
]
```

To update badges, keep the item definitions in app state and assign a new
`items` array with updated badge values.

```js
let items = [
	{
		id: 'messages',
		title: 'Messages',
		systemImage: 'message',
		selectedSystemImage: 'message.fill',
		badge: 3
	},
	{
		id: 'alerts',
		title: 'Alerts',
		systemImage: 'bell',
		selectedSystemImage: 'bell.fill'
	}
]

tabbar.items = items

items = items.map((item) => {
	if (item.id === 'messages') {
		return Object.assign({}, item, {badge: 7})
	}

	return item
})

tabbar.items = items
```

To clear a badge, omit `badge` or set the item again without a badge value.

### Disabled Items

```js
{
  id: 'premium',
  title: 'Premium',
  systemImage: 'star',
  selectedSystemImage: 'star.fill',
  enabled: false
}
```

### Programmatic Selection

```js
const items = [
	{id: 'map', title: 'Map', systemImage: 'map'},
	{id: 'events', title: 'Events', systemImage: 'calendar'},
	{id: 'profile', title: 'Profile', systemImage: 'person.crop.circle'}
]

const tabbar = Tabbar.createView({ items })

function selectTabById(id) {
	const index = items.findIndex((item) => item.id === id)

	if (index !== -1) {
		tabbar.selectedIndex = index
	}
}

selectTabById('events')
```

Programmatic selection changes the selected tab but does not fire `select`.
Call your own routing function when you want programmatic selection and app
navigation to happen together.

```js
function activateTab(index) {
	tabbar.selectedIndex = index
	showMode(items[index].id)
}
```

### Show, Hide, And Animate

Use `show()` and `hide()` for immediate changes. Pass `{ animated: true }`
to slide the native tab bar and Action button together across the bottom
edge of the window at their configured opacity. `duration` is optional
and defaults to 250 milliseconds. In 1.2.5, pass `fade: true` to add an
opacity fade to the slide. Reduce Motion makes the change immediate.

```js
tabbar.hide({ animated: true })
tabbar.show({ animated: true, duration: 250, fade: true })
```

The row passes touches through while it moves. An animated hide keeps the
row's layout and `visible` value until the exit completes, then publishes
zero `occupiedBottomHeight` through `metricschange`. Calling the opposite
method during a transition reverses it from the current visual position.

### Cleanup

Remove event listeners and remove the view when its parent window or controller
is closed.

```js
function onSelect(event) {
	showMode(event.id)
}

tabbar.addEventListener('select', onSelect)

win.addEventListener('close', () => {
	tabbar.removeEventListener('select', onSelect)
	win.remove(tabbar)
})
```

## Persistent Map And Bottom Sheet Pattern

`ti.tabbar` works well in apps where the main screen is not a stack of tabs.
For example, a location-based events app may keep a map mounted at all times,
then use the tab bar to change the bottom sheet content.

```js
const win = Ti.UI.createWindow({backgroundColor: '#fff'})

const mapView = Map.createView({
	top: 0,
	bottom: 0,
	width: Ti.UI.FILL
})

const bottomSheet = Ti.UI.createView({
	bottom: 50,
	height: 320,
	width: Ti.UI.FILL,
	backgroundColor: '#fff'
})

const tabbar = Tabbar.createView({
	bottom: 0,
	height: 50,
	width: Ti.UI.FILL,
	items: [
		{id: 'nearby', title: 'Nearby', systemImage: 'map'},
		{id: 'calendar', title: 'Calendar', systemImage: 'calendar'},
		{id: 'chat', title: 'Chat', systemImage: 'message', badge: 2},
		{id: 'profile', title: 'Profile', systemImage: 'person.crop.circle'}
	]
})

tabbar.addEventListener('select', (event) => {
	bottomSheet.removeAllChildren()

	if (event.id === 'nearby') {
		bottomSheet.add(createNearbyView())
	} else if (event.id === 'calendar') {
		bottomSheet.add(createCalendarView())
	} else if (event.id === 'chat') {
		bottomSheet.add(createChatView())
	} else if (event.id === 'profile') {
		bottomSheet.add(createProfileView())
	}
})

win.add(mapView)
win.add(bottomSheet)
win.add(tabbar)
win.open()
```

The map remains mounted, preserving camera position, annotations, clustering
state, and user interaction while the tab bar controls the sheet content.

## API Reference

### Module

| API                             | Returns  | Description                               |
| ------------------------------- | -------- | ----------------------------------------- |
| `require('ti.tabbar')`          | `Object` | Loads the module.                         |
| `Tabbar.createView(properties)` | `View`   | Creates a standalone native tab bar view. |

### View Properties

| Property              | Type            | Access             | Description                                                                                                                   |
| --------------------- | --------------- | ------------------ | ----------------------------------------------------------------------------------------------------------------------------- |
| `items`               | `Array<Object>` | create / set       | Replaces the tab bar items.                                                                                                   |
| `selectedIndex`       | `Number`        | create / get / set | Zero-based selected tab index.                                                                                                |
| `tabBarHeight`        | `Number`        | get                | Visible native tab-bar element height in iOS points, excluding its bottom placement spacing. Returns `0` before attachment.  |
| `tabBarBottomSpacing` | `Number`        | get                | Spacing between the visible tab-bar element and the bottom of UIKit's fitting region. Returns `0` before attachment.          |
| `safeAreaBottom`      | `Number`        | get                | Hosting window's bottom safe-area inset in iOS points. Returns `0` before attachment.                                         |

The view also supports normal Titanium view properties such as `width`,
`visible`, `opacity`, `zIndex`, and animation-related properties.

Read the native metrics after the tab bar has been laid out:

```js
tabbar.addEventListener('postlayout', () => {
	Ti.API.info(`Tab bar height: ${tabbar.tabBarHeight}`)
	Ti.API.info(`Tab bar bottom spacing: ${tabbar.tabBarBottomSpacing}`)
	Ti.API.info(`Bottom safe area: ${tabbar.safeAreaBottom}`)
})
```

`tabBarHeight` measures the laid-out visible native tab-bar element rather than
the Titanium wrapper's frame or UIKit's complete fitting region. On iOS 26 and
later, this excludes the spacing beneath the floating glass tab bar.
`tabBarBottomSpacing` reports that excluded spacing. `safeAreaBottom` is
reported separately from the hosting window; it is a device safe-area
measurement and is not necessarily equal to the floating tab bar's bottom
spacing.

### Touch-Through Behavior

The Titanium wrapper may fill its parent so UIKit can position the native tab
bar correctly. Native hit testing is limited to the visible tab-bar element,
including its actual horizontal bounds. Transparent space above, beside, and
below the floating tab bar passes touches through to sibling views underneath,
such as a `Ti.UI.TableView`, while tab items remain interactive.

The interactive frame is calculated from UIKit's current layout. Applications
do not need to hard-code `tabBarHeight` or `tabBarBottomSpacing` values to
enable touch-through behavior.

### Events

| Event    | Fired When                    | Payload                                                    |
| -------- | ----------------------------- | ---------------------------------------------------------- |
| `select` | The user taps a tab bar item. | `index`, `previousIndex`, optional `id`, optional `title`. |

### Item Definition

| Property                  | Type                | Required | Description                                             |
| ------------------------- | ------------------- | -------- | ------------------------------------------------------- |
| `id`                      | `String`            | No       | Stable app identifier for event handling.               |
| `title`                   | `String`            | No       | Native tab title. Omit for icon-only tabs.              |
| `image`                   | image resource      | No       | Custom unselected image.                                |
| `selectedImage`           | image resource      | No       | Custom selected image.                                  |
| `systemImage`             | `String`            | No       | SF Symbol unselected image name.                        |
| `selectedSystemImage`     | `String`            | No       | SF Symbol selected image name.                          |
| `renderingMode`           | `String`            | No       | `automatic`, `template`, or `original`.                 |
| `iconSize`                | `Number`            | No       | Maximum point size for custom images. Defaults to `28`. |
| `circular`                | `Boolean`           | No       | Applies a circular mask to custom images.               |
| `imageInsets`             | `Object`            | No       | `{ top, left, bottom, right }`.                         |
| `titlePositionAdjustment` | `Object`            | No       | `{ horizontal, vertical }`.                             |
| `enabled`                 | `Boolean`           | No       | Enables or disables the native item.                    |
| `badge`                   | `String` / `Number` | No       | Native badge value.                                     |

## Notes And Limitations

- iOS only.
- The module intentionally does not provide navigation.
- The module intentionally does not use `UITabBarController`.
- Programmatic `selectedIndex` changes do not fire `select`.
- Reassign `items` to update item definitions, images, enabled state, or badges.
- Custom image resizing only scales images down. Images already smaller than
  `iconSize` are not scaled up.
- `iconSize` and `circular` apply only to custom images, not SF Symbols.
- SF Symbol availability depends on the user's iOS version.
- WebP support depends on the active Titanium/iOS image loading pipeline.
- Invalid `selectedIndex` values are ignored.
- Invalid item definitions that are not objects are skipped.
- Badge values are converted to strings before being assigned to the native
  item.

## Contributing

Contributions are welcome. Before opening a pull request:

- Test changes in a Titanium iOS app on simulator and device when possible.
- Include a practical JavaScript example for new public behavior.
- Keep the module focused on standalone tab bar behavior.
- Avoid adding navigation responsibilities to the native view.

## License

MIT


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
