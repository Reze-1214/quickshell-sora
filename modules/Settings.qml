import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.UPower
import "../config"
import "../services"
import "../components"

PanelWindow {
    id: root

    WlrLayershell.namespace: "sora-settings"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: Config.settingsOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    property real openProgress: Config.settingsOpen ? 1.0 : 0.0
    Behavior on openProgress {
        NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
    }

    color: "transparent"
    visible: openProgress > 0.01

    property int activeTab: 3
    property string searchQuery: ""
    property bool confirmReset: false

    readonly property bool hasCustomAccent: Theme.customAccent && Theme.customAccent.trim().length > 0
    readonly property bool isMonoCustom: hasCustomAccent
        && ["#ffffff", "#f4f4f5", "#000000", "#12151c", "#171a1c", "#e8ebeb"].includes(Theme.customAccent.trim().toLowerCase())

    readonly property var dynamicWallpaperSwatches: [
        { id: "auto", label: "Auto Primary", color: Theme.wallPrimaryRaw },
        { id: "secondary", label: "Secondary", color: Theme.wallSecondaryRaw },
        { id: "tertiary", label: "Tertiary", color: Theme.wallTertiaryRaw },
        { id: "neutral", label: "Monochrome", color: Theme.isDarkMode ? "#E8EBEB" : "#252C2F" }
    ]

    readonly property var presetAccents: [
        { hex: "#60a5fa", name: "Slate Blue" },
        { hex: "#34d399", name: "Emerald" },
        { hex: "#f59e0b", name: "Amber" },
        { hex: "#f472b6", name: "Rose" },
        { hex: "#a78bfa", name: "Violet" },
        { hex: "#f87171", name: "Coral" }
    ]

    readonly property var categories: [
        { id: "system", label: "System", icon: "tune", desc: "Power profile, brightness & focus modes" },
        { id: "network", label: "Network & BT", icon: "wifi", desc: "Wi-Fi, airplane mode & Bluetooth" },
        { id: "sound", label: "Sound", icon: "volume_up", desc: "Output, microphone & audio devices" },
        { id: "personalization", label: "Personalization", icon: "palette", desc: "Appearance, wallpaper & accent palette" },
        { id: "shell", label: "Shell & Layout", icon: "dock_to_bottom", desc: "Top bar, frame geometry, workspaces & dock" },
        { id: "about", label: "About & Tools", icon: "info", desc: "Hardware telemetry, config & maintenance" }
    ]

    readonly property var searchIndex: [
        { tab: 0, title: "Power Profile", keys: "power profile balanced performance saver battery" },
        { tab: 0, title: "Screen Brightness", keys: "brightness screen display light" },
        { tab: 0, title: "Night Light", keys: "night light warm temperature hyprsunset" },
        { tab: 0, title: "Do Not Disturb", keys: "dnd do not disturb notifications mute" },
        { tab: 0, title: "Caffeine & Game Mode", keys: "caffeine awake game mode blur animations" },
        { tab: 1, title: "Wi-Fi & Airplane Mode", keys: "wifi network internet ssid airplane" },
        { tab: 1, title: "Bluetooth", keys: "bluetooth bt device audio" },
        { tab: 2, title: "Output Volume & Speaker", keys: "volume sound speaker output sink mute" },
        { tab: 2, title: "Microphone & Input", keys: "mic microphone input source" },
        { tab: 3, title: "Theme Mode (Dark / Light)", keys: "dark light mode theme appearance" },
        { tab: 3, title: "Wallpaper & Layer", keys: "wallpaper background image picker folder import layer" },
        { tab: 3, title: "Accent Palette", keys: "accent color swatch primary custom neutral auto" },
        { tab: 4, title: "Bar Opacity & Dimensions", keys: "opacity transparency bar height margin top" },
        { tab: 4, title: "Screen Border & Corner Radius", keys: "border frame radius corner" },
        { tab: 4, title: "Workspaces & Kanji Labels", keys: "workspace kanji count number" },
        { tab: 4, title: "Bottom Dock", keys: "dock pin fullscreen bottom" },
        { tab: 4, title: "Desktop Widgets", keys: "desktop widgets manager" },
        { tab: 5, title: "Hardware Telemetry", keys: "cpu ram gpu storage ssd about hardware" },
        { tab: 5, title: "Reload & Reset Sora", keys: "reload reset default config folder notifications clear" }
    ]

    readonly property var searchResults: {
        const q = searchQuery.trim().toLowerCase();
        if (q.length === 0) return [];
        const out = [];
        for (let i = 0; i < searchIndex.length; i++) {
            const item = searchIndex[i];
            if (item.title.toLowerCase().includes(q) || item.keys.includes(q)) {
                out.push(item);
            }
        }
        return out;
    }

    function prettyWallpaperName(pathStr: string): string {
        if (!pathStr || pathStr.length === 0) return "Default Wallpaper";
        const clean = pathStr.startsWith("file://") ? pathStr.substring(7) : pathStr;
        const slash = clean.lastIndexOf("/");
        let base = slash >= 0 ? clean.substring(slash + 1) : clean;
        const dot = base.lastIndexOf(".");
        if (dot > 0) base = base.substring(0, dot);
        base = base
            .replace(/[-_]+(2k|4k|8k|hd|uhd|fhd|1080p|1440p|2160p|wallpaper|uhdpaper).*$/i, "")
            .replace(/@[0-9a-z@._-]+$/i, "")
            .replace(/[-_]+/g, " ")
            .trim();
        if (base.length === 0) return "Custom Wallpaper";
        return base.split(" ").map(w => w.length > 0 ? (w[0].toUpperCase() + w.substring(1)) : "").join(" ");
    }

    function prettyWallpaperFolder(pathStr: string): string {
        if (!pathStr || pathStr.length === 0) return "~/.config/quickshell/sora/assets";
        const clean = pathStr.startsWith("file://") ? pathStr.substring(7) : pathStr;
        const slash = clean.lastIndexOf("/");
        const dir = slash > 0 ? clean.substring(0, slash) : clean;
        const home = Quickshell.env("HOME");
        return (home && dir.startsWith(home)) ? ("~" + dir.substring(home.length)) : dir;
    }

    onActiveTabChanged: {
        if (contentScroll) contentScroll.contentY = 0;
    }

    Timer {
        id: resetConfirmTimer
        interval: 4000
        onTriggered: root.confirmReset = false
    }

    onVisibleChanged: {
        if (visible) {
            windowShell.forceActiveFocus();
            SysMonitor.refresh();
            Brightness.update();
            Bluetooth.refresh();
            PowerService.loadProfile();
            if (ThemeEngine.wallpapers.length === 0) {
                ThemeEngine.scanWallpapers("");
            }
        } else {
            resetConfirmTimer.stop();
            confirmReset = false;
        }
    }

    // ========================================================================
    // SOLID, BORDERLESS SORA PRIMITIVES
    // ========================================================================
    component SectionTitle: RowLayout {
        property string title: ""
        property string meta: ""
        Layout.fillWidth: true
        Layout.topMargin: 6

        Text {
            Layout.fillWidth: true
            text: parent.title
            font.family: Theme.fontFamily
            font.pixelSize: 12
            font.weight: Font.DemiBold
            font.letterSpacing: 0.2
            color: Theme.subtext
        }

        Text {
            visible: parent.meta.length > 0
            text: parent.meta
            font.family: Theme.fontMono
            font.pixelSize: 11
            font.features: Theme.tabularFeatures
            color: Theme.subtext
        }
    }

    component GroupBlock: Rectangle {
        default property alias content: innerCol.data
        Layout.fillWidth: true
        implicitHeight: innerCol.implicitHeight + 12
        radius: 12
        color: Theme.surfaceContainer
        clip: true

        ColumnLayout {
            id: innerCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.topMargin: 6
            anchors.bottomMargin: 6
            spacing: 2
        }
    }

    component SolidSwitch: Item {
        id: swRoot
        property bool checked: false
        signal toggled(bool val)

        implicitWidth: 38
        implicitHeight: 22

        Rectangle {
            anchors.centerIn: parent
            width: 34
            height: 18
            radius: 9
            color: swRoot.checked ? Theme.accent : Theme.surfaceContainerHighest

            Behavior on color { ColorAnimation { duration: 110; easing.type: Easing.OutCubic } }

            Rectangle {
                width: 12
                height: 12
                radius: 6
                y: 3
                x: swRoot.checked ? 19 : 3
                color: swRoot.checked ? Theme.accentOnFill : Theme.subtext

                Behavior on x { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
            }
        }

        MouseArea {
            anchors.fill: parent
            anchors.margins: -4
            cursorShape: Qt.PointingHandCursor
            onClicked: swRoot.toggled(!swRoot.checked)
        }
    }

    component SettingRow: Rectangle {
        id: rowRoot
        property string title: ""
        property string subtitle: ""
        property string icon: ""
        property bool clickable: false
        property bool activeHighlight: false
        property color iconColor: Theme.subtext
        property color titleColor: Theme.text
        default property alias trailing: trailSlot.data
        signal clicked()

        Layout.fillWidth: true
        Layout.leftMargin: 6
        Layout.rightMargin: 6
        Layout.preferredHeight: subtitle.length > 0 ? 52 : 42
        radius: 8
        color: rowRoot.activeHighlight
            ? Theme.surfaceContainerHigh
            : ((rowRoot.clickable && rowArea.containsMouse) ? Theme.surfaceContainerHigh : Theme.surfaceContainer)
        Behavior on color { ColorAnimation { duration: 90 } }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 14
            spacing: 12

            MatIcon {
                visible: rowRoot.icon.length > 0
                icon: rowRoot.icon
                size: 17
                color: rowRoot.iconColor
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                Text {
                    Layout.fillWidth: true
                    text: rowRoot.title
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    font.weight: Font.Medium
                    color: rowRoot.titleColor
                    elide: Text.ElideRight
                }

                Text {
                    visible: rowRoot.subtitle.length > 0
                    Layout.fillWidth: true
                    text: rowRoot.subtitle
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    color: Theme.subtext
                    elide: Text.ElideRight
                }
            }

            RowLayout {
                id: trailSlot
                spacing: 8
            }
        }

        MouseArea {
            id: rowArea
            anchors.fill: parent
            enabled: rowRoot.clickable
            hoverEnabled: rowRoot.clickable
            cursorShape: rowRoot.clickable ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: rowRoot.clicked()
        }
    }

    component SoraSwitchRow: SettingRow {
        id: srRoot
        property bool checked: false
        signal toggled()

        clickable: true
        iconColor: checked ? Theme.accentInk : Theme.subtext
        onClicked: toggled()

        SolidSwitch {
            checked: srRoot.checked
            onToggled: srRoot.toggled()
        }
    }

    component SoraSliderRow: Rectangle {
        id: slRoot
        property string title: ""
        property string subtitle: ""
        property string icon: ""
        property real value: 0
        property real from: 0
        property real to: 100
        property real stepSize: 1
        property string unit: ""
        signal moved(real newVal)

        readonly property real safeValue: isNaN(value) ? from : value
        readonly property real ratio: Math.max(0.0, Math.min(1.0, (safeValue - from) / Math.max(0.0001, to - from)))
        readonly property bool interactiveHot: slMouse.containsMouse || slMouse.pressed

        Layout.fillWidth: true
        Layout.leftMargin: 6
        Layout.rightMargin: 6
        Layout.preferredHeight: subtitle.length > 0 ? 52 : 44
        radius: 8
        color: interactiveHot ? Theme.surfaceContainerHigh : Theme.surfaceContainer
        Behavior on color { ColorAnimation { duration: 90 } }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 12
            spacing: 12

            MatIcon {
                visible: slRoot.icon.length > 0
                icon: slRoot.icon
                size: 16
                color: slRoot.interactiveHot ? Theme.accentInk : Theme.subtext
            }

            ColumnLayout {
                Layout.fillWidth: false
                Layout.preferredWidth: 160
                Layout.maximumWidth: 160
                spacing: 1

                Text {
                    Layout.fillWidth: true
                    text: slRoot.title
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    font.weight: Font.Medium
                    color: Theme.text
                    elide: Text.ElideRight
                }

                Text {
                    visible: slRoot.subtitle.length > 0
                    Layout.fillWidth: true
                    text: slRoot.subtitle
                    font.family: Theme.fontFamily
                    font.pixelSize: 10
                    color: Theme.subtext
                    elide: Text.ElideRight
                }
            }

            Item {
                id: trackBox
                Layout.fillWidth: true
                Layout.minimumWidth: 100
                Layout.preferredHeight: 32

                Rectangle {
                    id: railBg
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: 6
                    anchors.rightMargin: 6
                    height: 6
                    radius: 3
                    color: Qt.alpha(Theme.text, Theme.isDarkMode ? 0.16 : 0.22)

                    Rectangle {
                        width: Math.max(0, Math.min(parent.width, parent.width * slRoot.ratio))
                        height: parent.height
                        radius: parent.radius
                        color: Theme.accentInk
                        Behavior on width {
                            enabled: !slMouse.pressed
                            NumberAnimation { duration: 60; easing.type: Easing.OutCubic }
                        }
                    }
                }

                Rectangle {
                    id: thumb
                    width: slMouse.pressed ? 7 : (slRoot.interactiveHot ? 6 : 4)
                    height: slRoot.interactiveHot ? 16 : 14
                    radius: 2
                    anchors.verticalCenter: parent.verticalCenter
                    x: railBg.x + Math.max(0, Math.min(railBg.width, railBg.width * slRoot.ratio)) - (width / 2)
                    color: Theme.text
                    Behavior on x {
                        enabled: !slMouse.pressed
                        NumberAnimation { duration: 60; easing.type: Easing.OutCubic }
                    }
                    Behavior on width { NumberAnimation { duration: 60 } }
                    Behavior on height { NumberAnimation { duration: 60 } }
                }

                MouseArea {
                    id: slMouse
                    anchors.fill: parent
                    preventStealing: true
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    function updateFromMouse(mx: real): void {
                        const railW = Math.max(1, railBg.width);
                        const t = Math.max(0.0, Math.min(1.0, (mx - railBg.x) / railW));
                        const raw = slRoot.from + t * (slRoot.to - slRoot.from);
                        const stepped = Math.round(raw / slRoot.stepSize) * slRoot.stepSize;
                        slRoot.moved(Math.max(slRoot.from, Math.min(slRoot.to, stepped)));
                    }
                    onPressed: mouse => updateFromMouse(mouse.x)
                    onPositionChanged: mouse => { if (pressed) updateFromMouse(mouse.x); }
                    onWheel: wheel => {
                        const dir = wheel.angleDelta.y > 0 ? 1 : -1;
                        const next = slRoot.safeValue + (dir * slRoot.stepSize);
                        slRoot.moved(Math.max(slRoot.from, Math.min(slRoot.to, next)));
                    }
                }
            }

            Text {
                Layout.preferredWidth: 46
                horizontalAlignment: Text.AlignRight
                text: `${Math.round(slRoot.safeValue)}${slRoot.unit}`
                font.family: Theme.fontMono
                font.pixelSize: 11
                font.features: Theme.tabularFeatures
                color: slRoot.interactiveHot ? Theme.accentInk : Theme.subtext
            }
        }
    }

    component ActionButton: Rectangle {
        id: actBtn
        property string icon: ""
        property string label: ""
        property bool primary: false
        signal triggered()

        implicitWidth: btnRow.implicitWidth + 24
        implicitHeight: 34
        radius: 8
        color: primary
            ? (btnMa.pressed ? Theme.accentInk : Theme.accent)
            : (btnMa.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh)
        scale: btnMa.pressed ? 0.98 : 1.0
        Behavior on color { ColorAnimation { duration: 100 } }
        Behavior on scale { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }

        RowLayout {
            id: btnRow
            anchors.centerIn: parent
            spacing: 7

            MatIcon {
                visible: actBtn.icon.length > 0
                icon: actBtn.icon
                size: 15
                color: actBtn.primary ? Theme.accentOnFill : Theme.accentInk
            }

            Text {
                text: actBtn.label
                font.family: Theme.fontFamily
                font.pixelSize: 11
                font.weight: Font.DemiBold
                color: actBtn.primary ? Theme.accentOnFill : Theme.text
            }
        }

        MouseArea {
            id: btnMa
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: actBtn.triggered()
        }
    }

    // Outside click catcher (no translucent backdrop)
    MouseArea {
        anchors.fill: parent
        enabled: Config.settingsOpen
        onClicked: Config.settingsOpen = false
    }

    RectangularShadow {
        anchors.fill: windowShell
        radius: windowShell.radius
        blur: 22
        spread: 0
        offset.y: 6
        color: Qt.alpha("#000000", (Theme.isDarkMode ? 0.44 : 0.16) * root.openProgress)
        opacity: root.openProgress
        scale: windowShell.scale
        z: windowShell.z - 1
    }

    // ========================================================================
    // SOLID OPAQUE WINDOW SHELL (ZERO BORDERS, ZERO TRANSPARENCY)
    // ========================================================================
    Rectangle {
        id: windowShell
        anchors.centerIn: parent
        width: Math.min(860, Math.max(680, Math.round(root.width * 0.54)))
        height: Math.min(530, Math.max(430, Math.round(root.height * 0.62)))
        radius: 14
        color: Theme.background
        opacity: root.openProgress
        scale: 0.97 + (0.03 * root.openProgress)
        clip: true

        Keys.onEscapePressed: {
            if (root.searchQuery.length > 0) {
                root.searchQuery = "";
            } else {
                Config.settingsOpen = false;
            }
        }

        Keys.onPressed: event => {
            if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_F) {
                searchInput.forceActiveFocus();
                event.accepted = true;
            } else if (event.key === Qt.Key_Slash && !searchInput.activeFocus) {
                searchInput.forceActiveFocus();
                event.accepted = true;
            }
        }

        MouseArea { anchors.fill: parent }

        RowLayout {
            anchors.fill: parent
            spacing: 0

            // ================================================================
            // LEFT SIDEBAR RAIL (Solid Theme.surfaceContainerLow)
            // ================================================================
            Rectangle {
                Layout.preferredWidth: 176
                Layout.fillHeight: true
                color: Theme.surfaceContainerLow

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 10

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.leftMargin: 2
                        Layout.rightMargin: 2
                        spacing: 8

                        Text {
                            text: Config.distroIcon
                            font.family: Theme.fontMono
                            font.pixelSize: 15
                            color: Theme.accentInk
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0

                            Text {
                                text: "Sora"
                                font.family: Theme.fontFamily
                                font.pixelSize: 13
                                font.weight: Font.Bold
                                font.letterSpacing: -0.2
                                color: Theme.text
                            }

                            Text {
                                text: "Settings"
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                                color: Theme.subtext
                            }
                        }
                    }

                    // Solid Search Box (no border)
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 32
                        radius: 7
                        color: searchInput.activeFocus ? Theme.surfaceContainerHigh : Theme.surfaceContainer
                        Behavior on color { ColorAnimation { duration: 100 } }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 6
                            spacing: 6

                            MatIcon {
                                icon: "search"
                                size: 14
                                color: searchInput.activeFocus ? Theme.accentInk : Theme.subtext
                            }

                            TextInput {
                                id: searchInput
                                Layout.fillWidth: true
                                text: root.searchQuery
                                onTextChanged: root.searchQuery = text
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                color: Theme.text
                                clip: true
                                selectByMouse: true
                                Keys.onReturnPressed: {
                                    if (root.searchResults.length > 0) {
                                        root.activeTab = root.searchResults[0].tab;
                                        root.searchQuery = "";
                                        windowShell.forceActiveFocus();
                                    }
                                }

                                Text {
                                    anchors.fill: parent
                                    verticalAlignment: Text.AlignVCenter
                                    text: "Search..."
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 11
                                    color: Theme.subtext
                                    visible: searchInput.text.length === 0
                                }
                            }

                            MatIcon {
                                visible: root.searchQuery.length > 0
                                icon: "close"
                                size: 13
                                color: Theme.subtext

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.searchQuery = "";
                                        searchInput.forceActiveFocus();
                                    }
                                }
                            }
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        Repeater {
                            model: root.categories

                            Rectangle {
                                required property var modelData
                                required property int index
                                readonly property bool selected: root.searchQuery.length === 0 && root.activeTab === index

                                Layout.fillWidth: true
                                Layout.preferredHeight: 33
                                radius: 7
                                color: selected
                                    ? Theme.accent
                                    : (catMa.containsMouse ? Theme.surfaceContainer : Theme.surfaceContainerLow)
                                Behavior on color { ColorAnimation { duration: 100 } }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 8
                                    anchors.rightMargin: 8
                                    spacing: 8

                                    MatIcon {
                                        icon: modelData.icon
                                        size: 15
                                        fill: selected ? 1.0 : 0.0
                                        color: selected ? Theme.accentOnFill : Theme.subtext
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: modelData.label
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 11
                                        font.weight: selected ? Font.DemiBold : Font.Medium
                                        color: selected ? Theme.accentOnFill : Theme.text
                                        elide: Text.ElideRight
                                    }
                                }

                                MouseArea {
                                    id: catMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.searchQuery = "";
                                        root.confirmReset = false;
                                        root.activeTab = index;
                                    }
                                }
                            }
                        }
                    }

                    Item { Layout.fillHeight: true }
                }
            }

            // ================================================================
            // RIGHT CONTENT STAGE (Solid Theme.background)
            // ================================================================
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 0

                // Quiet Header (no bottom line)
                RowLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: 16
                    Layout.rightMargin: 14
                    Layout.topMargin: 14
                    Layout.bottomMargin: 10
                    spacing: 10

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        Text {
                            text: root.searchQuery.length > 0
                                ? `Results for "${root.searchQuery}"`
                                : root.categories[root.activeTab].label
                            font.family: Theme.fontFamily
                            font.pixelSize: 16
                            font.weight: Font.Bold
                            font.letterSpacing: -0.3
                            color: Theme.text
                        }

                        Text {
                            text: root.searchQuery.length > 0
                                ? `${root.searchResults.length} matching setting${root.searchResults.length === 1 ? "" : "s"}`
                                : root.categories[root.activeTab].desc
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                            color: Theme.subtext
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: 28
                        Layout.preferredHeight: 28
                        radius: 7
                        color: closeMa.containsMouse ? Theme.surfaceContainerHigh : Theme.surfaceContainer
                        Behavior on color { ColorAnimation { duration: 90 } }

                        MatIcon {
                            anchors.centerIn: parent
                            icon: "close"
                            size: 15
                            color: closeMa.containsMouse ? Theme.text : Theme.subtext
                        }

                        MouseArea {
                            id: closeMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Config.settingsOpen = false
                        }
                    }
                }

                Flickable {
                    id: contentScroll
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    contentWidth: width
                    contentHeight: contentCol.implicitHeight + 20
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    ColumnLayout {
                        id: contentCol
                        width: parent.width
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.leftMargin: 16
                        anchors.rightMargin: 16
                        spacing: 12

                        // ====================================================
                        // SEARCH RESULTS
                        // ====================================================
                        GroupBlock {
                            visible: root.searchQuery.length > 0 && root.searchResults.length > 0

                            Repeater {
                                model: root.searchResults

                                SettingRow {
                                    required property var modelData
                                    title: modelData.title
                                    subtitle: root.categories[modelData.tab].label
                                    icon: root.categories[modelData.tab].icon
                                    iconColor: Theme.accentInk
                                    clickable: true
                                    onClicked: {
                                        root.activeTab = modelData.tab;
                                        root.searchQuery = "";
                                    }

                                    MatIcon { icon: "arrow_forward"; size: 15; color: Theme.subtext }
                                }
                            }
                        }

                        Rectangle {
                            visible: root.searchQuery.length > 0 && root.searchResults.length === 0
                            Layout.fillWidth: true
                            Layout.preferredHeight: 96
                            radius: 12
                            color: Theme.surfaceContainer

                            Text {
                                anchors.centerIn: parent
                                text: `No settings match "${root.searchQuery}"`
                                font.family: Theme.fontFamily
                                font.pixelSize: 12
                                color: Theme.subtext
                            }
                        }

                        // ====================================================
                        // TAB 0: SYSTEM
                        // ====================================================
                        ColumnLayout {
                            visible: root.searchQuery.length === 0 && root.activeTab === 0
                            Layout.fillWidth: true
                            spacing: 14

                            // Clean 2-column summary block (solid surface, no badges)
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 10

                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 74
                                    radius: 12
                                    color: Theme.surfaceContainer

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.margins: 14
                                        spacing: 12

                                        MatIcon {
                                            icon: UPower.onBattery ? "battery_std" : "battery_charging_full"
                                            size: 22
                                            color: Theme.accentInk
                                        }

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 2

                                            Text {
                                                text: `${Math.round((UPower.displayDevice?.percentage ?? 1.0) * 100)}%`
                                                font.family: Theme.fontMono
                                                font.pixelSize: 18
                                                font.weight: Font.Bold
                                                font.features: Theme.tabularFeatures
                                                color: Theme.text
                                            }

                                            Text {
                                                text: UPower.onBattery ? "On Battery" : "Plugged In"
                                                font.family: Theme.fontFamily
                                                font.pixelSize: 11
                                                color: Theme.subtext
                                            }
                                        }
                                    }
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 74
                                    radius: 12
                                    color: Theme.surfaceContainer

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.margins: 14
                                        spacing: 12

                                        MatIcon {
                                            icon: "memory"
                                            size: 22
                                            color: Theme.accentInk
                                        }

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 2

                                            Text {
                                                text: `${SysMonitor.cpuPercent}% · ${SysMonitor.tempC}°C`
                                                font.family: Theme.fontMono
                                                font.pixelSize: 18
                                                font.weight: Font.Bold
                                                font.features: Theme.tabularFeatures
                                                color: Theme.text
                                            }

                                            Text {
                                                text: `RAM ${SysMonitor.ramUsedGb}/${SysMonitor.ramTotalGb} GiB`
                                                font.family: Theme.fontFamily
                                                font.pixelSize: 11
                                                color: Theme.subtext
                                            }
                                        }
                                    }
                                }
                            }

                            SectionTitle {
                                title: "Power Profile"
                                meta: PowerService.activeProfile
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 46
                                radius: 10
                                color: Theme.surfaceContainer

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.margins: 4
                                    spacing: 4

                                    Repeater {
                                        model: [
                                            { id: "power-saver", label: "Power Saver", icon: "eco" },
                                            { id: "balanced", label: "Balanced", icon: "balance" },
                                            { id: "performance", label: "Performance", icon: "bolt" }
                                        ]

                                        Rectangle {
                                            required property var modelData
                                            readonly property bool active: PowerService.activeProfile === modelData.id
                                            Layout.fillWidth: true
                                            Layout.fillHeight: true
                                            radius: 7
                                            color: active
                                                ? Theme.accent
                                                : (profMa.containsMouse ? Theme.surfaceContainerHigh : Theme.surfaceContainer)
                                            Behavior on color { ColorAnimation { duration: 100 } }

                                            RowLayout {
                                                anchors.centerIn: parent
                                                spacing: 6

                                                MatIcon {
                                                    icon: modelData.icon
                                                    size: 15
                                                    fill: active ? 1.0 : 0.0
                                                    color: active ? Theme.accentOnFill : Theme.subtext
                                                }

                                                Text {
                                                    text: modelData.label
                                                    font.family: Theme.fontFamily
                                                    font.pixelSize: 11
                                                    font.weight: active ? Font.DemiBold : Font.Medium
                                                    color: active ? Theme.accentOnFill : Theme.text
                                                }
                                            }

                                            MouseArea {
                                                id: profMa
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: PowerService.setProfile(modelData.id)
                                            }
                                        }
                                    }
                                }
                            }

                            SectionTitle { title: "Display" }

                            GroupBlock {
                                SoraSliderRow {
                                    title: "Screen Brightness"
                                    subtitle: "Internal display backlight level"
                                    icon: "brightness_6"
                                    from: 1
                                    to: 100
                                    stepSize: 1
                                    unit: "%"
                                    value: Brightness.percentage
                                    onMoved: val => Brightness.setBrightness(val)
                                }
                            }

                            SectionTitle { title: "Quick Modes" }

                            GridLayout {
                                Layout.fillWidth: true
                                columns: 2
                                columnSpacing: 10
                                rowSpacing: 10

                                Repeater {
                                    model: [
                                        { key: "night", title: "Night Light", desc: "Warm 4500K color tint", icon: "nightlight" },
                                        { key: "dnd", title: "Do Not Disturb", desc: "Silence incoming alerts", icon: "notifications_off" },
                                        { key: "caffeine", title: "Keep Awake", desc: "Inhibit display idle sleep", icon: "coffee" },
                                        { key: "game", title: "Game Mode", desc: "Disable compositor blur & animations", icon: "sports_esports" }
                                    ]

                                    Rectangle {
                                        required property var modelData
                                        readonly property bool active: {
                                            if (modelData.key === "night") return Config.nightLightEnabled;
                                            if (modelData.key === "dnd") return Config.dndEnabled;
                                            if (modelData.key === "caffeine") return Config.caffeineEnabled;
                                            return Config.gameModeEnabled;
                                        }

                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 60
                                        radius: 12
                                        color: active
                                            ? Theme.accent
                                            : (modeMa.containsMouse ? Theme.surfaceContainerHigh : Theme.surfaceContainer)
                                        scale: modeMa.pressed ? 0.98 : 1.0
                                        Behavior on color { ColorAnimation { duration: 100 } }
                                        Behavior on scale { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 14
                                            anchors.rightMargin: 14
                                            spacing: 12

                                            MatIcon {
                                                icon: modelData.icon
                                                size: 18
                                                fill: active ? 1.0 : 0.0
                                                color: active ? Theme.accentOnFill : Theme.accentInk
                                            }

                                            ColumnLayout {
                                                Layout.fillWidth: true
                                                spacing: 2

                                                Text {
                                                    Layout.fillWidth: true
                                                    text: modelData.title
                                                    font.family: Theme.fontFamily
                                                    font.pixelSize: 12
                                                    font.weight: Font.DemiBold
                                                    color: active ? Theme.accentOnFill : Theme.text
                                                    elide: Text.ElideRight
                                                }

                                                Text {
                                                    Layout.fillWidth: true
                                                    text: modelData.desc
                                                    font.family: Theme.fontFamily
                                                    font.pixelSize: 10
                                                    color: active ? Theme.accentOnFill : Theme.subtext
                                                    elide: Text.ElideRight
                                                }
                                            }
                                        }

                                        MouseArea {
                                            id: modeMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                if (modelData.key === "night") Config.toggleNightLight();
                                                else if (modelData.key === "dnd") Config.dndEnabled = !Config.dndEnabled;
                                                else if (modelData.key === "caffeine") Config.toggleCaffeine();
                                                else Config.toggleGameMode();
                                            }
                                        }
                                    }
                                }
                            }

                            SectionTitle { title: "Session" }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 10

                                ActionButton {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 38
                                    icon: "lock"
                                    label: "Lock Screen"
                                    onTriggered: Config.lockScreen()
                                }

                                ActionButton {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 38
                                    icon: "power_settings_new"
                                    label: "Power Menu"
                                    onTriggered: {
                                        Config.settingsOpen = false;
                                        Config.powerMenuOpen = true;
                                    }
                                }
                            }
                        }

                        // ====================================================
                        // TAB 1: NETWORK & BLUETOOTH
                        // ====================================================
                        ColumnLayout {
                            visible: root.searchQuery.length === 0 && root.activeTab === 1
                            Layout.fillWidth: true
                            spacing: 14

                            SectionTitle { title: "Wireless Connectivity" }

                            GroupBlock {
                                SoraSwitchRow {
                                    title: "Wi-Fi"
                                    subtitle: Network.wifiEnabled
                                        ? (Network.isConnected ? `Connected to ${Network.ssid} (${Network.activeSignal}%)` : "Enabled — Not connected")
                                        : "Disabled"
                                    icon: "wifi"
                                    checked: Network.wifiEnabled
                                    onToggled: Network.toggleWifi()
                                }

                                SoraSwitchRow {
                                    title: "Airplane Mode"
                                    subtitle: "Disable Wi-Fi and Bluetooth radios"
                                    icon: "airplanemode_active"
                                    checked: Network.airplaneMode
                                    onToggled: Network.toggleAirplaneMode(Bluetooth.powered)
                                }

                                SettingRow {
                                    title: "Wi-Fi Networks"
                                    subtitle: "Choose a network, enter password or forget saved SSIDs"
                                    icon: "router"
                                    clickable: true
                                    onClicked: {
                                        Config.closeAllOverlays();
                                        Config.dashboardOpen = true;
                                        Config.dashboardPinned = true;
                                        Config.activeSubPanel = "wifi";
                                    }

                                    MatIcon { icon: "open_in_new"; size: 15; color: Theme.subtext }
                                }
                            }

                            SectionTitle { title: "Bluetooth" }

                            GroupBlock {
                                SoraSwitchRow {
                                    title: "Bluetooth Adapter"
                                    subtitle: Bluetooth.powered
                                        ? (Bluetooth.connectedDevice.length > 0 ? `Connected: ${Bluetooth.connectedDevice}` : "Powered on — No active device")
                                        : "Powered off"
                                    icon: "bluetooth"
                                    checked: Bluetooth.powered
                                    onToggled: Bluetooth.togglePower()
                                }

                                SettingRow {
                                    title: "Bluetooth Devices"
                                    subtitle: "Scan, pair, connect or manage saved devices"
                                    icon: "devices"
                                    clickable: true
                                    onClicked: {
                                        Config.closeAllOverlays();
                                        Config.dashboardOpen = true;
                                        Config.dashboardPinned = true;
                                        Config.activeSubPanel = "bluetooth";
                                    }

                                    MatIcon { icon: "open_in_new"; size: 15; color: Theme.subtext }
                                }
                            }
                        }

                        // ====================================================
                        // TAB 2: SOUND
                        // ====================================================
                        ColumnLayout {
                            visible: root.searchQuery.length === 0 && root.activeTab === 2
                            Layout.fillWidth: true
                            spacing: 14

                            SectionTitle { title: "Audio Levels" }

                            GroupBlock {
                                SoraSliderRow {
                                    title: "Output Volume"
                                    subtitle: AudioService.sink ? AudioService.nodeLabel(AudioService.sink) : "Default speaker"
                                    icon: AudioService.muted ? "volume_off" : "volume_up"
                                    from: 0
                                    to: 100
                                    stepSize: 2
                                    unit: "%"
                                    value: Math.round(AudioService.volume * 100)
                                    onMoved: val => AudioService.setVolume(val / 100.0)
                                }

                                SoraSwitchRow {
                                    title: "Mute Output"
                                    subtitle: "Silence audio playback"
                                    icon: "volume_mute"
                                    checked: AudioService.muted
                                    onToggled: AudioService.toggleMute()
                                }

                                SoraSliderRow {
                                    title: "Microphone Volume"
                                    subtitle: AudioService.source ? AudioService.nodeLabel(AudioService.source) : "Default input"
                                    icon: AudioService.micMuted ? "mic_off" : "mic"
                                    from: 0
                                    to: 100
                                    stepSize: 2
                                    unit: "%"
                                    value: Math.round(AudioService.micVolume * 100)
                                    onMoved: val => AudioService.setMicVolume(val / 100.0)
                                }

                                SoraSwitchRow {
                                    title: "Mute Microphone"
                                    subtitle: "Silence voice capture"
                                    icon: "mic_off"
                                    checked: AudioService.micMuted
                                    onToggled: AudioService.toggleMicMute()
                                }
                            }

                            SectionTitle {
                                visible: AudioService.sinks.length > 0
                                title: "Output Devices"
                            }

                            GroupBlock {
                                visible: AudioService.sinks.length > 0

                                Repeater {
                                    model: (root.searchQuery.length === 0 && root.activeTab === 2) ? AudioService.sinks : []

                                    SettingRow {
                                        required property var modelData
                                        readonly property bool isCurrent: AudioService.sink === modelData
                                        title: AudioService.nodeLabel(modelData)
                                        icon: isCurrent ? "radio_button_checked" : "radio_button_unchecked"
                                        iconColor: isCurrent ? Theme.accentInk : Theme.subtext
                                        activeHighlight: isCurrent
                                        clickable: true
                                        onClicked: AudioService.setDefaultSink(modelData)
                                    }
                                }
                            }

                            SectionTitle {
                                visible: AudioService.sources.length > 0
                                title: "Input Devices"
                            }

                            GroupBlock {
                                visible: AudioService.sources.length > 0

                                Repeater {
                                    model: (root.searchQuery.length === 0 && root.activeTab === 2) ? AudioService.sources : []

                                    SettingRow {
                                        required property var modelData
                                        readonly property bool isCurrent: AudioService.source === modelData
                                        title: AudioService.nodeLabel(modelData)
                                        icon: isCurrent ? "radio_button_checked" : "radio_button_unchecked"
                                        iconColor: isCurrent ? Theme.accentInk : Theme.subtext
                                        activeHighlight: isCurrent
                                        clickable: true
                                        onClicked: AudioService.setDefaultSource(modelData)
                                    }
                                }
                            }
                        }

                        // ====================================================
                        // TAB 3: PERSONALIZATION
                        // ====================================================
                        ColumnLayout {
                            visible: root.searchQuery.length === 0 && root.activeTab === 3
                            Layout.fillWidth: true
                            spacing: 14

                            SectionTitle {
                                title: "Appearance"
                                meta: Theme.isDarkMode ? "Night Charcoal" : "Warm Paper"
                            }

                            GroupBlock {
                                SettingRow {
                                    title: "Theme Mode"
                                    subtitle: "Switch between dark and light base surfaces across Sora"
                                    icon: Theme.isDarkMode ? "dark_mode" : "light_mode"
                                    iconColor: Theme.accentInk

                                    Rectangle {
                                        Layout.preferredWidth: 164
                                        Layout.preferredHeight: 32
                                        radius: 8
                                        color: Theme.surfaceContainerHigh

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.margins: 3
                                            spacing: 3

                                            Repeater {
                                                model: [
                                                    { dark: true, label: "Dark", icon: "dark_mode" },
                                                    { dark: false, label: "Light", icon: "light_mode" }
                                                ]

                                                Rectangle {
                                                    required property var modelData
                                                    readonly property bool active: Theme.isDarkMode === modelData.dark
                                                    Layout.fillWidth: true
                                                    Layout.fillHeight: true
                                                    radius: 6
                                                    color: active ? Theme.accent : Theme.surfaceContainerHigh

                                                    RowLayout {
                                                        anchors.centerIn: parent
                                                        spacing: 5

                                                        MatIcon {
                                                            icon: modelData.icon
                                                            size: 13
                                                            color: active ? Theme.accentOnFill : Theme.subtext
                                                        }

                                                        Text {
                                                            text: modelData.label
                                                            font.family: Theme.fontFamily
                                                            font.pixelSize: 11
                                                            font.weight: active ? Font.DemiBold : Font.Medium
                                                            color: active ? Theme.accentOnFill : Theme.text
                                                        }
                                                    }

                                                    MouseArea {
                                                        anchors.fill: parent
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: {
                                                            if (Theme.isDarkMode !== modelData.dark) {
                                                                ThemeEngine.toggleThemeMode();
                                                            }
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            SectionTitle {
                                title: "Wallpaper"
                                meta: ThemeEngine.wallpapers.length > 0 ? `${ThemeEngine.wallpapers.length} available` : ""
                            }

                            GroupBlock {
                                Item {
                                    Layout.fillWidth: true
                                    Layout.leftMargin: 14
                                    Layout.rightMargin: 14
                                    Layout.topMargin: 8
                                    Layout.bottomMargin: 8
                                    implicitHeight: 104

                                    RowLayout {
                                        anchors.fill: parent
                                        spacing: 14

                                        Rectangle {
                                            Layout.preferredWidth: 160
                                            Layout.preferredHeight: 90
                                            radius: 8
                                            color: Theme.surfaceContainerHigh
                                            clip: true

                                            Image {
                                                anchors.fill: parent
                                                source: Config.wallpaperPath.startsWith("file://")
                                                    ? Config.wallpaperPath
                                                    : `file://${Config.wallpaperPath}`
                                                fillMode: Image.PreserveAspectCrop
                                                asynchronous: true
                                            }
                                        }

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            Layout.fillHeight: true
                                            spacing: 4

                                            Text {
                                                Layout.fillWidth: true
                                                text: root.prettyWallpaperName(Config.wallpaperPath)
                                                font.family: Theme.fontFamily
                                                font.pixelSize: 15
                                                font.weight: Font.DemiBold
                                                color: Theme.text
                                                elide: Text.ElideRight
                                            }

                                            Text {
                                                Layout.fillWidth: true
                                                text: root.prettyWallpaperFolder(Config.wallpaperPath)
                                                font.family: Theme.fontMono
                                                font.pixelSize: 11
                                                color: Theme.subtext
                                                elide: Text.ElideMiddle
                                            }

                                            Text {
                                                Layout.fillWidth: true
                                                text: root.hasCustomAccent
                                                    ? "Using custom accent override"
                                                    : "Active source for matugen color extraction"
                                                font.family: Theme.fontFamily
                                                font.pixelSize: 11
                                                color: Theme.subtext
                                                elide: Text.ElideRight
                                            }

                                            Item { Layout.fillHeight: true }

                                            RowLayout {
                                                spacing: 8

                                                ActionButton {
                                                    icon: "photo_library"
                                                    label: "Change Wallpaper"
                                                    primary: true
                                                    onTriggered: Config.toggleWallpaperPicker()
                                                }

                                                ActionButton {
                                                    icon: "add_photo_alternate"
                                                    label: "Import"
                                                    onTriggered: {
                                                        Config.settingsOpen = false;
                                                        ThemeEngine.openImportDialog();
                                                    }
                                                }

                                                ActionButton {
                                                    icon: "folder_open"
                                                    label: "Folder"
                                                    onTriggered: {
                                                        Config.settingsOpen = false;
                                                        ThemeEngine.openFolderDialog();
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }

                                SoraSwitchRow {
                                    title: "Sora Wallpaper Layer"
                                    subtitle: "Render Sora's managed wallpaper behind top bar and desktop widgets"
                                    icon: "wallpaper"
                                    checked: Config.enableBackgroundLayer
                                    onToggled: Config.enableBackgroundLayer = !Config.enableBackgroundLayer
                                }
                            }

                            SectionTitle {
                                title: "Accent Palette"
                                meta: root.hasCustomAccent
                                    ? (root.isMonoCustom ? "Monochrome" : Theme.customAccent)
                                    : "Wallpaper Adaptive"
                            }

                            GroupBlock {
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Layout.leftMargin: 14
                                    Layout.rightMargin: 14
                                    Layout.topMargin: 8
                                    Layout.bottomMargin: 8
                                    spacing: 10

                                    RowLayout {
                                        Layout.fillWidth: true

                                        Text {
                                            Layout.fillWidth: true
                                            text: "Wallpaper-Derived Tones"
                                            font.family: Theme.fontFamily
                                            font.pixelSize: 12
                                            font.weight: Font.Medium
                                            color: Theme.text
                                        }

                                        Text {
                                            visible: root.hasCustomAccent
                                            text: "Reset adaptive"
                                            font.family: Theme.fontFamily
                                            font.pixelSize: 11
                                            font.weight: Font.Medium
                                            color: resetAdaptMa.containsMouse ? Theme.text : Theme.accentInk

                                            MouseArea {
                                                id: resetAdaptMa
                                                anchors.fill: parent
                                                anchors.margins: -4
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: ThemeEngine.useWallpaperAccent()
                                            }
                                        }
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 8

                                        Repeater {
                                            model: root.dynamicWallpaperSwatches

                                            Rectangle {
                                                id: wallSwatch
                                                required property var modelData
                                                readonly property bool isAuto: modelData.id === "auto"
                                                readonly property bool isNeutral: modelData.id === "neutral"
                                                readonly property bool isSelected: (isAuto && !root.hasCustomAccent)
                                                    || (isNeutral && root.isMonoCustom)
                                                    || (!isAuto && !isNeutral && Theme.customAccent.toLowerCase() === modelData.color.toString().toLowerCase())
                                                readonly property color chipTextCol: Theme.contrastRatio("#141715", modelData.color) >= Theme.contrastRatio("#F4F6F6", modelData.color)
                                                    ? "#141715"
                                                    : "#F4F6F6"

                                                Layout.fillWidth: true
                                                Layout.preferredHeight: 32
                                                radius: 8
                                                color: modelData.color

                                                RowLayout {
                                                    anchors.centerIn: parent
                                                    spacing: 5

                                                    MatIcon {
                                                        visible: wallSwatch.isSelected
                                                        icon: "check"
                                                        size: 14
                                                        color: wallSwatch.chipTextCol
                                                    }

                                                    Text {
                                                        text: wallSwatch.modelData.label
                                                        font.family: Theme.fontFamily
                                                        font.pixelSize: 11
                                                        font.weight: wallSwatch.isSelected ? Font.DemiBold : Font.Medium
                                                        color: wallSwatch.chipTextCol
                                                    }
                                                }

                                                MouseArea {
                                                    anchors.fill: parent
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        if (wallSwatch.isAuto) ThemeEngine.useWallpaperAccent();
                                                        else if (wallSwatch.isNeutral) ThemeEngine.resetToWhiteTheme();
                                                        else ThemeEngine.setCustomColor(wallSwatch.modelData.color.toString());
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        Layout.topMargin: 2
                                        spacing: 10

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 1

                                            Text {
                                                text: "Preset & Custom Accents"
                                                font.family: Theme.fontFamily
                                                font.pixelSize: 12
                                                font.weight: Font.Medium
                                                color: Theme.text
                                            }

                                            Text {
                                                text: "Override wallpaper tone with a fixed color"
                                                font.family: Theme.fontFamily
                                                font.pixelSize: 11
                                                color: Theme.subtext
                                            }
                                        }

                                        RowLayout {
                                            spacing: 6

                                            Repeater {
                                                model: root.presetAccents

                                                Rectangle {
                                                    id: presetChip
                                                    required property var modelData
                                                    readonly property bool selected: Theme.customAccent.toLowerCase() === modelData.hex.toLowerCase()
                                                    Layout.preferredWidth: 30
                                                    Layout.preferredHeight: 30
                                                    radius: 8
                                                    color: modelData.hex

                                                    MatIcon {
                                                        visible: presetChip.selected
                                                        anchors.centerIn: parent
                                                        icon: "check"
                                                        size: 15
                                                        color: "#141715"
                                                    }

                                                    MouseArea {
                                                        anchors.fill: parent
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: ThemeEngine.setCustomColor(presetChip.modelData.hex)
                                                    }
                                                }
                                            }

                                            ActionButton {
                                                icon: "colorize"
                                                label: "Custom..."
                                                onTriggered: {
                                                    Config.settingsOpen = false;
                                                    ThemeEngine.openColorDialog();
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // ====================================================
                        // TAB 4: SHELL & LAYOUT
                        // ====================================================
                        ColumnLayout {
                            visible: root.searchQuery.length === 0 && root.activeTab === 4
                            Layout.fillWidth: true
                            spacing: 14

                            SectionTitle {
                                title: "Top Bar & Screen Frame"
                                meta: `${Config.barHeight}px bar · ${Config.screenBorderSize}px frame`
                            }

                            GroupBlock {
                                SoraSliderRow {
                                    title: "Bar Opacity"
                                    subtitle: "Surface alpha for top bar and pills"
                                    icon: "opacity"
                                    from: 65
                                    to: 100
                                    stepSize: 1
                                    unit: "%"
                                    value: Math.round(Theme.barOpacity * 100)
                                    onMoved: val => Theme.barOpacity = val / 100.0
                                }

                                SoraSliderRow {
                                    title: "Bar Height"
                                    subtitle: "Vertical thickness of the top bar"
                                    icon: "height"
                                    from: 26
                                    to: 44
                                    stepSize: 1
                                    unit: " px"
                                    value: Config.barHeight
                                    onMoved: val => Config.barHeight = Math.round(val)
                                }

                                SoraSliderRow {
                                    title: "Bar Top Margin"
                                    subtitle: "Spacing above the top bar"
                                    icon: "vertical_align_top"
                                    from: 0
                                    to: 16
                                    stepSize: 1
                                    unit: " px"
                                    value: Config.barMarginTop
                                    onMoved: val => Config.barMarginTop = Math.round(val)
                                }

                                SoraSliderRow {
                                    title: "Screen Border Size"
                                    subtitle: "Outer frame thickness around the monitor"
                                    icon: "border_outer"
                                    from: 0
                                    to: 16
                                    stepSize: 1
                                    unit: " px"
                                    value: Config.screenBorderSize
                                    onMoved: val => Config.screenBorderSize = Math.round(val)
                                }

                                SoraSliderRow {
                                    title: "Screen Corner Radius"
                                    subtitle: "Inner corner curvature of the screen frame"
                                    icon: "rounded_corner"
                                    from: 0
                                    to: 28
                                    stepSize: 1
                                    unit: " px"
                                    value: Config.screenBorderRadius
                                    onMoved: val => Config.screenBorderRadius = Math.round(val)
                                }
                            }

                            SectionTitle { title: "Workspaces & Bottom Dock" }

                            GroupBlock {
                                SoraSliderRow {
                                    title: "Workspace Count"
                                    subtitle: "Number of workspaces shown in top bar"
                                    icon: "grid_view"
                                    from: 4
                                    to: 10
                                    stepSize: 1
                                    unit: ""
                                    value: Config.workspaceCount
                                    onMoved: val => Config.workspaceCount = Math.round(val)
                                }

                                SoraSwitchRow {
                                    title: "Kanji Workspace Labels"
                                    subtitle: "Display 一 二 三 numerals in workspace switcher"
                                    icon: "translate"
                                    checked: Config.useKanjiWorkspaces
                                    onToggled: Config.useKanjiWorkspaces = !Config.useKanjiWorkspaces
                                }

                                SoraSwitchRow {
                                    title: "Enable Bottom Dock"
                                    subtitle: "Floating application dock at bottom center"
                                    icon: "dock_to_bottom"
                                    checked: Config.enableDock
                                    onToggled: Config.enableDock = !Config.enableDock
                                }

                                SoraSwitchRow {
                                    visible: Config.enableDock
                                    title: "Pin Dock"
                                    subtitle: "Keep dock permanently visible instead of auto-hiding"
                                    icon: "push_pin"
                                    checked: Config.dockPinned
                                    onToggled: Config.dockPinned = !Config.dockPinned
                                }

                                SoraSwitchRow {
                                    visible: Config.enableDock
                                    title: "Allow Dock Over Fullscreen"
                                    subtitle: "Reveal dock when cursor touches bottom edge in fullscreen"
                                    icon: "fullscreen"
                                    checked: Config.dockFullscreenOverride
                                    onToggled: Config.dockFullscreenOverride = !Config.dockFullscreenOverride
                                }
                            }

                            SectionTitle { title: "Desktop Widgets" }

                            GroupBlock {
                                SettingRow {
                                    title: "Desktop Widgets"
                                    subtitle: "Configure active widgets and spatial placement preset"
                                    icon: "widgets"
                                    clickable: true
                                    onClicked: Config.toggleWidgetManager()

                                    MatIcon { icon: "chevron_right"; size: 16; color: Theme.subtext }
                                }
                            }
                        }

                        // ====================================================
                        // TAB 5: ABOUT & TOOLS
                        // ====================================================
                        ColumnLayout {
                            visible: root.searchQuery.length === 0 && root.activeTab === 5
                            Layout.fillWidth: true
                            spacing: 14

                            SectionTitle { title: "Hardware Telemetry" }

                            GroupBlock {
                                SettingRow {
                                    title: "Processor"
                                    subtitle: `${SysMonitor.cpuModel} · ${SysMonitor.cpuFreqGhz} GHz (${SysMonitor.tempC}°C)`
                                    icon: "memory"
                                }

                                SettingRow {
                                    title: "Memory"
                                    subtitle: `${SysMonitor.ramUsedGb} / ${SysMonitor.ramTotalGb} GiB (${SysMonitor.ramPercent}%)`
                                    icon: "storage"
                                }

                                SettingRow {
                                    title: "Graphics & Storage"
                                    subtitle: `${SysMonitor.igpuName} · SSD ${SysMonitor.ssdUsedGb}/${SysMonitor.ssdTotalGb} GiB`
                                    icon: "developer_board"
                                }
                            }

                            SectionTitle { title: "Shell Maintenance" }

                            GroupBlock {
                                SettingRow {
                                    title: "Clear Notification History"
                                    subtitle: Config.notifHistory.length > 0
                                        ? `${Config.notifHistory.length} stored notifications`
                                        : "No stored notifications"
                                    icon: "clear_all"
                                    clickable: Config.notifHistory.length > 0
                                    onClicked: Config.notifHistory = []

                                    MatIcon {
                                        visible: Config.notifHistory.length > 0
                                        icon: "chevron_right"
                                        size: 16
                                        color: Theme.subtext
                                    }
                                }

                                SettingRow {
                                    title: "Open Sora Config Folder"
                                    subtitle: "~/.config/quickshell/sora"
                                    icon: "folder_open"
                                    clickable: true
                                    onClicked: {
                                        Config.settingsOpen = false;
                                        Quickshell.execDetached(["xdg-open", `${Quickshell.env("HOME")}/.config/quickshell/sora`]);
                                    }

                                    MatIcon { icon: "open_in_new"; size: 15; color: Theme.subtext }
                                }

                                SettingRow {
                                    title: "Reload Quickshell"
                                    subtitle: "Restart shell QML instance"
                                    icon: "refresh"
                                    clickable: true
                                    onClicked: {
                                        Config.settingsOpen = false;
                                        Quickshell.reload(true);
                                    }

                                    MatIcon { icon: "chevron_right"; size: 16; color: Theme.subtext }
                                }

                                SettingRow {
                                    title: root.confirmReset ? "Click again to confirm reset" : "Reset Shell Settings"
                                    subtitle: "Restore default bar, dock, border & opacity"
                                    icon: "restart_alt"
                                    iconColor: Theme.urgentInk
                                    titleColor: Theme.urgentInk
                                    clickable: true
                                    onClicked: {
                                        if (!root.confirmReset) {
                                            root.confirmReset = true;
                                            resetConfirmTimer.restart();
                                        } else {
                                            resetConfirmTimer.stop();
                                            Config.resetShellSettings();
                                            root.confirmReset = false;
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
