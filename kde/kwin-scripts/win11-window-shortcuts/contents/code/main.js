// Windows 11-style window shortcuts for KWin 6
// - Meta+Up:       Bottom-Left -> Left -> Top-Left -> Maximize;
//                  Bottom-Right -> Right -> Top-Right -> Maximize;
//                  Floating / Top / Vertically maximized -> Maximize
// - Meta+Down:     Maximized (full or vertical) -> Restore;
//                  Top-Left -> Left -> Bottom-Left -> Restore;
//                  Top-Right -> Right -> Bottom-Right -> Restore;
//                  Floating / Bottom -> Minimize (restore from Bottom-half first)
// - Meta+Shift+Down: Restore if maximized/vertically maximized, otherwise Minimize

function getActiveWindow() {
    const win = workspace.activeWindow;
    if (!win || !win.normalWindow) {
        return null;
    }
    return win;
}

function getWorkArea(win) {
    const desktop = (win.desktops && win.desktops.length > 0)
        ? win.desktops[0]
        : workspace.currentDesktop;
    return workspace.clientArea(KWin.MaximizeArea, win.output, desktop);
}

function approx(a, b, tol) {
    return Math.abs(a - b) <= tol;
}

function getWindowState(win) {
    const mode = win.maximizeMode;
    // KWin MaximizeMode: 0 = Restore, 1 = Vertical, 2 = Horizontal, 3 = Full
    if (mode === 3) {
        return "maximized";
    }
    if (mode === 1) {
        return "max-vertical";
    }
    if (mode === 2) {
        return "max-horizontal";
    }

    const g = win.frameGeometry;
    const area = getWorkArea(win);
    const tol = 24;

    const atLeft = approx(g.x, area.x, tol);
    const atRight = approx(g.x + g.width, area.x + area.width, tol);
    const atTop = approx(g.y, area.y, tol);
    const atBottom = approx(g.y + g.height, area.y + area.height, tol);

    const halfWidth = approx(g.width, area.width / 2, tol);
    const fullWidth = approx(g.width, area.width, tol);
    const halfHeight = approx(g.height, area.height / 2, tol);
    const fullHeight = approx(g.height, area.height, tol);

    // Note: Check corners before halves; with custom tile widths (when user
    // drags divider), fall back to win.tile presence only for standard layouts.
    if (atLeft && atTop && halfWidth && halfHeight) return "top-left";
    if (atRight && atTop && halfWidth && halfHeight) return "top-right";
    if (atLeft && atBottom && halfWidth && halfHeight) return "bottom-left";
    if (atRight && atBottom && halfWidth && halfHeight) return "bottom-right";

    if (atLeft && fullHeight && (halfWidth || (win.tile && !atRight))) return "left";
    if (atRight && fullHeight && (halfWidth || (win.tile && !atLeft))) return "right";

    if (atTop && fullWidth && halfHeight) return "top";
    if (atBottom && fullWidth && halfHeight) return "bottom";

    if (win.tile) {
        // Handle non-50/50 quick tiles gracefully
        const midX = area.x + area.width / 2;
        const midY = area.y + area.height / 2;
        const winLeft = atLeft;
        const winRight = atRight;
        const winTop = atTop;
        const winBottom = atBottom;
        if (winLeft && winTop && !winRight && !winBottom) return "top-left";
        if (winRight && winTop && !winLeft && !winBottom) return "top-right";
        if (winLeft && winBottom && !winRight && !winTop) return "bottom-left";
        if (winRight && winBottom && !winLeft && !winTop) return "bottom-right";
        if (winLeft && !winRight && fullHeight) return "left";
        if (winRight && !winLeft && fullHeight) return "right";
        if (winTop && !winBottom && fullWidth) return "top";
        if (winBottom && !winTop && fullWidth) return "bottom";
        // Center/custom tile
        return (g.y + g.height / 2 < midY && g.x + g.width / 2 < midX) ? "top-left" : "tiled";
    }

    return "floating";
}

function restoreWindow(win) {
    if (win.maximizeMode !== 0) {
        win.setMaximize(false, false);
    } else if (typeof workspace.slotWindowRestore === "function") {
        workspace.slotWindowRestore();
    } else {
        win.tile = null;
    }
}

function maximizeWindow(win) {
    if (win.maximizable) {
        win.setMaximize(true, true);
    }
}

function win11Up() {
    const win = getActiveWindow();
    if (!win) return;

    const state = getWindowState(win);
    switch (state) {
        case "maximized":
            break;
        case "left":
            workspace.slotWindowQuickTileTopLeft();
            break;
        case "right":
            workspace.slotWindowQuickTileTopRight();
            break;
        case "bottom-left":
            workspace.slotWindowQuickTileLeft();
            break;
        case "bottom-right":
            workspace.slotWindowQuickTileRight();
            break;
        case "top-left":
        case "top-right":
        case "top":
        case "bottom":
        case "max-vertical":
        case "max-horizontal":
        case "tiled":
        case "floating":
        default:
            maximizeWindow(win);
            break;
    }
}

function win11Down() {
    const win = getActiveWindow();
    if (!win) return;

    const state = getWindowState(win);
    switch (state) {
        case "maximized":
        case "max-vertical":
        case "max-horizontal":
        case "bottom-left":
        case "bottom-right":
        case "top":
        case "bottom":
        case "tiled":
            restoreWindow(win);
            break;
        case "top-left":
            workspace.slotWindowQuickTileLeft();
            break;
        case "top-right":
            workspace.slotWindowQuickTileRight();
            break;
        case "left":
            workspace.slotWindowQuickTileBottomLeft();
            break;
        case "right":
            workspace.slotWindowQuickTileBottomRight();
            break;
        case "floating":
        default:
            if (win.minimizable) {
                win.minimized = true;
            }
            break;
    }
}

function win11ShiftDown() {
    const win = getActiveWindow();
    if (!win) return;

    // Windows 11 Win+Shift+Down: restore vertically maximized window, otherwise minimize
    if (win.maximizeMode === 1) {
        win.setMaximize(false, false);
    } else if (win.minimizable) {
        win.minimized = true;
    }
}

function win11CreateDesktop() {
    const pos = workspace.desktops.length;
    workspace.createDesktop(pos, "");
    const desktops = workspace.desktops;
    if (desktops.length > pos) {
        workspace.currentDesktop = desktops[pos];
    }
}

function win11CloseDesktop() {
    const desktops = workspace.desktops;
    if (desktops.length <= 1) return;

    const current = workspace.currentDesktop;
    const idx = desktops.indexOf(current);
    const target = desktops[idx > 0 ? idx - 1 : 1];
    workspace.currentDesktop = target;
    workspace.removeDesktop(current);
}

registerShortcut(
    "Win11WindowUp",
    "Windows 11: Maximize or Snap Up",
    "Meta+Up",
    win11Up
);
registerShortcut(
    "Win11WindowDown",
    "Windows 11: Restore, Snap Down, or Minimize",
    "Meta+Down",
    win11Down
);
registerShortcut(
    "Win11WindowShiftDown",
    "Windows 11: Restore Vertically or Minimize",
    "Meta+Shift+Down",
    win11ShiftDown
);
registerShortcut(
    "Win11CreateDesktop",
    "Windows 11: Create Virtual Desktop",
    "Meta+Ctrl+D",
    win11CreateDesktop
);
registerShortcut(
    "Win11CloseDesktop",
    "Windows 11: Close Current Virtual Desktop",
    "Meta+Ctrl+F4",
    win11CloseDesktop
);
