import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "../../../Backend"

Kit {
    id: root

    required property var bar
    required property var panel

    base: ({
        updater_Show: true, updater_Corner: "bottom-right", updater_IconSize: 0.022, updater_TextSize: 13,
        updater_Width: 0.26, updater_Height: 0.5, updater_MinWidth: 30, updater_MinHeight: 22, updater_Color: "#000000", updater_TextColor: "#ffffff", updater_AlertColor: "#ff3b3b",
        updater_HoverColor: "#ffffff", updater_HoverFill: "#000000", updater_HoverBorder: "#ffffff", updater_HoverTime: 120, updater_Margin: 8,
        updater_FixWidth: 0.32, updater_ChangeColor: "#00ff00", updater_AutoFix: true, updater_AutoSetup: true, updater_Notify: true, updater_Fixed: [],
        updater_Delay: 3000, updater_Interval: 0, updater_Ignored: [], updater_Carry: ["kitty", "rofi", "hypr/hypridle.conf"], updater_SplashTheme: "custom", updater_SplashOnShutdown: false, updater_Terminal: "kitty -e"
    })

    readonly property string script: decodeURIComponent(Qt.resolvedUrl("Check.sh").toString().replace(/^file:\/\//, ""))
    readonly property string home: script.replace(/(\/[^\/]+){4}$/, "")
    readonly property var ignored: s("updater_Ignored")
    readonly property var all: (crash === "" ? [] : [{ id: "reload", title: "Dolphin could not reload", detail: crash, steps: "1. Read the file name and line number in the message.\n2. Open that file and fix the line.\n3. Save. Dolphin reloads by itself.", tag: "", cmd: "" }]).concat(Faults.list).concat(issues)
    readonly property var live: all.filter(i => !ignored.includes(i.id))
    readonly property bool alert: live.length > 0
    readonly property var apart: ["pkg-apps", "pkg-apps-aur", "hyprai-model"]
    readonly property var ready: live.filter(i => i.cmd !== "" && !apart.includes(i.id))
    readonly property string watch: ["widget_NetworkInterface", "dolphin_TextFont", "dolphin_IconFont", "dolphin_Background", "dolphin_Lockscreen", "dolphin_ThemeBackground",
        "greeter_Avatar", "lockscreen_Pam", "touchpad_Show", "widget_NetworkShow", "widget_BluetoothShow", "widget_BatteryShow", "widget_BrightnessShow",
        "widget_KeyboardShow", "widget_NightShow", "widget_NotificationShow", "system_Mode"].map(k => String(cfg?.[k])).join("|")
    property var issues: []
    property string crash: ""
    property var target: null
    property int pick: 0
    property bool checked: false
    property bool open: false
    property bool keyed: false
    property string wide: ""
    property int sel: 0
    property int over: -1
    property bool fresh: false
    property bool greet: false
    property var tried: []

    onWatchChanged: if (checked) soon.restart()
    onFreshChanged: if (fresh && checked) heal()
    onOpenChanged: { over = -1; keyed = false; target = null; if (open) check() }

    function check() { if (!scan.running) scan.running = true }
    function take(text) {
        const lines = text.split("\n").filter(l => l !== "")
        if (lines[lines.length - 1] !== "@ok") return
        issues = lines.slice(0, -1).map(l => {
            const p = l.split("\t")
            return { id: p[0] ?? "", title: p[1] ?? "", detail: (p[2] ?? "").replace(/\\n/g, "\n"), steps: (p[3] ?? "").replace(/\\n/g, "\n"), tag: p[4] ?? "", cmd: p[5] ?? "" }
        }).filter(i => i.id !== "")
        checked = true
        const keep = ignored.filter(id => all.some(i => i.id === id))
        if (keep.length !== ignored.length) save("updater_Ignored", keep)
        if (sel >= live.length) sel = Math.max(0, live.length - 1)
        if (target && target.id !== "@all" && !live.some(i => i.id === target.id)) target = null
        heal()
    }
    function pair(i) {
        const at = i.cmd.indexOf("="), raw = i.cmd.slice(at + 1)
        let v = raw
        try { v = JSON.parse(raw) } catch (e) {}
        return [i.cmd.slice(4, at), v]
    }
    function heal() {
        const done = fresh ? [] : s("updater_Fixed")
        const quick = s("updater_AutoFix") ? live.filter(i => i.cmd.startsWith("set:") && !done.includes(i.id) && !tried.includes(i.id)) : []
        if (quick.length) {
            tried = tried.concat(quick.map(i => i.id))
            for (const i of quick) { const kv = pair(i); save(kv[0], kv[1]) }
            save("updater_Fixed", done.concat(quick.map(i => i.id)))
            if (s("updater_Notify")) Quickshell.execDetached(["notify-send", "-a", "Dolphin", word("Settings changed to fit this computer") + ": " + quick.length, quick.map(i => "· " + i.title).join("\n")])
            soon.restart()
            return
        }
        if (greet && open) {
            greet = false
            if (ready.length) mendAll(true)
            return
        }
        if (!fresh) return
        fresh = false
        if (s("updater_Fixed").length) save("updater_Fixed", [])
        Quickshell.execDetached(["sh", "-c", "cat /etc/machine-id > \"$1\"", "census", home + "/Data/Dynamic/machine"])
        if (!s("updater_AutoSetup") || !ready.length) return
        if (open) { mendAll(true); return }
        greet = true
        open = true
    }
    function ignore(id) { if (!ignored.includes(id)) save("updater_Ignored", ignored.concat([id])) }
    function ignoreAll() {
        if (live.length) save("updater_Ignored", ignored.concat(live.map(i => i.id)))
        open = false
    }
    function fix(i) {
        if (!i || !i.cmd || act.running) return
        if (i.cmd.startsWith("set:")) {
            const kv = pair(i)
            save(kv[0], kv[1])
            soon.restart()
            return
        }
        act.command = i.cmd.startsWith("term:") ? ["sh", "-c", String(s("updater_Terminal") || "kitty -e") + " sh -c 'sh -c \"$1\"; printf \"\\n%s \" \"$2\"; read x' sh \"$1\" \"$2\"", "sh", i.cmd.slice(5), word("Done. Press Enter to close.")] : ["sh", "-c", i.cmd]
        act.running = true
    }
    function step(d) {
        const n = live.length
        keyed = true
        if (n) sel = (sel + d + n) % n
    }
    function flip(id) { wide = wide === id ? "" : id }
    function mend(i) { if (i) { pick = 0; target = i } }
    function mendAll(first) {
        if (!ready.length) return
        const q = t => "'" + String(t).replace(/'/g, "'\\''") + "'"
        mend({ id: "@all", title: word(first === true ? "Set up this computer" : "Fix all") + " (" + ready.length + ")", detail: ready.map(i => "- " + i.title).join("\n"),
            steps: "Opens a terminal and applies every fix in this list, one after another. It asks for your password once.", tag: "Changes System",
            cmd: "term:sh " + q(home + "/Install.sh") + " fix " + ignored.map(q).join(" ") })
    }
    function confirm() { const i = target; target = null; if (i && i.tag !== "") fix(i) }

    Connections {
        target: Quickshell
        function onReloadFailed(error) { root.crash = "The files on disk have a mistake, so Dolphin kept running the last working version.\n" + String(error).replace(/qs:@\/qs\//g, "").trim() }
    }

    GlobalShortcut { appid: "updater"; name: "toggle"; onPressed: root.open = !root.open }
    Connections {
        target: Reveal
        function onStage(name, on) { if (name === "updater") root.open = on }
    }

    IpcHandler {
        target: "updater"
        function check(): void { root.check() }
        function toggle(): void { root.open = !root.open }
    }

    Process {
        id: scan
        command: ["sh", root.script, root.home]
        stdout: StdioCollector {
            onStreamFinished: root.take(text)
        }
    }
    Process { id: act; onExited: root.check() }
    Process {
        id: census
        running: true
        command: ["sh", "-c", "a=$(cat /etc/machine-id 2>/dev/null); b=$(cat \"$1\" 2>/dev/null); [ -n \"$a\" ] && [ \"$a\" != \"$b\" ] && echo new; true", "census", root.home + "/Data/Dynamic/machine"]
        stdout: StdioCollector { onStreamFinished: root.fresh = text.trim() === "new" }
    }
    readonly property string confDir: Quickshell.env("XDG_CONFIG_HOME") || String(Quickshell.env("HOME") ?? "") + "/.config"
    Process {
        id: mirror
        running: true
        command: ["sh", "-c", "keep() {\n[ -e \"$1\" ] || return 0\nif [ -e \"$2\" ]; then\ndiff -rq \"$1\" \"$2\" >/dev/null 2>&1 && return 0\nr=$(find \"$2\" -type f -printf '%T@ %p\\n' | sort -n | tail -n 1 | cut -d' ' -f2-)\n[ -n \"$r\" ] && [ -z \"$(find \"$1\" -type f -newer \"$r\" -print -quit)\" ] && return 0\nfi\nmkdir -p \"$(dirname \"$2\")\" && cp -rT \"$1\" \"$2\"\n}\ngrep -qsF \"$3\" \"$1\" && { [ ! -e \"$2\" ] || [ \"$1\" -nt \"$2\" ]; } && ! cmp -s \"$1\" \"$2\" && cp -f \"$1\" \"$2\"\nc=\"$4\"\no=\"$5\"\ncase \"$6\" in \"\"|*/*|*..*) ;; *) keep \"/usr/share/plymouth/themes/$6\" \"$7/$6\" ;; esac\nshift 7\nfor n do\ncase \"$n\" in \"\"|/*|*..*) continue ;; esac\nkeep \"$c/$n\" \"$o/$n\"\ndone\ntrue", "mirror", root.confDir + "/hypr/hyprland.lua", root.home + "/hyprland.lua", root.home.replace(/^.*\//, "") + "/Dolphin.qml", root.confDir, root.home + "/config", String(root.s("updater_SplashTheme") ?? ""), root.home + "/system/plymouth"].concat((root.s("updater_Carry") ?? []).map(n => String(n)))
    }
    Connections {
        target: Hyprland
        function onRawEvent(event) { if (event.name === "configreloaded" && !mirror.running) mirror.running = true }
    }
    Timer { id: soon; interval: 1500; onTriggered: root.check() }
    Timer { interval: Math.max(500, root.s("updater_Delay")); running: true; onTriggered: root.check() }
    Timer { interval: Math.max(1, root.s("updater_Interval")) * 60000; repeat: true; running: root.s("updater_Interval") > 0; onTriggered: root.check() }

    LazyLoader {
        active: root.s("updater_Show") && (root.alert || root.open)

        PanelWindow {
            id: win
            readonly property color fg: root.col(root.s("updater_TextColor"))
            readonly property color bg: root.col(root.s("updater_Color"))
            readonly property real px: Math.max(8, root.s("updater_TextSize"))
            readonly property real rowH: Math.round(px * 2)
            readonly property real ink: Math.round(height * root.s("updater_IconSize") / 2) * 2
            readonly property string corner: String(root.s("updater_Corner"))
            readonly property bool atLeft: corner.indexOf("left") >= 0
            readonly property bool atTop: corner.indexOf("top") >= 0
            readonly property real barIn: Math.round(root.bar.shown * root.bar.present * (root.bar.gap + root.bar.thick))
            readonly property real inL: root.bar.pos === "left" ? barIn : 0
            readonly property real inR: root.bar.pos === "right" ? barIn : 0
            readonly property real inT: root.bar.pos === "top" ? barIn : 0
            readonly property real inB: root.bar.pos === "bottom" ? barIn : 0
            readonly property real edge: Math.max(0, Math.round(root.s("updater_Margin")))
            readonly property real homeX: atLeft ? inL + edge : width - badge.width - inR - edge
            readonly property real homeY: atTop ? inT + edge : height - badge.height - inB - edge
            readonly property rect pa: root.panel.area
            readonly property bool hit: pa.width > 0 && homeX < pa.x + pa.width && homeX + badge.width > pa.x && homeY < pa.y + pa.height && homeY + badge.height > pa.y
            readonly property bool roomLeft: pa.x - badge.width - edge >= 0

            function fitX(v, w) { return Math.round(Math.max(0, Math.min(width - w, v))) }
            function fitY(v, h) { return Math.round(Math.max(0, Math.min(height - h, v))) }

            screen: root.bar.screen
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "dolphin-updater"
            WlrLayershell.keyboardFocus: root.open && (inside.hovered || within.hovered) ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            color: "transparent"
            mask: Region { item: root.open ? box : badge; Region { item: hole } }

            Item {
                id: face
                anchors.fill: parent
                opacity: Reveal.glass
                focus: true
                Keys.onPressed: e => {
                    if (root.target) {
                        if (e.key === Qt.Key_Escape) root.target = null
                        else if (e.key === Qt.Key_Left || e.key === Qt.Key_Right) { root.keyed = true; if (root.target.tag !== "") root.pick = 1 - root.pick }
                        else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { if (root.keyed && root.pick === 1 && root.target.tag !== "") root.confirm(); else root.target = null }
                        else return
                        e.accepted = true
                        return
                    }
                    if (e.key === Qt.Key_Escape) root.open = false
                    else if (e.key === Qt.Key_Right) { root.keyed = true; root.mend(root.live[root.sel]) }
                    else if (e.key === Qt.Key_Up) root.step(-1)
                    else if (e.key === Qt.Key_Down) root.step(1)
                    else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { const i = root.live[root.sel]; if (i) { root.keyed = true; root.flip(i.id) } }
                    else return
                    e.accepted = true
                }
                Connections { target: root; function onOpenChanged() { if (root.open) face.forceActiveFocus() } }
                Component.onCompleted: if (root.open) forceActiveFocus()

                Item {
                    id: badge
                    readonly property color warn: root.col(root.s("updater_AlertColor"))
                    readonly property bool hot: tap.containsMouse
                    readonly property color mark: hot ? root.col(root.s("updater_HoverColor")) : warn
                    readonly property int time: Motion.span(Math.max(0, root.s("updater_HoverTime")))
                    readonly property real thin: Math.max(2, Math.round(width * 0.05) * 2)
                    readonly property real stem: Math.round(width * 0.3)
                    readonly property real space: Math.max(2, Math.round(thin * 0.9))
                    readonly property real headY: Math.round((height - stem - space - thin) / 2)
                    visible: root.alert && !root.open
                    width: Math.max(20, Math.round(win.ink * 0.75) * 2)
                    height: width
                    x: win.fitX(win.hit && win.roomLeft ? win.pa.x - width - win.edge : win.homeX, width)
                    y: win.fitY(win.hit && !win.roomLeft ? win.pa.y - height - win.edge : win.homeY, height)

                    Rectangle {
                        anchors.fill: parent
                        radius: width / 2
                        antialiasing: true
                        color: badge.hot ? root.col(root.s("updater_HoverFill")) : "transparent"
                        border.width: Math.max(2, Math.round(width / 18))
                        border.color: badge.hot ? root.col(root.s("updater_HoverBorder")) : badge.warn
                        Behavior on color { ColorAnimation { duration: badge.time } }
                        Behavior on border.color { ColorAnimation { duration: badge.time } }
                    }
                    Rectangle {
                        x: (badge.width - badge.thin) / 2
                        y: badge.headY
                        width: badge.thin
                        height: badge.stem
                        radius: badge.thin / 2
                        antialiasing: true
                        color: badge.mark
                        Behavior on color { ColorAnimation { duration: badge.time } }
                    }
                    Rectangle {
                        x: (badge.width - badge.thin) / 2
                        y: badge.headY + badge.stem + badge.space
                        width: badge.thin
                        height: badge.thin
                        radius: badge.thin / 2
                        antialiasing: true
                        color: badge.mark
                        Behavior on color { ColorAnimation { duration: badge.time } }
                    }
                    MouseArea { id: tap; anchors.fill: parent; hoverEnabled: true; onClicked: root.open = true }
                }

                Rectangle {
                    id: box
                    visible: root.open
                    width: Math.min(win.width, Math.max(Math.round(win.px * root.s("updater_MinWidth")), Math.round(win.width * root.s("updater_Width"))))
                    height: Math.min(win.height, Math.max(Math.round(win.px * root.s("updater_MinHeight")), Math.round(win.height * root.s("updater_Height"))))
                    x: win.fitX(win.atLeft ? win.inL : win.width - width - win.inR, width)
                    y: win.fitY(win.atTop ? win.inT : win.height - height - win.inB, height)
                    color: win.bg
                    border.width: 1
                    border.color: win.fg

                    HoverHandler { id: inside; onHoveredChanged: if (hovered) face.forceActiveFocus() }
                    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; hoverEnabled: true; onPositionChanged: root.keyed = false }

                    Rectangle {
                        id: head
                        x: 1
                        y: 1
                        width: box.width - 2
                        height: Math.round(win.px * 2.2)
                        color: win.fg

                        Text {
                            x: 10
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.word("Issues") + " (" + root.live.length + ")"
                            font.family: root.font
                            font.bold: true
                            font.pixelSize: win.px
                            color: win.bg
                        }
                        Rectangle {
                            width: parent.height
                            height: parent.height
                            x: parent.width - width
                            color: shut.containsMouse ? win.bg : win.fg
                            Icon { anchors.centerIn: parent; source: "close"; size: win.px; color: shut.containsMouse ? win.fg : win.bg }
                            MouseArea { id: shut; anchors.fill: parent; hoverEnabled: true; onClicked: root.open = false }
                        }
                    }

                    Text {
                        x: 30
                        y: list.y + Math.round((win.rowH - height) / 2)
                        visible: root.live.length === 0
                        text: root.word(scan.running && !root.checked ? "Checking…" : "No issues")
                        font.family: root.font
                        font.pixelSize: win.px
                        color: win.fg
                        opacity: 0.4
                    }

                    ListView {
                        id: list
                        x: 1
                        y: head.y + head.height
                        width: box.width - 2 - (thumb.visible ? thumb.width : 0)
                        height: foot.y - y
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        model: root.live
                        currentIndex: root.sel
                        onCurrentIndexChanged: if (root.keyed) positionViewAtIndex(currentIndex, ListView.Contain)

                        delegate: Column {
                            id: row
                            required property var modelData
                            required property int index
                            readonly property bool wide: root.wide === modelData.id
                            readonly property bool hot: wide || root.over === index || (root.keyed && root.sel === index)
                            width: list.width

                            Rectangle {
                                width: parent.width
                                height: win.rowH
                                color: row.hot ? win.fg : "transparent"

                                Text {
                                    x: 10
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: root.glyph("f054")
                                    rotation: row.wide ? 90 : 0
                                    font.family: root.iconFont
                                    font.pixelSize: Math.round(win.px * 0.7)
                                    color: row.hot ? win.bg : win.fg
                                }
                                Text {
                                    x: 30
                                    width: parent.width - 40
                                    anchors.verticalCenter: parent.verticalCenter
                                    elide: Text.ElideRight
                                    text: row.modelData.title
                                    font.family: root.font
                                    font.bold: true
                                    font.pixelSize: win.px
                                    color: row.hot ? win.bg : win.fg
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    onEntered: { root.keyed = false; root.over = row.index }
                                    onExited: if (root.over === row.index) root.over = -1
                                    onClicked: { root.sel = row.index; root.flip(row.modelData.id) }
                                }
                            }

                            Item {
                                visible: row.wide
                                width: parent.width
                                height: more.height + 18

                                Rectangle { x: 14; y: 2; width: 1; height: parent.height - 10; color: win.fg; opacity: 0.3 }
                                Column {
                                    id: more
                                    x: 30
                                    y: 6
                                    width: parent.width - 44
                                    spacing: 10

                                    Text {
                                        width: parent.width
                                        wrapMode: Text.Wrap
                                        text: row.modelData.detail
                                        font.family: root.font
                                        font.pixelSize: win.px
                                        color: win.fg
                                        opacity: 0.75
                                    }
                                    Flow {
                                        width: parent.width
                                        spacing: 8
                                        Chip {
                                            label: root.word("Ignore")
                                            family: root.font
                                            size: win.px
                                            fg: win.fg
                                            bg: win.bg
                                            onTapped: root.ignore(row.modelData.id)
                                        }
                                        Chip {
                                            label: root.word("Fix")
                                            family: root.font
                                            size: win.px
                                            fg: win.fg
                                            bg: win.bg
                                            onTapped: root.mend(row.modelData)
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Scroller { view: list }

                    Rectangle {
                        id: thumb
                        visible: list.contentHeight > list.height + 1
                        width: 6
                        x: box.width - 1 - width
                        y: list.y + Math.round(list.visibleArea.yPosition * list.height)
                        height: Math.max(win.rowH, Math.round(list.visibleArea.heightRatio * list.height))
                        color: win.fg
                    }

                    Rectangle {
                        id: foot
                        x: 1
                        y: box.height - height - 1
                        width: box.width - 2
                        height: footFlow.height + 20
                        color: win.bg

                        Rectangle { width: parent.width; height: 1; color: win.fg }
                        Flow {
                            id: footFlow
                            x: 10
                            y: 10
                            width: parent.width - 20
                            spacing: 8
                            Chip {
                                label: root.word("Fix all")
                                family: root.font
                                size: win.px
                                fg: win.fg
                                bg: win.bg
                                live: root.ready.length > 0 && !act.running
                                onTapped: root.mendAll()
                            }
                            Chip {
                                label: root.word("Ignore all")
                                family: root.font
                                size: win.px
                                fg: win.fg
                                bg: win.bg
                                live: root.live.length > 0
                                onTapped: root.ignoreAll()
                            }
                            Chip {
                                label: root.word("Check again")
                                family: root.font
                                size: win.px
                                fg: win.fg
                                bg: win.bg
                                live: !scan.running
                                onTapped: root.check()
                            }
                        }
                    }
                }

                Item {
                    id: hole
                    readonly property bool shown: root.target !== null
                    readonly property bool auto: shown && root.target.tag !== ""
                    readonly property real fixed: cap.height + band.height + choice.height + 46
                    width: shown ? Math.max(0, Math.min(win.width - 16, Math.max(Math.round(win.px * 32), Math.round(win.width * root.s("updater_FixWidth"))))) : 0
                    height: shown ? Math.max(0, Math.min(win.height - 16, fixed + sheet.height)) : 0
                    x: Math.round((win.width - width) / 2)
                    y: Math.round((win.height - height) / 2)

                    Rectangle {
                        anchors.fill: parent
                        visible: hole.shown
                        clip: true
                        color: win.bg
                        border.width: 1
                        border.color: win.fg

                        HoverHandler { id: within; onHoveredChanged: if (hovered) face.forceActiveFocus() }
                        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; hoverEnabled: true; onPositionChanged: root.keyed = false }

                        Rectangle {
                            id: cap
                            x: 1
                            y: 1
                            width: parent.width - 2
                            height: Math.round(win.px * 2.2)
                            color: win.fg

                            Text {
                                x: 10
                                anchors.verticalCenter: parent.verticalCenter
                                text: root.word("Error Fix")
                                font.family: root.font
                                font.bold: true
                                font.pixelSize: win.px
                                color: win.bg
                            }
                            Rectangle {
                                width: parent.height
                                height: parent.height
                                x: parent.width - width
                                color: away.containsMouse ? win.bg : win.fg
                                Icon { anchors.centerIn: parent; source: "close"; size: win.px; color: away.containsMouse ? win.fg : win.bg }
                                MouseArea { id: away; anchors.fill: parent; hoverEnabled: true; onClicked: root.target = null }
                            }
                        }

                        Rectangle {
                            id: band
                            x: 1
                            y: cap.y + cap.height
                            width: parent.width - 2
                            height: hole.auto ? cap.height : 0
                            visible: hole.auto
                            color: root.col(root.s("updater_ChangeColor"))

                            Text {
                                x: 10
                                width: parent.width - 20
                                anchors.verticalCenter: parent.verticalCenter
                                elide: Text.ElideRight
                                text: root.word(root.target?.tag ?? "")
                                font.family: root.font
                                font.bold: true
                                font.pixelSize: win.px
                                color: win.bg
                            }
                        }

                        Flickable {
                            id: page
                            x: 16
                            y: band.y + band.height + 16
                            width: parent.width - 32
                            height: Math.max(0, choice.y - y - 14)
                            contentHeight: sheet.height
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds

                            Column {
                                id: sheet
                                width: page.width
                                spacing: 14

                                Text {
                                    width: parent.width
                                    wrapMode: Text.Wrap
                                    text: root.target?.title ?? ""
                                    font.family: root.font
                                    font.bold: true
                                    font.pixelSize: win.px
                                    color: win.fg
                                }
                                Text {
                                    width: parent.width
                                    wrapMode: Text.Wrap
                                    maximumLineCount: 10
                                    elide: Text.ElideRight
                                    lineHeight: 1.25
                                    text: root.target?.detail ?? ""
                                    font.family: root.font
                                    font.pixelSize: win.px
                                    color: win.fg
                                    opacity: 0.75
                                }
                                Text {
                                    width: parent.width
                                    wrapMode: Text.Wrap
                                    lineHeight: 1.25
                                    text: root.target?.steps ?? ""
                                    font.family: root.font
                                    font.pixelSize: win.px
                                    color: win.fg
                                }
                            }
                        }
                        Scroller { view: page }

                        Row {
                            id: choice
                            x: 16
                            y: parent.height - height - 16
                            spacing: 8
                            Chip {
                                visible: hole.auto
                                label: root.word("Confirm")
                                family: root.font
                                size: win.px
                                fg: win.fg
                                bg: win.bg
                                live: !act.running
                                lit: root.keyed && root.pick === 1
                                onTapped: root.confirm()
                            }
                            Chip {
                                label: root.word("Cancel")
                                family: root.font
                                size: win.px
                                fg: win.fg
                                bg: win.bg
                                lit: root.keyed && (root.pick === 0 || !hole.auto)
                                onTapped: root.target = null
                            }
                        }
                    }
                }
            }
        }
    }
}
