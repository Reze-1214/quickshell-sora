import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import Quickshell.Hyprland
import "../config"
import "../components"

Pill {
    id: root

    hasShadow: true
    paddingH: 10
    spacing: 6
    interactive: true

    property int maxAvailableWidth: 400

    readonly property var activeClient: Hyprland.activeToplevel
    readonly property string rawTitle: activeClient?.title ?? ""
    readonly property string appClass: activeClient?.wayland?.appId ?? activeClient?.lastIpcObject?.class ?? activeClient?.lastIpcObject?.initialClass ?? ""
    readonly property string resolvedAppIcon: {
        if (Config.workspaceHoverInfo.length > 0) {
            return Config.workspaceHoverIcon;
        }
        if (!appClass || appClass.length === 0) return "";
        const lower = appClass.toLowerCase();
        const nameMap = {
            "equibop": "discord",
            "foot": "foot",
            "firefox": "firefox",
            "antigravity": "antigravity",
            "org.kde.dolphin": "system-file-manager",
            "dolphin": "system-file-manager",
            "thunar": "system-file-manager",
            "code-oss": "visual-studio-code",
            "code": "visual-studio-code",
            "codium": "vscodium"
        };
        const resolved = nameMap[lower] ?? lower;
        return Quickshell.iconPath(resolved, true) 
            || Quickshell.iconPath(lower, true) 
            || Config.resolveIcon(resolved) 
            || "";
    }

    readonly property string displayTitle: {
        if (Config.workspaceHoverInfo && Config.workspaceHoverInfo.length > 0) {
            const h = Config.workspaceHoverInfo;
            return h.length > 60 ? h.slice(0, 59) + "…" : h;
        }
        if (!rawTitle || rawTitle.length === 0) {
            return "Desktop";
        }
        return rawTitle.length > 60 ? rawTitle.slice(0, 59) + "…" : rawTitle;
    }

    onClicked: mouse => {
        if (root.rawTitle.length > 0 && mouse.button === Qt.MiddleButton) {
            Hyprland.dispatch("hl.dsp.window.close()");
        }
    }

    onDoubleClicked: mouse => {
        if (root.rawTitle.length > 0) {
            Hyprland.dispatch("hl.dsp.window.float()");
        }
    }

    IconImage {
        visible: root.resolvedAppIcon.length > 0
        implicitWidth: 15
        implicitHeight: 15
        asynchronous: true
        source: root.resolvedAppIcon
        Layout.alignment: Qt.AlignVCenter
    }

    MatIcon {
        visible: root.resolvedAppIcon.length === 0
        icon: Config.workspaceHoverInfo.length > 0 ? "crop_free" : (root.rawTitle.length > 0 ? "window" : "grid_view")
        size: 14
        fill: 0.0
        color: (Config.workspaceHoverInfo.length > 0 || root.rawTitle.length > 0) ? Theme.accentInk : Theme.subtext
        Layout.alignment: Qt.AlignVCenter
    }

    HoverHandler {
        id: pillHover
    }

    readonly property bool showActionButtons: Config.workspaceHoverInfo.length === 0 && root.rawTitle.length > 0 && pillHover.hovered

    readonly property int maxTitleWidth: {
        const screenW = root.Window.window?.width ?? 1366;
        let baseMax = 200;
        if (screenW >= 2560) baseMax = Config.workspaceHoverInfo.length > 0 ? 300 : 250;
        else if (screenW >= 1920) baseMax = Config.workspaceHoverInfo.length > 0 ? 250 : 220;
        else if (screenW >= 1600) baseMax = Config.workspaceHoverInfo.length > 0 ? 210 : 200;
        else baseMax = Config.workspaceHoverInfo.length > 0 ? 210 : 200;

        const buttonReserve = (Config.workspaceHoverInfo.length === 0 && root.rawTitle.length > 0) ? (22 + 4 + 22 + root.spacing) : 0;
        const barCap = root.maxAvailableWidth - (root.paddingH * 2) - 15 - root.spacing - buttonReserve;
        return Math.max(48, Math.min(baseMax, barCap));
    }

    Text {
        id: titleLabel
        text: root.displayTitle
        font.family: Theme.fontFamily
        font.pixelSize: 11
        font.hintingPreference: Theme.fontHinting
        renderType: Theme.textRenderType
        font.weight: (Config.workspaceHoverInfo.length > 0 || root.rawTitle.length > 0) ? Font.Medium : Font.Normal
        color: Config.workspaceHoverInfo.length > 0 ? Theme.primary : (root.rawTitle.length > 0 ? Theme.text : Theme.subtext)
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
        Layout.alignment: Qt.AlignVCenter
        Layout.maximumWidth: root.maxTitleWidth

        Behavior on color { ColorAnimation { duration: Theme.animFast } }
    }

    readonly property bool isFloating: root.activeClient?.lastIpcObject?.floating ?? false

    RowLayout {
        visible: root.showActionButtons
        spacing: 4
        Layout.alignment: Qt.AlignVCenter

        // Tombol Toggle Floating / Tiling Cepat
        Rectangle {
            id: floatBtn
            implicitWidth: 22
            implicitHeight: 22
            radius: 11
            Layout.alignment: Qt.AlignVCenter
            color: root.isFloating
                ? Theme.accent
                : (floatMouse.containsMouse ? Theme.surfaceContainerHigh : "transparent")
            border.width: (!root.isFloating && floatMouse.containsMouse) ? 1 : 0
            border.color: Theme.outlineStrong
            border.pixelAligned: true
            Accessible.role: Accessible.Button
            Accessible.name: root.isFloating ? "Switch window to tiling mode" : "Switch window to floating mode"

            Behavior on color { ColorAnimation { duration: Theme.animFast } }

            MatIcon {
                anchors.centerIn: parent
                icon: root.isFloating ? "grid_view" : "picture_in_picture_alt"
                size: 13
                fill: root.isFloating ? 1.0 : 0.0
                color: root.isFloating ? Theme.accentOnFill : (floatMouse.containsMouse ? Theme.text : Theme.subtext)
                Behavior on color { ColorAnimation { duration: Theme.animFast } }
            }

            MouseArea {
                id: floatMouse
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                onClicked: mouse => {
                    if (mouse.button === Qt.RightButton) {
                        Hyprland.dispatch("hl.dsp.window.center()");
                    } else {
                        Hyprland.dispatch("hl.dsp.window.float()");
                    }
                }
            }
        }

        // Close Window Button (Shift+Right-Click to force kill -9)
        Rectangle {
            id: killBtn
            implicitWidth: 22
            implicitHeight: 22
            radius: 11
            Layout.alignment: Qt.AlignVCenter
            color: killMouse.pressed
                ? Theme.urgent
                : (killMouse.containsMouse ? Theme.surfaceContainerHigh : "transparent")
            border.width: (killMouse.containsMouse && !killMouse.pressed) ? 1 : 0
            border.color: Theme.urgentInk
            border.pixelAligned: true
            Accessible.role: Accessible.Button
            Accessible.name: "Close active window"

            Behavior on color { ColorAnimation { duration: Theme.animFast } }

            MatIcon {
                anchors.centerIn: parent
                icon: "close"
                size: 13
                fill: 0.0
                color: killMouse.pressed
                    ? (Theme.isDarkMode ? "#171A1C" : "#F8FAFA")
                    : (killMouse.containsMouse ? Theme.urgentInk : Theme.subtext)
                Behavior on color { ColorAnimation { duration: Theme.animFast } }
            }

            MouseArea {
                id: killMouse
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                onClicked: mouse => {
                    const pidNum = parseInt(root.activeClient?.lastIpcObject?.pid, 10);
                    const app = root.appClass || "app";
                    if (mouse.button === Qt.RightButton && (mouse.modifiers & Qt.ShiftModifier)) {
                        if (Number.isInteger(pidNum) && pidNum > 0) {
                            Quickshell.execDetached([
                                "sh", "-c",
                                'kill -9 "$1" && notify-send -u critical "Sora Force Kill" "Force killed $2 (PID: $1)."',
                                "_", String(pidNum), String(app)
                            ]);
                        } else {
                            Hyprland.dispatch("hl.dsp.window.close()");
                        }
                    } else if (mouse.button === Qt.LeftButton) {
                        Hyprland.dispatch("hl.dsp.window.close()");
                    }
                }
            }
        }
    }
}
