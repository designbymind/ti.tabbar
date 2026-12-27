// Remove actionButton to show the same native tab bar by itself.
var tabs = require('ti.tabbar').createView({
    top: 0, left: 0, right: 0, bottom: 0,
    items: [
        { id: 'people', title: 'People', systemImage: 'person.fill' },
        { id: 'places', title: 'Places', systemImage: 'storefront.fill' }
    ],
    selectedIndex: 0,
    actionButton: {
        id: 'create',
        systemImage: { name: 'plus', size: 24, weight: 'semibold' },
        systemImageTintColor: '#FFFFFF',
        tintColor: '#5856D6',
        accessibilityLabel: 'Create'
    }
});
var win = Ti.UI.createWindow({ backgroundColor: '#E4EAF2' });
var toggle = Ti.UI.createButton({ title: 'Hide tab bar', top: 100 });
var layoutToggle = Ti.UI.createButton({ title: 'Show two centered actions', top: 152 });
var paddingToggle = Ti.UI.createButton({ title: 'Right padding: Automatic', top: 204, enabled: false });
var searchAction = { id: 'search', systemImage: 'magnifyingglass', accessibilityLabel: 'Search' };
var layouts = [
    { title: 'Show two centered actions', left: searchAction, alignment: 'default' },
    { title: 'Pin actions to both edges', left: searchAction, alignment: 'edgeActions' },
    { title: 'Show one right-aligned action', left: null, alignment: 'right' },
    { title: 'Center tabs, pin action right', left: null, alignment: 'centeredTabs' }
];
var nextLayout = 0;
var paddingOptions = [null, 0, 24, 48];
var paddingIndex = 0;
function toggleLayout() {
    var layout = layouts[nextLayout];
    tabs.leftActionButton = layout.left;
    tabs.rowAlignment = layout.alignment;
    paddingToggle.enabled = layout.alignment === 'right' || layout.alignment === 'centeredTabs';
    nextLayout = (nextLayout + 1) % layouts.length;
    layoutToggle.title = layouts[nextLayout].title;
}
function togglePadding() {
    paddingIndex = (paddingIndex + 1) % paddingOptions.length;
    var padding = paddingOptions[paddingIndex];
    tabs.actionButtonRightPadding = padding;
    paddingToggle.title = 'Right padding: ' + (padding === null ? 'Automatic' : padding + ' pt');
}
var visibilityOptions = { animated: true, fade: false }; // Set fade to true to compare.
var wantsTabs = true;
function toggleTabs() {
    wantsTabs = !wantsTabs;
    if (wantsTabs) tabs.show(visibilityOptions);
    else tabs.hide(visibilityOptions);
    toggle.title = wantsTabs ? 'Hide tab bar' : 'Show tab bar';
}
function measured() {
    var frame = tabs.visibleTabBarFrame;
    if (!frame) return;
    Ti.API.info('Capsule: ' + JSON.stringify(frame) + ', occupied: ' + tabs.occupiedBottomHeight);
}
function onAction(event) {
    Ti.UI.createAlertDialog({ message: 'Action: ' + event.id, ok: 'OK' }).show();
}
tabs.addEventListener('metricschange', measured);
tabs.addEventListener('action', onAction);
toggle.addEventListener('click', toggleTabs);
layoutToggle.addEventListener('click', toggleLayout);
paddingToggle.addEventListener('click', togglePadding);
win.addEventListener('close', function () {
    tabs.removeEventListener('metricschange', measured);
    tabs.removeEventListener('action', onAction);
    toggle.removeEventListener('click', toggleTabs);
    layoutToggle.removeEventListener('click', toggleLayout);
    paddingToggle.removeEventListener('click', togglePadding);
});
win.add(tabs);
win.add(toggle);
win.add(layoutToggle);
win.add(paddingToggle);
win.open();
