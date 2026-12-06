import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "../../../Backend"

Kit {
    id: root

    base: ({
        connections_Show: true, connections_Title: "NETWORK CONNECTIONS", connections_FollowTheme: false, connections_Inverted: false,
        connections_Width: 0.6, connections_Height: 0.72, connections_TextSize: 13, connections_ListWidth: 15, connections_Interval: 2500,
        connections_Sections: [
            { Key: "Internet", Icon: "f0ac" }, { Key: "Bluetooth", Icon: "f294" }, { Key: "Network", Icon: "f0e8" }, { Key: "Devices", Icon: "f287" },
            { Key: "Power", Icon: "f1e6" }, { Key: "Displays", Icon: "f108" }, { Key: "Storage", Icon: "f0a0" }, { Key: "Sessions", Icon: "f120" }
        ],
        connections_Graph: true, connections_History: 60, connections_Tab: "All",
        connections_Color: "Background", connections_TextColor: "Text", connections_ActiveColor: "Active", connections_DownColor: "#9ece6a", connections_UpColor: "#f7768e"
    })

    readonly property bool themed: s("connections_FollowTheme")
    readonly property bool flip: s("connections_Inverted")
    readonly property color bg: themed ? shade("connections_Color") : flip ? "#ffffff" : "#000000"
    readonly property color tx: themed ? shade("connections_TextColor") : flip ? "#000000" : "#ffffff"
    readonly property color hi: themed ? shade("connections_ActiveColor") : tx
    readonly property color fall: themed ? shade("connections_DownColor") : tx
    readonly property color rise: themed ? shade("connections_UpColor") : tx
    readonly property color line: Qt.rgba(tx.r, tx.g, tx.b, 0.22)
    readonly property color soft: Qt.rgba(tx.r, tx.g, tx.b, 0.1)
    readonly property real px: Math.max(9, s("connections_TextSize"))
    readonly property real rowH: Math.round(px * 2.1)
    readonly property real colMem: Math.round(px * 6.5)
    readonly property real colRate: Math.round(px * 8.8)
    readonly property real colAge: Math.round(px * 5.6)
    readonly property string here: String(Quickshell.shellDir).replace(/\/+$/, "") + "/Interface/Binded/Network Connections"
    readonly property var arrows: ({ [Qt.Key_Up]: "up", [Qt.Key_Down]: "down", [Qt.Key_Left]: "left", [Qt.Key_Right]: "right", [Qt.Key_Return]: "enter", [Qt.Key_Enter]: "enter", [Qt.Key_Space]: "enter" })
    readonly property string sectionSig: JSON.stringify(s("connections_Sections"))
    readonly property var sections: shape(sectionSig)
    readonly property var tabs: ["All"].concat(sections.map(e => e.key))
    readonly property string tab: tabs.includes(String(s("connections_Tab"))) ? String(s("connections_Tab")) : "All"
    readonly property var listed: tab === "All" ? sections : sections.filter(e => e.key === tab)
    readonly property int total: { tick; storeRev; return sections.reduce((a, e) => a + (stores[e.key] ? stores[e.key].count : 0), 0) }
    readonly property real memory: { tick; storeRev; return sections.reduce((a, e) => a + (stores[e.key] ? stores[e.key].mem : 0), 0) }
    readonly property var net: store("Internet") ?? store("Network")
    readonly property real down: net ? net.rxRate : 0
    readonly property real up: net ? net.txRate : 0

    property bool open: false
    property bool hopping: false
    property bool polled: false
    property int room: 0
    property int epoch: 0
    property int keepW: 0
    property int keepH: 0
    property int nowW: 0
    property int nowH: 0
    property string hostName: "computer"
    property string error: ""
    property var stores: ({})
    property int storeRev: 0
    property var buffer: []
    property real lastPoll: 0
    property int clock: 0
    property int tick: 0
    property var history: []
    property var cur: null
    property bool keys: false

    signal bring(var item)

    onOpenChanged: {
        if (open) { Hyprland.refreshToplevels(); return }
        if (hopping) return
        keepW = 0
        keepH = 0
        reset()
    }

    function shade(k) {
        const c = Qt.alpha(col(s(k)), 1)
        return flip ? Qt.rgba(1 - c.r, 1 - c.g, 1 - c.b, 1) : c
    }
    function shape(sig) {
        let list = []
        try { list = JSON.parse(sig) } catch (e) {}
        const out = [], seen = {}
        for (const e of list) {
            const k = String(e?.Key ?? "")
            if (k === "" || seen[k]) continue
            seen[k] = true
            out.push({ key: k, icon: String(e?.Icon ?? "") })
        }
        return out
    }
    function store(k) { storeRev; return stores[k] ?? null }
    function count(k) {
        tick
        storeRev
        return k === "All" ? total : stores[k] ? stores[k].count : 0
    }

    function reset() {
        for (const e of sections) {
            const st = stores[e.key]
            if (!st) continue
            st.items.clear()
            st.count = 0
            st.mem = 0
            st.rxRate = 0
            st.txRate = 0
        }
        buffer = []
        history = []
        cur = null
        keys = false
        lastPoll = 0
        polled = false
        error = ""
    }

    function poll() {
        if (pollProc.running) return
        buffer = []
        pollProc.running = true
    }

    function apply(code) {
        const lines = buffer
        buffer = []
        polled = true
        if (!lines.length) {
            error = word("No data. Network Connections needs bash and Collect.sh.") + " (" + code + ")"
            return
        }
        error = ""
        const now = Date.now(), first = lastPoll === 0, dt = first ? 0 : (now - lastPoll) / 1000
        lastPoll = now
        clock = Math.floor(now / 1000)
        const seen = {}
        for (const line of lines) {
            const f = line.split("\t")
            const st = stores[f[0]]
            if (f.length < 10 || !st) continue
            if (!seen[f[0]]) seen[f[0]] = {}
            seen[f[0]][f[1]] = true
            take(st.items, f, dt, first)
        }
        for (const e of sections) if (stores[e.key]) sweep(stores[e.key], seen[e.key] || {})
        const link = stores.Internet ?? stores.Network
        if (link && !first) history = history.concat([[link.rxRate, link.txRate]]).slice(-Math.max(10, Math.round(s("connections_History"))))
        tick++
    }

    function take(m, f, dt, first) {
        const uid = f[1], mem = Number(f[4]) || 0, rx = Number(f[5]) || 0, tx = Number(f[6]) || 0, since = Number(f[7]) || 0, sub = Number(f[10]) || 0
        for (let k = 0; k < m.count; k++) {
            const o = m.get(k)
            if (o.uid !== uid) continue
            m.set(k, {
                name: f[2], summary: f[3], mem: mem, rx: rx, tx: tx,
                rxRate: dt > 0 && rx >= o.rx ? (rx - o.rx) / dt : 0,
                txRate: dt > 0 && tx >= o.tx ? (tx - o.tx) / dt : 0,
                since: since || o.since, rate: f[8], details: f[9], sub: sub, gone: false
            })
            return
        }
        m.append({
            uid: uid, name: f[2], summary: f[3], mem: mem, rx: rx, tx: tx, rxRate: 0, txRate: 0,
            since: since || (first ? 0 : clock), rate: f[8], details: f[9], sub: sub, open: false, gone: false
        })
    }

    function sweep(st, seen) {
        const m = st.items
        let n = 0, mem = 0, rx = 0, tx = 0
        for (let k = m.count - 1; k >= 0; k--) {
            const o = m.get(k)
            if (seen[o.uid]) { n++; mem += o.mem; rx += o.rxRate; tx += o.txRate }
            else if (o.gone) m.remove(k)
            else m.setProperty(k, "gone", true)
        }
        st.count = n
        st.mem = mem
        st.rxRate = rx
        st.txRate = tx
    }

    function label(name, sub) { return sub > 0 ? name + " (" + sub + ")" : name }

    function fields(o) {
        const out = []
        if (!o) return out
        const counted = o.rx > 0 || o.tx > 0 || o.rxRate > 0 || o.txRate > 0
        out.push(["Overview"])
        out.push(["ID", o.uid.replace(/^[a-z]+:/, "")])
        out.push(["Connected for", ago(o.since)])
        if (o.rate) out.push(["Speed", o.rate])
        out.push(["Memory", memText(o.mem)])
        out.push(["Traffic"])
        if (counted) {
            out.push(["Download", speed(o.rxRate)])
            out.push(["Upload", speed(o.txRate)])
            out.push(["Received", bytes(o.rx)])
            out.push(["Sent", bytes(o.tx)])
        } else out.push(["Bandwidth", word("not measurable for this connection")])
        const extra = o.details.split("\x1f").filter(p => p.indexOf("=") > 0 && p[0] !== "@")
        if (extra.length) out.push(["Details"])
        for (const p of extra) {
            const i = p.indexOf("=")
            out.push([p.slice(0, i), p.slice(i + 1)])
        }
        return out
    }

    function procs(o) {
        if (!o) return []
        const raw = o.details.split("\x1f").find(p => p.startsWith("@procs="))
        if (!raw) return []
        return raw.slice(7).split("\x1e").map(r => {
            const f = r.split("\x1d")
            return { pid: f[0], name: f[1] + (f[2] ? " · " + f[2] : ""), mem: Number(f[3]) || 0, threads: f[4] || "–", since: Number(f[5]) || 0, socks: f[6] || "0" }
        }).sort((a, b) => b.mem - a.mem)
    }

    function bytes(n) {
        if (!(n > 0)) return "0 B"
        const unit = ["B", "KB", "MB", "GB", "TB"]
        let i = 0
        while (n >= 1024 && i < 4) { n /= 1024; i++ }
        return (i === 0 || n >= 100 ? Math.round(n) : n.toFixed(1)) + " " + unit[i]
    }
    function memText(kb) { return kb > 0 ? bytes(kb * 1024) : "–" }
    function speed(b) { return bytes(b) + "/s" }
    function ago(since) {
        if (!(since > 0)) return "–"
        const v = Math.max(0, clock - since), d = Math.floor(v / 86400), h = Math.floor(v % 86400 / 3600), m = Math.floor(v % 3600 / 60)
        return d ? d + "d " + h + "h" : h ? h + "h " + m + "m" : m ? m + "m " + v % 60 + "s" : v + "s"
    }
    function level(b) { return Math.min(1, Math.log(1 + Math.max(0, b) / 1024) / 9) }

    function spot() {
        const t = Hyprland.toplevels.values.find(h => h.title === "dolphin-connections")
        return t?.workspace?.id ?? t?.lastIpcObject?.workspace?.id ?? room
    }
    function show() {
        room = Hyprland.focusedWorkspace?.id ?? 0
        epoch++
        open = true
    }
    function toggle() {
        if (!s("connections_Show") || hop.running) return
        if (!open) return show()
        if (spot() === (Hyprland.focusedWorkspace?.id ?? 0)) { open = false; return }
        hopping = true
        keepW = nowW
        keepH = nowH
        open = false
        hop.restart()
    }
    function at(section, uid) { return keys && cur !== null && cur.section === section && cur.uid === uid }
    function turn(way) {
        const n = tabs.length
        cur = null
        save("connections_Tab", tabs[(tabs.indexOf(tab) + way + n) % n])
    }
    function nav(k) {
        const list = []
        for (const e of listed) {
            const st = stores[e.key]
            if (!st) continue
            for (let i = 0; i < st.items.count; i++) {
                const o = st.items.get(i)
                if (!o.gone) list.push({ section: e.key, uid: o.uid, index: i })
            }
        }
        const n = list.length
        keys = true
        if (!n) return
        let i = cur ? list.findIndex(o => o.section === cur.section && o.uid === cur.uid) : -1
        if (k === "up" || k === "down" || i < 0) i = i < 0 ? 0 : (i + (k === "down" ? 1 : n - 1)) % n
        else {
            const st = stores[list[i].section], o = st.items.get(list[i].index)
            if (k === "enter" || (k === "right") !== o.open) st.items.setProperty(list[i].index, "open", k === "enter" ? !o.open : k === "right")
        }
        cur = list[i]
    }

    Instantiator {
        model: root.sections
        delegate: QtObject {
            id: shelf
            required property var modelData
            readonly property string key: modelData.key
            property int count: 0
            property real mem: 0
            property real rxRate: 0
            property real txRate: 0
            readonly property ListModel items: ListModel {}
            Component.onCompleted: { root.stores[key] = shelf; root.storeRev++ }
            Component.onDestruction: if (root.stores[key] === shelf) { delete root.stores[key]; root.storeRev++ }
        }
    }

    FileView {
        path: "/etc/hostname"
        blockLoading: true
        printErrors: false
        onLoaded: { const h = text().trim(); if (h) root.hostName = h }
    }

    Process {
        id: pollProc
        command: ["bash", root.here + "/Collect.sh"].concat(root.sections.map(e => e.key))
        stdout: SplitParser { onRead: data => root.buffer.push(data) }
        onExited: (exitCode, exitStatus) => { if (root.open) root.apply(exitCode) }
    }

    Timer {
        interval: Math.max(500, root.s("connections_Interval"))
        running: root.open
        repeat: true
        triggeredOnStart: true
        onTriggered: root.poll()
    }

    Timer { id: hop; interval: 80; onTriggered: { root.hopping = false; root.show() } }

    GlobalShortcut { appid: "connections"; name: "toggle"; onPressed: root.toggle() }

    IpcHandler {
        target: "connections"
        function toggle(): void { root.toggle() }
    }
    Connections {
        target: Reveal
        function onStage(name, on) {
            if (name !== "connections" || !root.s("connections_Show")) return
            if (on && !root.open) root.show()
            else if (!on && root.open) root.open = false
        }
    }

    component T: Text {
        color: root.tx
        font.family: root.font
        font.pixelSize: root.px
    }

    component Cap: T {
        font.pixelSize: root.px - 2
        font.letterSpacing: 1.5
        opacity: 0.5
    }

    component Stat: Item {
        id: stt
        property string label: ""
        property string value: ""
        property string mark: ""
        property color ink: root.tx
        width: Math.max(Math.round(root.px * 9.5), sttCol.implicitWidth + Math.round(root.px * 2.6))
        Column {
            id: sttCol
            x: Math.round(root.px * 1.3)
            anchors.verticalCenter: parent.verticalCenter
            spacing: 4
            Cap { text: (stt.mark !== "" ? stt.mark + "  " : "") + root.word(stt.label).toUpperCase(); color: stt.ink }
            T { text: stt.value; font.pixelSize: root.px + 7; font.bold: true }
        }
        Rectangle { x: parent.width - 1; width: 1; height: parent.height; color: root.line }
    }

    component FieldList: Column {
        id: fl
        property var rows: []
        property real keyWidth: Math.round(root.px * 11.5)
        spacing: 3
        Repeater {
            model: fl.rows
            Item {
                id: fr
                required property var modelData
                readonly property bool head: modelData.length === 1
                width: fl.width
                height: head ? frHead.implicitHeight + 14 : Math.max(frKey.implicitHeight, frVal.implicitHeight)
                Cap { id: frHead; visible: fr.head; y: 10; text: fr.head ? root.word(fr.modelData[0]).toUpperCase() : "" }
                T { id: frKey; visible: !fr.head; width: fl.keyWidth; elide: Text.ElideRight; text: fr.head ? "" : root.word(fr.modelData[0]); opacity: 0.55 }
                T { id: frVal; visible: !fr.head; x: fl.keyWidth + 10; width: Math.max(0, fl.width - x); wrapMode: Text.Wrap; text: fr.head ? "" : fr.modelData[1] }
            }
        }
    }

    component ProcBox: Column {
        id: pb
        property var list: []
        readonly property real colPid: Math.round(root.px * 5)
        readonly property real colNum: Math.round(root.px * 5.4)
        visible: list.length > 0
        spacing: 0

        Item {
            width: pb.width
            height: root.rowH + 10
            Cap { y: 10; text: root.word("Processes").toUpperCase() + "  " + pb.list.length }
        }
        Item {
            width: pb.width
            height: root.rowH
            T { width: pb.colPid; anchors.verticalCenter: parent.verticalCenter; text: "PID"; opacity: 0.55 }
            T { x: 12 + pb.colPid; anchors.verticalCenter: parent.verticalCenter; text: root.word("Process"); opacity: 0.55 }
            Row {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 12
                T { width: root.colMem; horizontalAlignment: Text.AlignRight; text: root.word("Memory"); opacity: 0.55 }
                T { width: pb.colNum; horizontalAlignment: Text.AlignRight; text: root.word("Threads"); opacity: 0.55 }
                T { width: pb.colNum; horizontalAlignment: Text.AlignRight; text: root.word("Sockets"); opacity: 0.55 }
                T { width: root.colAge; horizontalAlignment: Text.AlignRight; text: root.word("Running"); opacity: 0.55 }
            }
            Rectangle { y: parent.height - 1; width: parent.width; height: 1; color: root.line }
        }
        Repeater {
            model: pb.list
            Item {
                id: pr
                required property var modelData
                width: pb.width
                height: root.rowH
                T { width: pb.colPid; anchors.verticalCenter: parent.verticalCenter; text: pr.modelData.pid }
                T { x: 12 + pb.colPid; width: Math.max(0, prStats.x - x - 10); anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideRight; text: pr.modelData.name }
                Row {
                    id: prStats
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 12
                    T { width: root.colMem; horizontalAlignment: Text.AlignRight; text: root.memText(pr.modelData.mem) }
                    T { width: pb.colNum; horizontalAlignment: Text.AlignRight; text: pr.modelData.threads }
                    T { width: pb.colNum; horizontalAlignment: Text.AlignRight; text: pr.modelData.socks }
                    T { width: root.colAge; horizontalAlignment: Text.AlignRight; text: root.ago(pr.modelData.since) }
                }
            }
        }
    }

    component Entry: Item {
        id: en
        required property int index
        required property string uid
        required property string name
        required property string summary
        required property real mem
        required property real rx
        required property real tx
        required property real rxRate
        required property real txRate
        required property real since
        required property string rate
        required property string details
        required property int sub
        required property bool open
        required property bool gone
        property string section: ""
        property bool born: false
        readonly property bool counted: rx > 0 || tx > 0
        readonly property bool marked: root.at(section, uid)
        readonly property bool hot: open || enHover.containsMouse
        readonly property color ink: open ? root.bg : root.tx
        onMarkedChanged: if (marked) root.bring(en)
        function snap() { return { section: section, uid: uid, name: name, sub: sub, summary: summary, mem: mem, rx: rx, tx: tx, rxRate: rxRate, txRate: txRate, since: since, rate: rate, details: details } }
        height: born && !gone ? enBody.height : 0
        opacity: born && !gone ? 1 : 0
        clip: true
        Component.onCompleted: born = true
        Behavior on height { NumberAnimation { duration: Motion.span(180); easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: Motion.span(180) } }

        Column {
            id: enBody
            width: en.width

            Rectangle {
                width: parent.width
                height: root.rowH
                color: en.open ? root.hi : enHover.containsMouse ? root.soft : "transparent"
                border.width: en.marked ? 1 : 0
                border.color: en.ink

                Rectangle { width: 2; height: parent.height; color: en.ink; opacity: Math.max(root.level(en.rxRate), root.level(en.txRate)) }
                Text {
                    x: 14
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.glyph("f054")
                    font.family: root.iconFont
                    font.pixelSize: root.px - 4
                    color: en.ink
                    rotation: en.open ? 90 : 0
                    opacity: en.hot ? 1 : 0.5
                    Behavior on rotation { NumberAnimation { duration: Motion.span(140); easing.type: Easing.OutCubic } }
                }
                T { id: enName; x: 34; anchors.verticalCenter: parent.verticalCenter; width: Math.min(Math.round(root.px * 21), parent.width * 0.28); elide: Text.ElideRight; text: root.label(en.name, en.sub); color: en.ink; font.bold: true }
                T {
                    x: enName.x + enName.width + 14
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.max(0, enStats.x - x - 14)
                    elide: Text.ElideRight
                    text: en.summary
                    color: en.ink
                    opacity: 0.6
                }
                Row {
                    id: enStats
                    anchors.right: parent.right
                    anchors.rightMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 14
                    T { width: root.colMem; horizontalAlignment: Text.AlignRight; text: root.memText(en.mem); color: en.ink }
                    T { width: root.colRate; horizontalAlignment: Text.AlignRight; text: en.counted ? "↓ " + root.speed(en.rxRate) : "–"; color: en.open ? root.bg : en.rxRate > 0 ? root.fall : root.tx; opacity: en.rxRate > 0 ? 1 : 0.4 }
                    T { width: root.colRate; horizontalAlignment: Text.AlignRight; text: en.counted ? "↑ " + root.speed(en.txRate) : "–"; color: en.open ? root.bg : en.txRate > 0 ? root.rise : root.tx; opacity: en.txRate > 0 ? 1 : 0.4 }
                    T { width: root.colAge; horizontalAlignment: Text.AlignRight; text: root.ago(en.since); color: en.ink; opacity: 0.6 }
                }
                MouseArea {
                    id: enHover
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: {
                        const st = root.stores[en.section]
                        root.keys = false
                        if (st) st.items.setProperty(en.index, "open", !en.open)
                    }
                }
            }

            Item {
                visible: en.open
                width: parent.width
                height: en.open ? enMore.height + 22 : 0
                Rectangle { width: 1; height: parent.height; color: root.line }
                Rectangle { y: parent.height - 1; width: parent.width; height: 1; color: root.line }
                Column {
                    id: enMore
                    x: 34
                    width: parent.width - 48
                    spacing: 4
                    FieldList { width: parent.width; rows: en.open ? root.fields(en.snap()) : [] }
                    ProcBox { width: parent.width; list: en.open ? root.procs(en.snap()) : [] }
                }
            }
        }
    }

    LazyLoader {
        active: root.open && root.s("connections_Show")

        FloatingWindow {
            id: win
            property int mine: -1
            title: "dolphin-connections"
            implicitWidth: Math.max(720, root.keepW > 0 ? root.keepW : Math.round((win.screen?.width ?? 1440) * root.s("connections_Width")))
            implicitHeight: Math.max(480, root.keepH > 0 ? root.keepH : Math.round((win.screen?.height ?? 900) * root.s("connections_Height")))
            color: root.bg
            Component.onCompleted: mine = root.epoch
            onVisibleChanged: if (!visible && mine === root.epoch && !root.hopping) root.open = false
            onWidthChanged: if (visible && width >= 720) root.nowW = Math.round(width)
            onHeightChanged: if (visible && height >= 480) root.nowH = Math.round(height)

            Item {
                id: face
                readonly property real headH: Math.round(root.px * 3.4)
                readonly property real statH: Math.round(root.px * 5.4)
                readonly property real railW: Math.round(root.px * Math.max(10, root.s("connections_ListWidth")))
                readonly property real footH: Math.round(root.px * 2.6)
                anchors.fill: parent
                focus: true
                Keys.onEscapePressed: root.open = false
                Keys.onTabPressed: root.turn(1)
                Keys.onBacktabPressed: root.turn(-1)
                Keys.onPressed: e => {
                    const k = root.arrows[e.key]
                    if (!k) return
                    root.nav(k)
                    e.accepted = true
                }
                Component.onCompleted: forceActiveFocus()

                Item {
                    id: head
                    width: parent.width
                    height: face.headH
                    T { x: 20; anchors.verticalCenter: parent.verticalCenter; text: root.word(root.s("connections_Title")); font.pixelSize: root.px + 1; font.bold: true; font.letterSpacing: 2 }
                    T { anchors.right: shut.left; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; text: root.hostName; opacity: 0.5 }
                    Rectangle {
                        id: shut
                        width: parent.height
                        height: parent.height
                        x: parent.width - width
                        color: shutArea.containsMouse ? root.tx : "transparent"
                        Icon { anchors.centerIn: parent; source: "close"; size: root.px; color: shutArea.containsMouse ? root.bg : root.tx }
                        MouseArea { id: shutArea; anchors.fill: parent; hoverEnabled: true; onClicked: root.open = false }
                    }
                    Rectangle { y: parent.height - 1; width: parent.width; height: 1; color: root.line }
                }

                Item {
                    id: strip
                    y: face.headH
                    width: parent.width
                    height: face.statH

                    Row {
                        id: stats
                        height: parent.height
                        Stat { height: parent.height; label: "Download"; mark: "↓"; ink: root.fall; value: root.speed(root.down) }
                        Stat { height: parent.height; label: "Upload"; mark: "↑"; ink: root.rise; value: root.speed(root.up) }
                        Stat { height: parent.height; label: "Connected"; value: String(root.total) }
                        Stat { height: parent.height; label: "Memory"; value: root.memText(root.memory) }
                    }
                    Item {
                        id: graph
                        readonly property var points: root.history
                        readonly property real peak: points.reduce((a, p) => Math.max(a, p[0], p[1]), 1024)
                        x: stats.width
                        width: Math.max(0, parent.width - x)
                        height: parent.height
                        visible: root.s("connections_Graph") && width > root.px * 12

                        function trace(i) {
                            const list = points, n = list.length, w = width - 28, h = height - 34, top = peak
                            if (n < 2) return [Qt.point(14, height - 10), Qt.point(14 + w, height - 10)]
                            const out = []
                            for (let k = 0; k < n; k++) out.push(Qt.point(14 + w * k / (n - 1), height - 10 - h * Math.min(1, list[k][i] / top)))
                            return out
                        }

                        Cap { x: 14; y: 8; text: root.word("Traffic").toUpperCase() }
                        Cap { anchors.right: parent.right; anchors.rightMargin: 14; y: 8; text: root.word("peak") + " " + root.speed(graph.peak) }
                        Shape {
                            anchors.fill: parent
                            preferredRendererType: Shape.CurveRenderer
                            ShapePath {
                                strokeColor: root.themed ? root.rise : Qt.rgba(root.tx.r, root.tx.g, root.tx.b, 0.4)
                                strokeWidth: 1
                                fillColor: "transparent"
                                joinStyle: ShapePath.RoundJoin
                                PathPolyline { path: graph.trace(1) }
                            }
                            ShapePath {
                                strokeColor: root.fall
                                strokeWidth: 1.5
                                fillColor: "transparent"
                                joinStyle: ShapePath.RoundJoin
                                PathPolyline { path: graph.trace(0) }
                            }
                        }
                    }
                    Rectangle { y: parent.height - 1; width: parent.width; height: 1; color: root.line }
                }

                Item {
                    id: rail
                    y: strip.y + strip.height
                    width: face.railW
                    height: foot.y - y

                    Column {
                        y: 8
                        width: parent.width
                        Repeater {
                            model: root.tabs
                            Rectangle {
                                id: tabRow
                                required property string modelData
                                readonly property bool on: root.tab === modelData
                                readonly property int amount: root.count(modelData)
                                readonly property color ink: on ? root.bg : root.tx
                                width: rail.width
                                height: Math.round(root.rowH * 1.15)
                                color: on ? root.hi : tabArea.containsMouse ? root.soft : "transparent"
                                T { x: 20; width: parent.width - x - tabNum.width - 24; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideRight; text: root.word(tabRow.modelData); color: tabRow.ink; font.bold: tabRow.on; opacity: tabRow.on || tabRow.amount > 0 ? 1 : 0.45 }
                                T { id: tabNum; anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; text: String(tabRow.amount); color: tabRow.ink; opacity: tabRow.on ? 1 : 0.5 }
                                MouseArea { id: tabArea; anchors.fill: parent; hoverEnabled: true; onClicked: { root.cur = null; root.save("connections_Tab", tabRow.modelData) } }
                            }
                        }
                    }
                }
                Rectangle { x: face.railW; y: rail.y; width: 1; height: rail.height; color: root.line }

                Item {
                    id: body
                    x: face.railW + 1
                    y: rail.y
                    width: parent.width - x
                    height: rail.height

                    Item {
                        id: cols
                        width: parent.width
                        height: root.rowH
                        Cap { x: 34; anchors.verticalCenter: parent.verticalCenter; text: root.word("Name").toUpperCase() }
                        Row {
                            anchors.right: parent.right
                            anchors.rightMargin: 14
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 14
                            Cap { width: root.colMem; horizontalAlignment: Text.AlignRight; text: root.word("Memory").toUpperCase() }
                            Cap { width: root.colRate; horizontalAlignment: Text.AlignRight; text: root.word("Download").toUpperCase() }
                            Cap { width: root.colRate; horizontalAlignment: Text.AlignRight; text: root.word("Upload").toUpperCase() }
                            Cap { width: root.colAge; horizontalAlignment: Text.AlignRight; text: root.word("Time").toUpperCase() }
                        }
                        Rectangle { y: parent.height - 1; width: parent.width; height: 1; color: root.line }
                    }

                    Connections {
                        target: root
                        function onBring(item) {
                            const y = item.mapToItem(flow.contentItem, 0, 0).y, end = Math.max(0, flow.contentHeight - flow.height)
                            if (y < flow.contentY) flow.contentY = Math.max(0, y - 8)
                            else if (y + root.rowH > flow.contentY + flow.height) flow.contentY = Math.min(end, y + root.rowH + 8 - flow.height)
                        }
                    }
                    Flickable {
                        id: flow
                        y: cols.height
                        width: parent.width - (thumb.visible ? thumb.width : 0)
                        height: parent.height - y
                        contentHeight: flowCol.height + 12
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds

                        Column {
                            id: flowCol
                            width: flow.width

                            Repeater {
                                model: root.listed
                                Column {
                                    id: block
                                    required property var modelData
                                    readonly property var st: root.store(modelData.key)
                                    readonly property int amount: st ? st.count : 0
                                    width: flowCol.width
                                    visible: root.tab !== "All" || amount > 0

                                    Item {
                                        visible: root.tab === "All"
                                        width: parent.width
                                        height: visible ? Math.round(root.rowH * 1.3) : 0
                                        Text { x: 14; y: parent.height - height - 5; text: root.glyph(block.modelData.icon); font.family: root.iconFont; font.pixelSize: root.px - 1; color: root.tx; opacity: 0.5 }
                                        Cap { x: 34; y: parent.height - height - 5; text: root.word(block.modelData.key).toUpperCase() + "  " + block.amount }
                                    }
                                    Repeater {
                                        model: block.st ? block.st.items : null
                                        Entry { width: block.width; section: block.modelData.key }
                                    }
                                }
                            }
                        }
                    }
                    Scroller { view: flow }
                    Rectangle {
                        id: thumb
                        visible: flow.contentHeight > flow.height + 1
                        width: 4
                        x: parent.width - width
                        y: flow.y + Math.round(flow.visibleArea.yPosition * flow.height)
                        height: Math.max(root.rowH, Math.round(flow.visibleArea.heightRatio * flow.height))
                        color: root.tx
                        opacity: 0.5
                    }
                    T {
                        visible: root.error !== "" || !root.polled || root.count(root.tab) === 0
                        x: 34
                        y: flow.y + Math.round(root.px * 0.8)
                        width: parent.width - 48
                        wrapMode: Text.Wrap
                        text: root.error !== "" ? root.error : !root.polled ? root.word("Reading…") : root.word("nothing connected")
                        opacity: 0.45
                    }
                }

                Item {
                    id: foot
                    y: parent.height - height
                    width: parent.width
                    height: face.footH
                    Rectangle { width: parent.width; height: 1; color: root.line }
                    T { x: 20; anchors.verticalCenter: parent.verticalCenter; width: parent.width - footNote.implicitWidth - 54; elide: Text.ElideRight; opacity: 0.45; font.pixelSize: root.px - 1; text: root.word("click a row for details") + "  ·  " + root.word("process bandwidth counts TCP only") }
                    T { id: footNote; anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; opacity: 0.45; font.pixelSize: root.px - 1; text: root.word("updates every") + " " + Math.max(500, root.s("connections_Interval")) / 1000 + " s" }
                }
            }
        }
    }
}
