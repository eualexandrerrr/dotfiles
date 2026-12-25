const MAIN_MODEL = readConfig("MainModel", "XG27ACS").toString();
const PINNED = ["ricepanel"];
const UNTOUCHED = ["ricepanel", "plasmashell", "spectacle", "org.kde.spectacle"];

const QUIET = "chrome-sessions";

let minimized = [];

function matches(window, names) {
    return names.includes(String(window.resourceClass).toLowerCase());
}

function mainScreen() {
    return workspace.screens.find(screen => screen.model.includes(MAIN_MODEL));
}

function openOnMain(window) {
    if (!window.managed || window.specialWindow || matches(window, UNTOUCHED)) {
        return;
    }
    const screen = mainScreen();
    if (screen && window.output !== screen) {
        workspace.sendClientToScreen(window, screen);
    }
}

function calm(window) {
    if (window.desktopFileName === QUIET && window.demandsAttention) {
        window.demandsAttention = false;
    }
}

function keepCalm(window) {
    window.demandsAttentionChanged.connect(() => calm(window));
    window.desktopFileNameChanged.connect(() => calm(window));
    calm(window);
}

function isQuietPopup(window) {
    return window.popupWindow && window.transientFor &&
        window.transientFor.desktopFileName === QUIET;
}

function owner(window) {
    let top = window;
    while (top.transientFor) {
        top = top.transientFor;
    }
    return top;
}

function hidePopup(window) {
    if (isQuietPopup(window)) {
        window.opacity = owner(window) === workspace.activeWindow ? 1 : 0;
    }
}

function onCurrentDesktop(window) {
    return !window.desktops.length ||
        window.desktops.includes(workspace.currentDesktopForScreen(window.output));
}

function toggleMinimizeAll() {
    const windows = workspace.stackingOrder.filter(window =>
        window.managed && !window.specialWindow && window.minimizable &&
        !matches(window, PINNED) && onCurrentDesktop(window));
    const visible = windows.filter(window => !window.minimized);

    if (visible.length) {
        const active = workspace.activeWindow;
        const earlier = minimized.filter(window => windows.includes(window) && window.minimized);
        minimized = earlier.concat(visible.filter(window => window !== active));
        if (visible.includes(active)) {
            minimized.push(active);
        }
        for (const window of visible) {
            window.minimized = true;
        }
        return;
    }

    const alive = workspace.windowList();
    const restore = minimized.filter(window => alive.includes(window));
    minimized = [];
    for (const window of restore) {
        window.minimized = false;
    }
    if (restore.length) {
        workspace.activeWindow = restore[restore.length - 1];
    }
}

workspace.windowList().forEach(keepCalm);
workspace.windowAdded.connect(keepCalm);
workspace.windowList().forEach(hidePopup);
workspace.windowAdded.connect(window => {
    window.transientChanged.connect(() => hidePopup(window));
    hidePopup(window);
});
workspace.windowActivated.connect(() => workspace.windowList().forEach(hidePopup));
workspace.windowAdded.connect(openOnMain);
registerShortcut("dotfiles-minimize-all", "Minimizar tudo menos o RicePanel", "Meta+D", toggleMinimizeAll);
registerShortcut("dotfiles-minimize-all-alt", "Minimizar tudo menos o RicePanel (Alt+D)", "Alt+D", toggleMinimizeAll);
