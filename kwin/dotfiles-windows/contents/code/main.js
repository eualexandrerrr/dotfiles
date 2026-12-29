const MAIN_MODEL = readConfig("MainModel", "XG27ACS").toString();
const PANEL_MODEL = readConfig("PanelModel", "ULTRAGEAR").toString();
const PINNED = ["ricepanel"];
const UNTOUCHED = ["ricepanel", "plasmashell", "spectacle", "org.kde.spectacle"];

const QUIET = "chrome-sessions";

let minimized = [];
let restoring = false;
let lastOwn = null;

function matches(window, names) {
    return names.includes(String(window.resourceClass).toLowerCase());
}

function isScreen(screen, model) {
    return `${screen.model} ${screen.name}`.includes(model);
}

function mainScreen() {
    return workspace.screens.find(screen => isScreen(screen, MAIN_MODEL));
}

function belongsOnMain(window) {
    return window.managed && !window.specialWindow && !matches(window, UNTOUCHED);
}

function openOnMain(window) {
    const screen = mainScreen();
    if (screen && belongsOnMain(window) && window.output !== screen) {
        workspace.sendClientToScreen(window, screen);
    }
}

let parked = [];
let settled = [];
const settling = new QTimer();
settling.singleShot = true;
settling.interval = 300;
settling.timeout.connect(keepPanelAlone);

function settle() {
    settling.start();
}

function onPanel(window) {
    return window.output && isScreen(window.output, PANEL_MODEL);
}

function keepPanelAlone() {
    const windows = workspace.windowList();
    const main = mainScreen();
    windows.filter(window => window.dock).forEach(window => {
        window.opacity = !main && onPanel(window) ? 0 : 1;
    });
    if (!main) {
        for (const window of windows) {
            if (belongsOnMain(window) && onPanel(window) && !settled.includes(window)) {
                settled.push(window);
                if (window.minimizable && !window.minimized) {
                    parked.push(window);
                    window.minimized = true;
                }
            }
        }
        return;
    }
    windows.filter(window => onPanel(window) && !window.move && !window.resize).forEach(openOnMain);
    const back = parked.filter(window => windows.includes(window) && window.minimized);
    parked = [];
    settled = [];
    if (back.length) {
        restoring = true;
        const order = workspace.stackingOrder;
        back.sort((a, b) => order.indexOf(a) - order.indexOf(b));
        for (const window of back) {
            window.minimized = false;
        }
        restoring = false;
        if (lastOwn && back.includes(lastOwn)) {
            workspace.activeWindow = lastOwn;
        }
    }
}

function watchScreen(window) {
    window.outputChanged.connect(settle);
    window.interactiveMoveResizeFinished.connect(settle);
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

function isQuiet(window) {
    return window.desktopFileName === QUIET && window.normalWindow && !window.transientFor;
}

function overPanel() {
    const { x, y } = workspace.cursorPos;
    return workspace.windowList().some(window => {
        const area = window.frameGeometry;
        return (window.dock || matches(window, ["plasmashell", "ricepanel"])) &&
            !window.desktopWindow && !window.minimized && !window.hidden &&
            x >= area.x && x < area.x + area.width && y >= area.y && y < area.y + area.height;
    });
}

// The sessions' Chrome raises itself on every page it opens; only a click on the panel may show it.
function keepMinimized(window) {
    let started = false;
    const hide = () => {
        window.minimized = true;
        window.skipSwitcher = true;
        if (lastOwn && !lastOwn.minimized && workspace.windowList().includes(lastOwn)) {
            workspace.activeWindow = lastOwn;
        }
    };
    const start = () => {
        if (!started && isQuiet(window)) {
            started = true;
            hide();
        }
    };
    window.minimizedChanged.connect(() => {
        if (!started) {
            return;
        }
        if (window.minimized || restoring || overPanel()) {
            window.skipSwitcher = window.minimized;
        } else {
            hide();
        }
    });
    window.desktopFileNameChanged.connect(start);
    start();
}

function rememberOwn(window) {
    if (window && window.normalWindow && window.desktopFileName !== QUIET) {
        lastOwn = window;
    }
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
    restoring = true;
    for (const window of restore) {
        window.minimized = false;
    }
    restoring = false;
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
workspace.windowList().forEach(watchScreen);
workspace.windowAdded.connect(watchScreen);
workspace.windowAdded.connect(settle);
workspace.screensChanged.connect(settle);
settle();
rememberOwn(workspace.activeWindow);
workspace.windowActivated.connect(rememberOwn);
workspace.windowList().forEach(keepMinimized);
workspace.windowAdded.connect(keepMinimized);
registerShortcut("dotfiles-minimize-all", "Minimizar tudo menos o RicePanel", "Meta+D", toggleMinimizeAll);
registerShortcut("dotfiles-minimize-all-alt", "Minimizar tudo menos o RicePanel (Alt+D)", "Alt+D", toggleMinimizeAll);
