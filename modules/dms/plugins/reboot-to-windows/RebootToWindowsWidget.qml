import QtQuick
import Quickshell.Io
import qs.Services
import qs.Modules.Plugins

PluginComponent {
    id: root

    readonly property string systemctlPath: pluginData.systemctlPath || "systemctl"
    readonly property string bootEntry: pluginData.bootEntry || "auto-windows"
    property bool armed: false

    ccWidgetIcon: armed ? "restart_alt" : "desktop_windows"
    ccWidgetPrimaryText: "Windows"
    ccWidgetSecondaryText: armed ? "Click again to reboot" : "Reboot to Windows"
    ccWidgetIsActive: armed
    ccWidgetIsToggle: false

    // The first click only arms the tile, so a stray click cannot reboot.
    onCcWidgetToggled: {
        if (!armed) {
            armed = true;
            disarmTimer.restart();
            return;
        }
        disarmTimer.stop();
        armed = false;
        rebootProcess.running = true;
    }

    Timer {
        id: disarmTimer
        interval: 4000
        onTriggered: root.armed = false
    }

    // logind sets systemd-boot's one-shot entry; later boots keep the default.
    Process {
        id: rebootProcess
        command: [root.systemctlPath, "reboot", "--boot-loader-entry=" + root.bootEntry]

        stderr: StdioCollector {
            id: rebootErrors
        }

        onExited: exitCode => {
            if (exitCode !== 0)
                ToastService.showError("Failed to reboot to Windows", rebootErrors.text.trim());
        }
    }
}
