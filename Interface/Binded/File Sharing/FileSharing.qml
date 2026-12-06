import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "../../../Backend"

Kit {
    id: root

    base: ({
        share_Show: true, share_Title: "FILE SHARING", share_FollowTheme: false, share_Inverted: false,
        share_Width: 0.56, share_Height: 0.66, share_TextSize: 13, share_ListWidth: 17,
        share_Port: 47800, share_Name: "", share_Root: "~", share_Folder: "~/Downloads", share_Hidden: false, share_Overwrite: false, share_Interval: 3000,
        share_Color: "Background", share_TextColor: "Text", share_ActiveColor: "Active"
    })

    readonly property bool themed: s("share_FollowTheme")
    readonly property bool flip: s("share_Inverted")
    readonly property color bg: themed ? shade("share_Color") : flip ? "#ffffff" : "#000000"
    readonly property color fg: themed ? shade("share_TextColor") : flip ? "#000000" : "#ffffff"
    readonly property color hi: themed ? shade("share_ActiveColor") : fg
    readonly property color line: Qt.rgba(fg.r, fg.g, fg.b, 0.22)
    readonly property color soft: Qt.rgba(fg.r, fg.g, fg.b, 0.1)
    readonly property real px: Math.max(9, s("share_TextSize"))
    readonly property real rowH: Math.round(px * 2.1)
    readonly property string dolphin: String(Quickshell.shellDir).replace(/\/+$/, "")
    readonly property string here: dolphin + "/Interface/Binded/File Sharing"
    readonly property string stateFile: dolphin + "/Data/Dynamic/share.json"
    readonly property int port: Math.max(1024, Math.min(65535, Math.round(s("share_Port"))))
    readonly property var common: ["--state", stateFile, "--port", String(port), "--name", String(s("share_Name")), "--hidden", s("share_Hidden") ? "1" : "0"]
    readonly property var serveCmd: ["python3", here + "/Share.py", "serve", "--root", String(s("share_Root"))].concat(common)
    readonly property string serveSig: s("share_Show") ? serveCmd.join("\n") : ""
    readonly property var arrows: ({ [Qt.Key_Up]: "up", [Qt.Key_Down]: "down", [Qt.Key_Left]: "left", [Qt.Key_Right]: "right", [Qt.Key_Tab]: "right", [Qt.Key_Backtab]: "left", [Qt.Key_Return]: "enter", [Qt.Key_Enter]: "enter", [Qt.Key_Space]: "space", [Qt.Key_Backspace]: "back" })
    readonly property bool busy: !!job && job.state === "run"

    property bool open: false
    property bool hopping: false
    property int room: 0
    property int epoch: 0
    property int keepW: 0
    property int keepH: 0
    property int nowW: 0
    property int nowH: 0
    property var me: ({ id: "", name: "", code: "", port: 0, addr: [] })
    property var peers: []
    property var found: []
    property string pick: ""
    property string want: ""
    property bool greeted: false
    property bool seeking: false
    property bool pairing: false
    property string pairNote: ""
    property bool sure: false
    property string localPath: ""
    property var localItems: []
    property var localSel: ({})
    property string localNote: ""
    property int localAt: 0
    property string remotePath: "/"
    property var remoteItems: []
    property var remoteSel: ({})
    property string remoteNote: ""
    property int remoteAt: 0
    property int peerAt: 0
    property string pane: "local"
    property bool keys: false
    property string kept: ""
    property var job: null

    signal blur()

    onServeSigChanged: { daemon.running = false; boot.restart() }
    Component.onCompleted: boot.restart()
    onOpenChanged: {
        if (open) { Hyprland.refreshToplevels(); return }
        tell({ cmd: "peers", away: true })
        if (hopping) return
        keepW = 0
        keepH = 0
        greeted = false
        keys = false
        sure = false
        pairNote = ""
        if (pick === "+") pick = ""
    }

    function shade(k) {
        const c = Qt.alpha(col(s(k)), 1)
        return flip ? Qt.rgba(1 - c.r, 1 - c.g, 1 - c.b, 1) : c
    }
    function peer(id) { return peers.find(p => p.id === id) ?? null }
    function up(path) {
        const p = String(path).replace(/\/+$/, ""), i = p.lastIndexOf("/")
        return i <= 0 ? "/" : p.slice(0, i)
    }
    function join(dir, name) { return (dir === "/" ? "" : String(dir).replace(/\/+$/, "")) + "/" + name }
    function bytes(n) {
        if (!(n > 0)) return "0 B"
        const unit = ["B", "KB", "MB", "GB", "TB"]
        let i = 0
        while (n >= 1024 && i < 4) { n /= 1024; i++ }
        return (i === 0 || n >= 100 ? Math.round(n) : n.toFixed(1)) + " " + unit[i]
    }
    function code(c) { const t = String(c ?? ""); return t.length === 6 ? t.slice(0, 3) + " " + t.slice(3) : t }
    function label(state) { return word(state === "online" ? "Connected" : state === "removed" ? "Removed on the other computer" : "Offline") }
    function tell(o) { if (helper.running) helper.write(JSON.stringify(o) + "\n") }
    function refresh() {
        tell({ cmd: "peers", away: !open })
        if (peer(pick)) { tell({ cmd: "ls", path: localPath }); tell({ cmd: "rls", id: pick, path: remotePath }) }
    }
    function heard(text) {
        let o = null
        try { o = JSON.parse(text) } catch (e) { return }
        if (!o || o.ev !== "serve") return
        if (o.ok) Faults.clear("share-serve")
        else Faults.raise("share-serve", "File Sharing cannot start", String(o.why ?? ""), "1. Open Snoopy Settings and go to Interface, then File Sharing.\n2. Change Port to another number, for example 47801.\n3. Set the same number on every computer that shares files.", "", "")
    }
    function got(text) {
        let o = null
        try { o = JSON.parse(text) } catch (e) { return }
        if (!o) return
        if (o.ev === "state") {
            const was = peer(pick)
            me = o.me ?? me
            peers = Array.isArray(o.peers) ? o.peers : []
            const now = peer(pick)
            if (want !== "" && peer(want)) { const w = want; want = ""; choose(w) }
            else if (pick !== "" && pick !== "+" && !now) pick = ""
            else if (pick === "" && peers.length > 0 && !greeted) choose(peers[0].id)
            else if (now && was && was.state !== "online" && now.state === "online") tell({ cmd: "rls", id: pick, path: remotePath })
            greeted = true
        } else if (o.ev === "found") {
            found = Array.isArray(o.list) ? o.list : []
            seeking = false
        } else if (o.ev === "pair") {
            pairing = false
            if (o.ok) { want = String(o.id ?? ""); pairNote = "" }
            else pairNote = String(o.why ?? "")
        } else if (o.ev === "ls") {
            if (o.side === "local") {
                localPath = String(o.path ?? "")
                localItems = Array.isArray(o.items) ? o.items : []
                localSel = ({})
                localNote = o.ok ? "" : String(o.why ?? "")
                localAt = 0
            } else if (o.id === pick) {
                remotePath = String(o.path ?? "/")
                remoteItems = Array.isArray(o.items) ? o.items : []
                remoteSel = ({})
                remoteNote = o.ok ? "" : String(o.why ?? "")
                remoteAt = 0
            }
            const sig = pick + "|" + localPath + "|" + remotePath
            if (o.ok && peer(pick) && localPath !== "" && sig !== kept) { kept = sig; tell({ cmd: "keep", id: pick, dir: localPath, remote: remotePath }) }
        } else if (o.ev === "job") {
            job = o
            if (o.state === "run") return
            if (peer(pick)) { tell({ cmd: "ls", path: localPath }); tell({ cmd: "rls", id: pick, path: remotePath }) }
            fade.restart()
        }
    }
    function choose(id) {
        const p = peer(id)
        if (!p) return
        pick = id
        pane = "local"
        sure = false
        remoteItems = []
        remoteSel = ({})
        remoteNote = ""
        remotePath = String(p.remote || "/")
        tell({ cmd: "ls", path: String(p.dir || "") })
        tell({ cmd: "rls", id: id, path: remotePath })
    }
    function addNew() {
        pick = "+"
        pairNote = ""
        seek()
    }
    function seek() {
        found = []
        seeking = true
        tell({ cmd: "find" })
    }
    function link(host, digits) {
        const m = String(host).trim().match(/^(.*?)(?::(\d+))?$/)
        pairing = true
        pairNote = ""
        tell({ cmd: "add", host: m[1], port: m[2] ? Number(m[2]) : port, code: String(digits) })
    }
    function remove(id) {
        sure = false
        tell({ cmd: "remove", id: id })
    }
    function go(side, path) {
        if (side === "local") tell({ cmd: "ls", path: path })
        else tell({ cmd: "rls", id: pick, path: path })
    }
    function mark(side, name) {
        const set = Object.assign({}, side === "local" ? localSel : remoteSel)
        if (set[name]) delete set[name]
        else set[name] = true
        if (side === "local") localSel = set
        else remoteSel = set
    }
    function all(side) {
        const list = side === "local" ? localItems : remoteItems, old = side === "local" ? localSel : remoteSel, set = {}
        if (Object.keys(old).length < list.length) for (const it of list) set[it.n] = true
        if (side === "local") localSel = set
        else remoteSel = set
    }
    function setAt(side, i) {
        if (side === "local") localAt = i
        else remoteAt = i
    }
    function copy() {
        const names = Object.keys(localSel), p = peer(pick)
        if (busy || !p || p.state !== "online" || !names.length) return
        job = { kind: "send", state: "run", name: "", at: 0, of: 0, done: 0, total: 0 }
        tell({ cmd: "send", id: pick, files: names.map(n => join(localPath, n)), to: remotePath, over: s("share_Overwrite") })
    }
    function download() {
        const names = Object.keys(remoteSel), p = peer(pick)
        if (busy || !p || p.state !== "online" || !names.length) return
        job = { kind: "get", state: "run", name: "", at: 0, of: 0, done: 0, total: 0 }
        tell({ cmd: "get", id: pick, files: names.map(n => join(remotePath, n)), to: localPath, over: s("share_Overwrite") })
    }
    function jobText() {
        const j = job
        if (!j) return ""
        if (j.state === "run") return word(j.kind === "send" ? "Copying" : "Downloading") + "  " + (j.at ?? 0) + " / " + (j.of ?? 0) + "  ·  " + bytes(j.done ?? 0) + " / " + bytes(j.total ?? 0) + (j.name ? "  ·  " + j.name : "")
        if (j.state === "done") return word("Done") + "  ·  " + (j.of ?? 0) + " " + word("files") + "  ·  " + bytes(j.total ?? 0)
        if (j.state === "stop") return word("Stopped")
        return word("Failed") + "  ·  " + word(String(j.note ?? ""))
    }
    function nav(k) {
        keys = true
        if (pick === "+") return
        const p = peer(pick)
        if (k === "left" || k === "right") {
            const order = p ? ["peers", "local", "remote"] : ["peers"], i = Math.max(0, order.indexOf(pane))
            pane = order[(i + (k === "right" ? 1 : order.length - 1)) % order.length]
            return
        }
        if (pane === "peers" || !p) {
            const n = peers.length + 1
            pane = "peers"
            if (k === "up" || k === "down") peerAt = (Math.min(peerAt, n - 1) + (k === "down" ? 1 : n - 1)) % n
            else if (k === "enter" || k === "space") { if (peerAt < peers.length) choose(peers[peerAt].id); else addNew() }
            return
        }
        const local = pane === "local", list = local ? localItems : remoteItems, n = list.length, at = Math.min(local ? localAt : remoteAt, Math.max(0, n - 1)), path = local ? localPath : remotePath
        if (k === "back") { go(pane, up(path)); return }
        if (!n) return
        if (k === "up" || k === "down") setAt(pane, (at + (k === "down" ? 1 : n - 1)) % n)
        else if (k === "enter" && list[at].d) go(pane, join(path, list[at].n))
        else mark(pane, list[at].n)
    }
    function spot() {
        const t = Hyprland.toplevels.values.find(h => h.title === "dolphin-share")
        return t?.workspace?.id ?? t?.lastIpcObject?.workspace?.id ?? room
    }
    function show() {
        room = Hyprland.focusedWorkspace?.id ?? 0
        epoch++
        open = true
    }
    function toggle() {
        if (!s("share_Show") || hop.running) return
        if (!open) return show()
        if (spot() === (Hyprland.focusedWorkspace?.id ?? 0)) { open = false; return }
        hopping = true
        keepW = nowW
        keepH = nowH
        open = false
        hop.restart()
    }
    function back() {
        if (pick === "+") pick = ""
        else open = false
    }

    Process {
        id: daemon
        stdout: SplitParser { onRead: data => root.heard(data) }
        onExited: (exitCode, exitStatus) => { if (root.serveSig !== "" && exitCode !== 2 && exitCode !== 3) again.restart() }
    }
    Process {
        id: helper
        running: root.s("share_Show") && (root.open || root.hopping || root.busy)
        stdinEnabled: true
        command: ["python3", root.here + "/Share.py", "panel", "--folder", String(root.s("share_Folder"))].concat(root.common)
        stdout: SplitParser { onRead: data => root.got(data) }
        onStarted: root.refresh()
        onExited: (exitCode, exitStatus) => { if (root.busy) root.job = { kind: root.job.kind, state: "fail", note: "The transfer stopped" } }
    }

    Timer { id: boot; interval: 400; onTriggered: if (root.serveSig !== "" && !daemon.running) { daemon.command = root.serveCmd; daemon.running = true } }
    Timer { id: again; interval: 5000; onTriggered: boot.restart() }
    Timer { id: hop; interval: 80; onTriggered: { root.hopping = false; root.show() } }
    Timer { id: fade; interval: 6000; onTriggered: if (root.job && root.job.state !== "run") root.job = null }
    Timer { id: unsure; interval: 3000; onTriggered: root.sure = false }
    Timer {
        interval: Math.max(1000, Math.min(10000, root.s("share_Interval")))
        running: root.open && helper.running
        repeat: true
        onTriggered: root.tell({ cmd: "peers" })
    }

    GlobalShortcut { appid: "share"; name: "toggle"; onPressed: root.toggle() }
    IpcHandler {
        target: "share"
        function toggle(): void { root.toggle() }
    }
    Connections {
        target: Reveal
        function onStage(name, on) {
            if (name !== "share" || !root.s("share_Show")) return
            if (on && !root.open) root.show()
            else if (!on && root.open) root.open = false
        }
    }

    component T: Text {
        color: root.fg
        font.family: root.font
        font.pixelSize: root.px
    }

    component Btn: Rectangle {
        id: btn
        property string label: ""
        property bool live: true
        property bool lit: false
        readonly property bool hot: live && (lit || btnArea.containsMouse)
        signal tapped()
        implicitWidth: Math.ceil(btnText.implicitWidth + root.px * 2.2)
        implicitHeight: Math.round(root.px * 2.4)
        color: hot ? root.fg : root.bg
        border.width: 1
        border.color: root.fg
        opacity: live ? 1 : 0.35
        T { id: btnText; anchors.centerIn: parent; text: btn.label; color: btn.hot ? root.bg : root.fg; font.bold: true }
        MouseArea { id: btnArea; anchors.fill: parent; hoverEnabled: true; onClicked: if (btn.live) btn.tapped() }
    }

    component Field: Rectangle {
        id: fd
        property alias text: fdIn.text
        property string hint: ""
        property int most: 64
        signal entered()
        function grab() { fdIn.forceActiveFocus() }
        implicitWidth: Math.round(root.px * 18)
        implicitHeight: Math.round(root.px * 2.4)
        color: "transparent"
        border.width: 1
        border.color: fdIn.activeFocus ? root.fg : root.line
        TextInput {
            id: fdIn
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            verticalAlignment: TextInput.AlignVCenter
            clip: true
            selectByMouse: true
            maximumLength: fd.most
            color: root.fg
            selectionColor: root.fg
            selectedTextColor: root.bg
            font.family: root.font
            font.pixelSize: root.px
            onAccepted: fd.entered()
            Keys.onEscapePressed: root.blur()
        }
        T { visible: fdIn.text === "" && fd.hint !== ""; x: 10; anchors.verticalCenter: parent.verticalCenter; text: fd.hint; opacity: 0.4 }
    }

    component Dot: Rectangle {
        property string mode: "offline"
        property color ink: root.fg
        width: Math.round(root.px * 0.7)
        height: width
        radius: width / 2
        color: mode === "online" ? ink : "transparent"
        border.width: 1
        border.color: ink
        opacity: mode === "removed" ? 0.4 : 1
    }

    component FilePane: Item {
        id: fp
        property string side: "local"
        property string title: ""
        property string path: ""
        property var items: []
        property var sel: ({})
        property string note: ""
        property int at: 0
        readonly property bool active: root.keys && root.pane === side
        readonly property bool rooted: path === "/" || path === ""
        readonly property int picked: Object.keys(sel).length
        onAtChanged: if (active) fpView.positionViewAtIndex(at, ListView.Contain)

        T { id: fpTitle; x: 14; y: 12; width: parent.width - 28; elide: Text.ElideRight; text: fp.title; font.pixelSize: root.px - 2; font.letterSpacing: 1.5; opacity: 0.5 }
        T { id: fpPath; x: 14; y: fpTitle.y + fpTitle.height + 4; width: parent.width - 28 - fpAll.width - 10; elide: Text.ElideLeft; text: fp.path; font.bold: true }
        T {
            id: fpAll
            anchors.right: parent.right
            anchors.rightMargin: 14
            y: fpPath.y
            visible: fp.items.length > 0
            text: root.word(fp.picked >= fp.items.length ? "Select none" : "Select all")
            font.pixelSize: root.px - 1
            opacity: fpAllArea.containsMouse ? 1 : 0.5
            MouseArea { id: fpAllArea; anchors.fill: parent; anchors.margins: -4; hoverEnabled: true; onClicked: root.all(fp.side) }
        }
        Rectangle { id: fpLine; y: fpPath.y + fpPath.height + 10; width: parent.width; height: 1; color: root.line }
        Rectangle {
            id: fpUp
            y: fpLine.y + 1
            width: parent.width
            height: fp.rooted ? 0 : root.rowH
            visible: !fp.rooted
            color: fpUpArea.containsMouse ? root.soft : "transparent"
            T { x: 14; anchors.verticalCenter: parent.verticalCenter; text: "↑  .."; opacity: 0.7 }
            MouseArea { id: fpUpArea; anchors.fill: parent; hoverEnabled: true; onClicked: { root.keys = false; root.pane = fp.side; root.go(fp.side, root.up(fp.path)) } }
        }
        ListView {
            id: fpView
            y: fpUp.y + fpUp.height
            width: parent.width - (fpBar.visible ? fpBar.width : 0)
            height: Math.max(0, parent.height - y)
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: fp.items
            delegate: Rectangle {
                id: fpRow
                required property var modelData
                required property int index
                readonly property bool on: fp.sel[modelData.n] === true
                readonly property bool cur: fp.active && fp.at === index
                readonly property color ink: on ? root.bg : root.fg
                width: fpView.width
                height: root.rowH
                color: on ? root.hi : fpRowArea.containsMouse ? root.soft : "transparent"
                border.width: cur ? 1 : 0
                border.color: ink
                Rectangle {
                    id: fpBox
                    x: 14
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.round(root.px * 0.9)
                    height: width
                    color: "transparent"
                    border.width: 1
                    border.color: fpRow.ink
                    opacity: fpRow.on ? 1 : 0.45
                    Rectangle { anchors.centerIn: parent; width: parent.width - 6; height: width; visible: fpRow.on; color: fpRow.ink }
                }
                Text {
                    id: fpSign
                    x: fpBox.x + fpBox.width + 10
                    width: Math.round(root.px * 1.4)
                    anchors.verticalCenter: parent.verticalCenter
                    horizontalAlignment: Text.AlignHCenter
                    text: root.glyph(fpRow.modelData.d ? "f07b" : "f15b")
                    font.family: root.iconFont
                    font.pixelSize: root.px
                    color: fpRow.ink
                    opacity: fpRow.modelData.d ? 1 : 0.55
                }
                T { x: fpSign.x + fpSign.width + 8; width: Math.max(0, fpSize.x - x - 10); anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideMiddle; text: fpRow.modelData.n; color: fpRow.ink; font.bold: fpRow.modelData.d === true }
                T { id: fpSize; anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; text: fpRow.modelData.d ? "" : root.bytes(fpRow.modelData.s); color: fpRow.ink; opacity: 0.6; font.pixelSize: root.px - 1 }
                MouseArea {
                    id: fpRowArea
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: m => {
                        root.keys = false
                        root.pane = fp.side
                        root.setAt(fp.side, fpRow.index)
                        if (fpRow.modelData.d && m.x > fpBox.x + fpBox.width + 6) root.go(fp.side, root.join(fp.path, fpRow.modelData.n))
                        else root.mark(fp.side, fpRow.modelData.n)
                    }
                }
            }
        }
        Scroller { view: fpView }
        Rectangle {
            id: fpBar
            visible: fpView.contentHeight > fpView.height + 1
            width: 4
            x: parent.width - width
            y: fpView.y + Math.round(fpView.visibleArea.yPosition * fpView.height)
            height: Math.max(root.rowH, Math.round(fpView.visibleArea.heightRatio * fpView.height))
            color: root.fg
            opacity: 0.5
        }
        T { visible: fp.items.length === 0; x: 14; y: fpView.y + Math.round(root.px * 0.6); width: parent.width - 28; wrapMode: Text.Wrap; text: fp.note !== "" ? root.word(fp.note) : root.word("This folder is empty"); opacity: 0.45 }
    }

    LazyLoader {
        active: root.open && root.s("share_Show")

        FloatingWindow {
            id: win
            property int mine: -1
            title: "dolphin-share"
            implicitWidth: Math.max(760, root.keepW > 0 ? root.keepW : Math.round((win.screen?.width ?? 1440) * root.s("share_Width")))
            implicitHeight: Math.max(460, root.keepH > 0 ? root.keepH : Math.round((win.screen?.height ?? 900) * root.s("share_Height")))
            color: root.bg
            Component.onCompleted: mine = root.epoch
            onVisibleChanged: if (!visible && mine === root.epoch && !root.hopping) root.open = false
            onWidthChanged: if (visible && width >= 760) root.nowW = Math.round(width)
            onHeightChanged: if (visible && height >= 460) root.nowH = Math.round(height)

            Item {
                id: face
                readonly property var p: root.peer(root.pick)
                readonly property bool live: !!p && p.state === "online"
                readonly property real headH: Math.round(root.px * 3.4)
                readonly property real sideW: Math.round(root.px * Math.max(12, root.s("share_ListWidth")))
                anchors.fill: parent
                focus: true
                Keys.onEscapePressed: root.back()
                Keys.onPressed: e => {
                    const k = root.arrows[e.key]
                    if (k) root.nav(k)
                    else if (e.key === Qt.Key_C) root.copy()
                    else if (e.key === Qt.Key_D) root.download()
                    else if (e.key === Qt.Key_N) root.addNew()
                    else if (e.key === Qt.Key_A && root.pane !== "peers") root.all(root.pane)
                    else return
                    e.accepted = true
                }
                Component.onCompleted: forceActiveFocus()
                Connections {
                    target: root
                    function onBlur() { face.forceActiveFocus() }
                }
                MouseArea { anchors.fill: parent; onPressed: face.forceActiveFocus() }

                Item {
                    id: head
                    width: parent.width
                    height: face.headH
                    T { x: 20; anchors.verticalCenter: parent.verticalCenter; text: root.word(root.s("share_Title")); font.pixelSize: root.px + 1; font.bold: true; font.letterSpacing: 2 }
                    T {
                        anchors.right: shut.left
                        anchors.rightMargin: 14
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.me.name + (root.me.addr?.length ? "  ·  " + root.me.addr[0] : "")
                        opacity: 0.5
                    }
                    Rectangle {
                        id: shut
                        width: parent.height
                        height: parent.height
                        x: parent.width - width
                        color: shutArea.containsMouse ? root.fg : "transparent"
                        Icon { anchors.centerIn: parent; source: "close"; size: root.px; color: shutArea.containsMouse ? root.bg : root.fg }
                        MouseArea { id: shutArea; anchors.fill: parent; hoverEnabled: true; onClicked: root.open = false }
                    }
                    Rectangle { y: parent.height - 1; width: parent.width; height: 1; color: root.line }
                }

                Item {
                    id: rail
                    y: face.headH
                    width: face.sideW
                    height: parent.height - y

                    T { id: sideTitle; x: 20; y: 14; text: root.word("COMPUTERS"); font.pixelSize: root.px - 2; font.letterSpacing: 1.5; opacity: 0.5 }
                    ListView {
                        id: roll
                        y: sideTitle.y + sideTitle.height + 8
                        width: parent.width
                        height: Math.max(0, plus.y - y)
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        model: root.peers
                        delegate: Rectangle {
                            id: mate
                            required property var modelData
                            required property int index
                            readonly property bool on: root.pick === modelData.id
                            readonly property bool cur: root.keys && root.pane === "peers" && root.peerAt === index
                            readonly property color ink: on ? root.bg : root.fg
                            width: roll.width
                            height: Math.round(root.rowH * 1.25)
                            color: on ? root.hi : mateArea.containsMouse ? root.soft : "transparent"
                            border.width: cur ? 1 : 0
                            border.color: ink
                            Dot { id: mateDot; x: 20; anchors.verticalCenter: parent.verticalCenter; mode: mate.modelData.state; ink: mate.ink }
                            T { x: mateDot.x + mateDot.width + 12; width: parent.width - x - 14; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideRight; text: mate.modelData.name; color: mate.ink; font.bold: true; opacity: mate.modelData.state === "online" || mate.on ? 1 : 0.6 }
                            MouseArea { id: mateArea; anchors.fill: parent; hoverEnabled: true; onClicked: { root.keys = false; root.peerAt = mate.index; root.choose(mate.modelData.id) } }
                        }
                    }
                    Scroller { view: roll }
                    T { visible: root.peers.length === 0; x: 20; y: roll.y + 4; width: parent.width - 34; wrapMode: Text.Wrap; text: root.word("No computer yet"); opacity: 0.4 }

                    Rectangle {
                        id: plus
                        readonly property bool on: root.pick === "+"
                        readonly property bool cur: root.keys && root.pane === "peers" && root.peerAt >= root.peers.length
                        readonly property color ink: on ? root.bg : root.fg
                        y: selfBox.y - height
                        width: parent.width
                        height: Math.round(root.rowH * 1.35)
                        color: on ? root.hi : plusArea.containsMouse ? root.soft : "transparent"
                        border.width: cur ? 1 : 0
                        border.color: ink
                        Rectangle { width: parent.width; height: 1; color: root.line; visible: !plus.on }
                        T { x: 20; anchors.verticalCenter: parent.verticalCenter; text: "+   " + root.word("Add new computer"); color: plus.ink; font.bold: true }
                        MouseArea { id: plusArea; anchors.fill: parent; hoverEnabled: true; onClicked: { root.keys = false; root.addNew() } }
                    }

                    Item {
                        id: selfBox
                        y: parent.height - height
                        width: parent.width
                        height: selfCol.height + 30
                        Rectangle { width: parent.width; height: 1; color: root.line }
                        Column {
                            id: selfCol
                            x: 20
                            y: 14
                            width: parent.width - 34
                            spacing: 3
                            T { text: root.word("THIS COMPUTER"); font.pixelSize: root.px - 2; font.letterSpacing: 1.5; opacity: 0.5 }
                            T { width: parent.width; elide: Text.ElideRight; text: root.me.name; font.bold: true }
                            T { width: parent.width; elide: Text.ElideRight; text: root.me.addr?.length ? root.me.addr.join("  ") : root.word("No network"); font.pixelSize: root.px - 1; opacity: 0.6 }
                            Item { width: 1; height: 6 }
                            T { text: root.word("CODE"); font.pixelSize: root.px - 2; font.letterSpacing: 1.5; opacity: 0.5 }
                            T { text: root.code(root.me.code); font.pixelSize: root.px + 9; font.bold: true; font.letterSpacing: 2 }
                        }
                    }
                }
                Rectangle { x: face.sideW; y: face.headH; width: 1; height: parent.height - y; color: root.line }

                Item {
                    id: main
                    x: face.sideW + 1
                    y: face.headH
                    width: parent.width - x
                    height: parent.height - y

                    T {
                        visible: root.pick === ""
                        anchors.centerIn: parent
                        width: Math.min(parent.width - 60, Math.round(root.px * 34))
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.Wrap
                        lineHeight: 1.3
                        text: root.peers.length ? root.word("Pick a computer on the left.") : root.word("Add a computer to share files with it.")
                        opacity: 0.45
                    }

                    Column {
                        id: joinCol
                        visible: root.pick === "+"
                        x: 30
                        y: 26
                        width: Math.min(parent.width - 60, Math.round(root.px * 44))
                        spacing: Math.round(root.px * 1.1)
                        onVisibleChanged: if (visible) { digits.text = ""; address.text = "" }

                        T { text: root.word("ADD NEW COMPUTER"); font.pixelSize: root.px + 1; font.bold: true; font.letterSpacing: 2 }
                        T { width: parent.width; wrapMode: Text.Wrap; lineHeight: 1.35; opacity: 0.7; text: root.word("1. Open File Sharing on the other computer.") + "\n" + root.word("2. Type the code that it shows, here.") + "\n" + root.word("Each computer then lists the other one.") }
                        Item {
                            width: parent.width
                            height: Math.round(root.px * 2.4)
                            T { anchors.verticalCenter: parent.verticalCenter; text: root.word("FOUND ON THIS NETWORK"); font.pixelSize: root.px - 2; font.letterSpacing: 1.5; opacity: 0.5 }
                            Btn { anchors.right: parent.right; label: root.word("Search again"); live: !root.seeking; onTapped: root.seek() }
                        }
                        Column {
                            width: parent.width
                            Repeater {
                                model: root.found
                                Rectangle {
                                    id: hit
                                    required property var modelData
                                    readonly property string where: modelData.host + (modelData.port !== root.port ? ":" + modelData.port : "")
                                    readonly property bool on: address.text === where
                                    width: joinCol.width
                                    height: Math.round(root.rowH * 1.2)
                                    color: on ? root.hi : hitArea.containsMouse ? root.soft : "transparent"
                                    T { x: 12; anchors.verticalCenter: parent.verticalCenter; text: hit.modelData.name; color: hit.on ? root.bg : root.fg; font.bold: true }
                                    T { anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; text: hit.where; color: hit.on ? root.bg : root.fg; opacity: 0.7 }
                                    MouseArea { id: hitArea; anchors.fill: parent; hoverEnabled: true; onClicked: { address.text = hit.where; digits.grab() } }
                                }
                            }
                            T { visible: root.found.length === 0; width: parent.width; wrapMode: Text.Wrap; opacity: 0.45; text: root.word(root.seeking ? "Searching…" : "No computer found. Type the address of the other computer.") }
                        }
                        Row {
                            spacing: 12
                            T { width: Math.round(root.px * 6); anchors.verticalCenter: parent.verticalCenter; text: root.word("Address") }
                            Field { id: address; hint: "192.168.1.20"; onEntered: digits.grab() }
                        }
                        Row {
                            spacing: 12
                            T { width: Math.round(root.px * 6); anchors.verticalCenter: parent.verticalCenter; text: root.word("Code") }
                            Field { id: digits; hint: root.word("6 digits"); most: 7; implicitWidth: Math.round(root.px * 9); onEntered: if (goBtn.live) goBtn.tapped() }
                        }
                        Row {
                            spacing: 14
                            Btn {
                                id: goBtn
                                label: root.word(root.pairing ? "Connecting…" : "Connect")
                                live: !root.pairing && address.text.trim() !== "" && digits.text.replace(/\D/g, "").length === 6
                                onTapped: root.link(address.text, digits.text.replace(/\D/g, ""))
                            }
                            T { anchors.verticalCenter: parent.verticalCenter; width: Math.max(0, joinCol.width - goBtn.width - 14); wrapMode: Text.Wrap; text: root.word(root.pairNote) }
                        }
                    }

                    Item {
                        id: desk
                        visible: !!face.p
                        anchors.fill: parent

                        Item {
                            id: crown
                            width: parent.width
                            height: Math.round(root.px * 4)
                            Dot { id: crownDot; x: 16; anchors.verticalCenter: parent.verticalCenter; mode: face.p ? face.p.state : "offline" }
                            T { id: crownName; x: crownDot.x + crownDot.width + 12; anchors.verticalCenter: parent.verticalCenter; text: face.p ? face.p.name : ""; font.pixelSize: root.px + 3; font.bold: true }
                            T { x: crownName.x + crownName.width + 14; width: Math.max(0, drop.x - x - 14); anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideRight; text: face.p ? root.label(face.p.state) + "  ·  " + face.p.host : ""; opacity: 0.5 }
                            Btn {
                                id: drop
                                anchors.right: parent.right
                                anchors.rightMargin: 14
                                anchors.verticalCenter: parent.verticalCenter
                                label: root.word(root.sure ? "Click again to remove" : "Remove")
                                lit: root.sure
                                onTapped: {
                                    if (root.sure) { root.remove(root.pick); return }
                                    root.sure = true
                                    unsure.restart()
                                }
                            }
                            Rectangle { y: parent.height - 1; width: parent.width; height: 1; color: root.line }
                        }

                        FilePane {
                            id: paneA
                            y: crown.height
                            width: Math.floor((parent.width - 1) / 2)
                            height: Math.max(0, foot.y - y)
                            side: "local"
                            title: root.word("THIS COMPUTER")
                            path: root.localPath
                            items: root.localItems
                            sel: root.localSel
                            note: root.localNote
                            at: root.localAt
                        }
                        Rectangle { x: paneA.width; y: crown.height; width: 1; height: Math.max(0, foot.y - y); color: root.line }
                        FilePane {
                            id: paneB
                            x: paneA.width + 1
                            y: crown.height
                            width: parent.width - x
                            height: paneA.height
                            side: "remote"
                            title: face.p ? String(face.p.name).toUpperCase() : ""
                            path: root.remotePath
                            items: face.live ? root.remoteItems : []
                            sel: root.remoteSel
                            note: !face.p || face.live ? root.remoteNote : face.p.state === "removed" ? "The other computer removed this computer. Remove it here, then add it again." : "This computer is offline. Dolphin must run on it, with File Sharing on."
                            at: root.remoteAt
                        }

                        Item {
                            id: foot
                            y: parent.height - height
                            width: parent.width
                            height: Math.round(root.px * 4) + (root.job ? Math.round(root.px * 2.8) : 0)
                            Rectangle { width: parent.width; height: 1; color: root.line }
                            Btn {
                                x: 14
                                y: Math.round(root.px * 0.8)
                                label: root.word("Copy files") + "  →" + (paneA.picked ? "   " + paneA.picked : "")
                                live: paneA.picked > 0 && face.live && !root.busy
                                onTapped: root.copy()
                            }
                            Btn {
                                x: paneB.x + 14
                                y: Math.round(root.px * 0.8)
                                label: "←  " + root.word("Download files") + (paneB.picked ? "   " + paneB.picked : "")
                                live: paneB.picked > 0 && face.live && !root.busy
                                onTapped: root.download()
                            }
                            Item {
                                visible: !!root.job
                                x: 14
                                y: Math.round(root.px * 4)
                                width: parent.width - 28
                                height: Math.round(root.px * 2.2)
                                T { width: parent.width - (halt.visible ? halt.width + 12 : 0); elide: Text.ElideMiddle; text: root.jobText(); opacity: 0.8 }
                                Rectangle { y: parent.height - 3; width: parent.width - (halt.visible ? halt.width + 12 : 0); height: 2; color: root.line }
                                Rectangle {
                                    y: parent.height - 3
                                    height: 2
                                    color: root.fg
                                    width: !root.job ? 0 : Math.round((parent.width - (halt.visible ? halt.width + 12 : 0)) * (root.job.state === "done" ? 1 : root.job.total > 0 ? Math.min(1, root.job.done / root.job.total) : 0))
                                }
                                Btn { id: halt; visible: root.busy; anchors.right: parent.right; y: -Math.round(root.px * 0.5); label: root.word("Stop"); onTapped: root.tell({ cmd: "stop" }) }
                            }
                        }
                    }
                }
            }
        }
    }
}
