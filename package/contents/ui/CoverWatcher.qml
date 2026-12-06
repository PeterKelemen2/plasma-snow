// SPDX-License-Identifier: GPL-2.0-or-later
//
// Reports whether this screen's desktop is covered by a maximized or fullscreen
// window on the current virtual desktop and activity. This is the same TasksModel
// pattern Plasma's own panel uses for its "touching window" detection.
//
// main.qml loads this through a Loader, so if a future Plasma changes these APIs
// only pausing stops working, not the whole wallpaper.

import QtQuick
import org.kde.taskmanager as TaskManager
import org.kde.kwindowsystem

QtObject {
    id: watcher

    property rect screenGeometry

    // "Show Desktop" (Meta+D) hides windows without minimizing them.
    readonly property bool covered: _anyCovering && !KWindowSystem.showingDesktop

    property bool _anyCovering: false

    property TaskManager.VirtualDesktopInfo _desktops: TaskManager.VirtualDesktopInfo {}
    property TaskManager.ActivityInfo _activities: TaskManager.ActivityInfo {}

    property TaskManager.TasksModel _tasks: TaskManager.TasksModel {
        filterByVirtualDesktop: true
        virtualDesktop: watcher._desktops.currentDesktop
        filterByActivity: true
        activity: watcher._activities.currentActivity
        filterByScreen: true
        screenGeometry: watcher.screenGeometry
        filterMinimized: true
        filterHidden: true
        groupMode: TaskManager.TasksModel.GroupDisabled

        onCountChanged: watcher._recheck.restart()
        onDataChanged: watcher._recheck.restart()
        onModelReset: watcher._recheck.restart()
        onRowsInserted: watcher._recheck.restart()
        onRowsRemoved: watcher._recheck.restart()
        onLayoutChanged: watcher._recheck.restart()
    }

    // Model signals come in bursts (e.g. when switching desktops); evaluate once after.
    property Timer _recheck: Timer {
        interval: 150
        onTriggered: watcher._evaluate()
    }

    function _evaluate() {
        const roles = TaskManager.AbstractTasksModel;
        let found = false;
        for (let i = 0; i < _tasks.count && !found; ++i) {
            const idx = _tasks.index(i, 0);
            found = _tasks.data(idx, roles.IsMaximized) === true
                 || _tasks.data(idx, roles.IsFullScreen) === true;
        }
        _anyCovering = found;
    }

    Component.onCompleted: _recheck.restart()
}
