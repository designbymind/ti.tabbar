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
win.addEventListener('close', function () {
    tabs.removeEventListener('metricschange', measured);
    tabs.removeEventListener('action', onAction);
    toggle.removeEventListener('click', toggleTabs);
});
win.add(tabs);
win.add(toggle);
win.open();
