import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "../../../Backend"

Kit {
    id: root

    base: ({
        share_Show: true, share_Title: "File Sharing", share_FollowTheme: true, share_Inverted: false,
        share_Width: 0.64, share_Height: 0.7, share_TextSize: 13, share_ListWidth: 17, share_Radius: 12,
        share_View: "grid", share_IconSize: 3.2, share_Thumbs: true,
        share_Places: ["~", "~/Desktop", "~/Documents", "~/Downloads", "~/Pictures", "~/Videos", "~/Music"],
        share_Port: 47800, share_Name: "", share_Root: "~", share_Folder: "~/Downloads", share_Hidden: false, share_Overwrite: false, share_Interval: 3000,
        share_Confirm: true, share_ConfirmTime: 60, share_Corner: "top right", share_Margin: 16,
        share_Color: "Background", share_TextColor: "Text", share_ActiveColor: "Active"
    })

    readonly property bool themed: s("share_FollowTheme")
    readonly property bool flip: s("share_Inverted")
    readonly property color bg: themed ? shade("share_Color") : flip ? "#ffffff" : "#000000"
    readonly property color fg: themed ? shade("share_TextColor") : flip ? "#000000" : "#ffffff"
    readonly property color hi: themed ? shade("share_ActiveColor") : fg
    readonly property color onHi: 0.299 * hi.r + 0.587 * hi.g + 0.114 * hi.b > 0.55 ? "#000000" : "#ffffff"
    readonly property color line: tint(fg, 0.13)
    readonly property color soft: tint(fg, 0.08)
    readonly property color card: tint(fg, 0.045)
    readonly property color pale: tint(hi, 0.2)
    readonly property real px: Math.max(9, s("share_TextSize"))
    readonly property real rowH: Math.round(px * 2.3)
    readonly property real rad: Math.max(0, s("share_Radius"))
    readonly property int quick: Motion.span(130)
    readonly property int slow: Motion.span(260)
    readonly property string dolphin: String(Quickshell.shellDir).replace(/\/+$/, "")
    readonly property string here: dolphin + "/Interface/Binded/File Sharing"
    readonly property string stateFile: dolphin + "/Data/Dynamic/share.json"
    readonly property string homeDir: String(Quickshell.env("HOME") ?? "").replace(/\/+$/, "")
    readonly property int port: Math.max(1024, Math.min(65535, Math.round(s("share_Port"))))
    readonly property var common: ["--state", stateFile, "--port", String(port), "--name", String(s("share_Name")), "--hidden", s("share_Hidden") ? "1" : "0", "--places", JSON.stringify(s("share_Places"))]
    readonly property var serveCmd: ["python3", here + "/Share.py", "serve", "--root", String(s("share_Root")), "--confirm", s("share_Confirm") ? "1" : "0", "--wait", String(Math.round(s("share_ConfirmTime")))].concat(common)
    readonly property string serveSig: s("share_Show") ? serveCmd.join("\n") : ""
    readonly property var arrows: ({ [Qt.Key_Up]: "up", [Qt.Key_Down]: "down", [Qt.Key_Left]: "left", [Qt.Key_Right]: "right", [Qt.Key_Tab]: "tab", [Qt.Key_Backtab]: "backtab", [Qt.Key_Return]: "enter", [Qt.Key_Enter]: "enter", [Qt.Key_Space]: "space", [Qt.Key_Backspace]: "back" })
    readonly property var kinds: ({
        f1c5: ["png", "jpg", "jpeg", "gif", "webp", "bmp", "svg", "avif", "heic", "ico", "tif", "tiff"],
        f1c8: ["mp4", "mkv", "webm", "mov", "avi", "m4v", "flv", "wmv"],
        f1c7: ["mp3", "flac", "ogg", "opus", "wav", "m4a", "aac"],
        f1c6: ["zip", "tar", "gz", "xz", "zst", "bz2", "7z", "rar", "iso", "deb", "rpm"],
        f1c9: ["qml", "py", "sh", "lua", "js", "ts", "c", "h", "cpp", "rs", "go", "java", "html", "css", "json", "toml", "yaml", "yml", "xml"],
        f1c1: ["pdf"],
        f15c: ["txt", "md", "log", "conf", "ini", "csv", "doc", "docx", "odt", "rtf"]
    })
    readonly property var signs: {
        const m = {}
        for (const g in kinds) for (const e of kinds[g]) m[e] = g
        return m
    }
    readonly property var spotSigns: ({ desktop: "f108", documents: "f15c", downloads: "f019", pictures: "f03e", videos: "f03d", music: "f001" })
    readonly property bool busy: !!job && (job.state === "run" || job.state === "wait")
    readonly property bool dots: s("share_Hidden")
    readonly property var monitor: Hyprland.focusedMonitor
    readonly property var display: Quickshell.screens.find(m => m.name === monitor?.name) ?? Quickshell.screens[0] ?? null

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
    property var localSpots: []
    property var localBack: []
    property var localFwd: []
    property string localMode: ""
    property string localNote: ""
    property int localAt: 0
    property int localPin: -1
    property int localCols: 1
    property string remotePath: "/"
    property var remoteItems: []
    property var remoteSel: ({})
    property var remoteSpots: []
    property var remoteBack: []
    property var remoteFwd: []
    property string remoteMode: ""
    property string remoteNote: ""
    property int remoteAt: 0
    property int remotePin: -1
    property int remoteCols: 1
    property int peerAt: 0
    property string pane: "local"
    property bool keys: false
    property string kept: ""
    property var job: null
    property var drag: null
    property real dragX: 0
    property real dragY: 0
    property string dropSide: ""
    property string dropName: ""

    signal blur()

    onServeSigChanged: { daemon.running = false; boot.restart() }
    onDotsChanged: { tell({ cmd: "dots", on: dots }); refresh() }
    Component.onCompleted: boot.restart()
    onOpenChanged: {
        if (open) { Hyprland.refreshToplevels(); return }
        tell({ cmd: "peers", away: true })
        drag = null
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
    function tint(c, a) { return Qt.rgba(c.r, c.g, c.b, a) }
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
    function span(sec) {
        const t = Math.max(0, Math.round(sec))
        if (t < 60) return t + " s"
        if (t < 3600) return Math.round(t / 60) + " min"
        return Math.floor(t / 3600) + " h " + Math.round(t % 3600 / 60) + " min"
    }
    function stamp(t) { return t > 0 ? Qt.formatDateTime(new Date(t * 1000), "yyyy-MM-dd  hh:mm") : "" }
    function code(c) { const t = String(c ?? ""); return t.length === 6 ? t.slice(0, 3) + " " + t.slice(3) : t }
    function label(state) { return word(state === "online" ? "Connected" : state === "removed" ? "Removed on the other computer" : "Offline") }
    function ext(name) { const i = String(name).lastIndexOf("."); return i > 0 ? String(name).slice(i + 1).toLowerCase() : "" }
    function sign(it) { return it.d ? "f07b" : signs[ext(it.n)] ?? "f15b" }
    function isPic(name) { return signs[ext(name)] === "f1c5" }
    function fileUrl(path) { return "file://" + String(path).split("/").map(encodeURIComponent).join("/") }
    function spotSign(p) { return p.h ? "f015" : spotSigns[String(p.n).toLowerCase()] ?? "f07b" }
    function spotName(p) { return p.h ? word("Home") : String(p.n) }
    function crumbs(side, path, who) {
        let out = [], rest = String(path), at = ""
        if (side === "remote") out.push({ t: String(who), p: "/", g: "f108" })
        else if (homeDir !== "" && (rest === homeDir || rest.startsWith(homeDir + "/"))) { out.push({ t: word("Home"), p: homeDir, g: "f015" }); at = homeDir; rest = rest.slice(homeDir.length) }
        else out.push({ t: "/", p: "/", g: "f0a0" })
        for (const part of rest.split("/")) {
            if (part === "") continue
            at += "/" + part
            out.push({ t: part, p: at, g: "" })
        }
        return out
    }
    function tell(o) { if (helper.running) helper.write(JSON.stringify(o) + "\n") }
    function refresh() {
        tell({ cmd: "peers", away: !open })
        if (peer(pick)) { tell({ cmd: "ls", path: localPath }); tell({ cmd: "rls", id: pick, path: remotePath }) }
    }
    function rowOf(model, key) {
        for (let i = 0; i < model.count; i++) if (model.get(i).key === key) return i
        return -1
    }
    function cut(model, key) { const i = rowOf(model, key); if (i >= 0) model.remove(i) }
    function heard(text) {
        let o = null
        try { o = JSON.parse(text) } catch (e) { return }
        if (!o) return
        if (o.ev === "serve") {
            if (o.ok) Faults.clear("share-serve")
            else Faults.raise("share-serve", "File Sharing cannot start", String(o.why ?? ""), "1. Open Snoopy Settings and go to Interface, then File Sharing.\n2. Change Port to another number, for example 47801.\n3. Set the same number on every computer that shares files.", "", "")
        } else if (o.ev === "ask") {
            asks.append({ key: String(o.key), peer: String(o.peer ?? ""), kind: String(o.kind), count: Number(o.count) || 0, total: Number(o.total) || 0, names: (Array.isArray(o.names) ? o.names : []).join(", "), more: Number(o.more) || 0, dest: String(o.to ?? ""), wait: Number(o.wait) || 60 })
        } else if (o.ev === "ask-end") {
            cut(asks, String(o.key))
            if (o.why === "allowed") tell({ cmd: "peers" })
        } else if (o.ev === "flow") {
            const key = String(o.key), i = rowOf(flows, key)
            const row = { key: key, peer: String(o.peer ?? ""), kind: String(o.kind), phase: String(o.state), num: Number(o.at) || 0, outOf: Number(o.of) || 0, done: Number(o.done) || 0, total: Number(o.total) || 0, file: String(o.name ?? ""), rate: Number(o.rate) || 0, ended: o.state === "run" ? 0 : Date.now() }
            if (i < 0) flows.append(row)
            else flows.set(i, row)
            if (o.state !== "run" && open && peer(pick)) tell({ cmd: "ls", path: localPath })
        }
    }
    function answer(key, ok, always) {
        if (daemon.running) daemon.write(JSON.stringify({ cmd: "answer", key: key, ok: ok, always: always }) + "\n")
        cut(asks, key)
    }
    function keep(set, items) {
        const out = {}
        for (const it of items) if (set[it.n]) out[it.n] = true
        return out
    }
    function track(side, was) {
        const local = side === "local", mode = local ? localMode : remoteMode
        let b = (local ? localBack : remoteBack).slice(), f = (local ? localFwd : remoteFwd).slice()
        if (mode === "back") f.push(was)
        else if (mode === "fwd") b.push(was)
        else { b.push(was); f = [] }
        if (b.length > 60) b.shift()
        if (local) { localBack = b; localFwd = f }
        else { remoteBack = b; remoteFwd = f }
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
            const items = Array.isArray(o.items) ? o.items : [], spots = Array.isArray(o.places) ? o.places : []
            if (o.side === "local") {
                const to = String(o.path ?? ""), same = to === localPath
                if (o.ok && !same && localPath !== "") track("local", localPath)
                localMode = ""
                localPath = to
                localItems = items
                localSel = same ? keep(localSel, items) : ({})
                localNote = o.ok ? "" : String(o.why ?? "")
                if (o.ok) localSpots = spots
                if (!same) { localAt = 0; localPin = -1 }
            } else if (o.id === pick) {
                const to = String(o.path ?? "/"), same = to === remotePath
                if (o.ok && !same) track("remote", remotePath)
                remoteMode = ""
                remotePath = to
                remoteItems = items
                remoteSel = same ? keep(remoteSel, items) : ({})
                remoteNote = o.ok ? "" : String(o.why ?? "")
                if (o.ok) remoteSpots = spots
                if (!same) { remoteAt = 0; remotePin = -1 }
            }
            const sig = pick + "|" + localPath + "|" + remotePath
            if (o.ok && peer(pick) && localPath !== "" && sig !== kept) { kept = sig; tell({ cmd: "keep", id: pick, dir: localPath, remote: remotePath }) }
        } else if (o.ev === "job") {
            job = o
            if (o.state === "run" || o.state === "wait") return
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
        remoteSpots = []
        remoteBack = []
        remoteFwd = []
        remoteNote = ""
        remoteMode = ""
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
    function list(side) { return side === "local" ? localItems : remoteItems }
    function selOf(side) { return side === "local" ? localSel : remoteSel }
    function pathOf(side) { return side === "local" ? localPath : remotePath }
    function setSel(side, set) {
        if (side === "local") localSel = set
        else remoteSel = set
    }
    function setAt(side, i) {
        if (side === "local") localAt = i
        else remoteAt = i
    }
    function setPin(side, i) {
        if (side === "local") localPin = i
        else remotePin = i
    }
    function setCols(side, n) {
        if (side === "local") localCols = n
        else remoteCols = n
    }
    function setMode(side, m) {
        if (side === "local") localMode = m
        else remoteMode = m
    }
    function fetch(side, path) {
        if (side === "local") tell({ cmd: "ls", path: path })
        else tell({ cmd: "rls", id: pick, path: path })
    }
    function go(side, path) {
        if (path === pathOf(side)) return
        setMode(side, "")
        fetch(side, path)
    }
    function back(side) {
        const b = side === "local" ? localBack : remoteBack
        if (!b.length) return
        const to = b[b.length - 1]
        if (side === "local") localBack = b.slice(0, -1)
        else remoteBack = b.slice(0, -1)
        setMode(side, "back")
        fetch(side, to)
    }
    function fwd(side) {
        const f = side === "local" ? localFwd : remoteFwd
        if (!f.length) return
        const to = f[f.length - 1]
        if (side === "local") localFwd = f.slice(0, -1)
        else remoteFwd = f.slice(0, -1)
        setMode(side, "fwd")
        fetch(side, to)
    }
    function climb(side) {
        const p = pathOf(side)
        if (p !== "/" && p !== "") go(side, up(p))
    }
    function reload(side) { fetch(side, pathOf(side)) }
    function focusPane(side) {
        keys = false
        pane = side
        blur()
    }
    function only(side, i) {
        const it = list(side)[i]
        if (!it) return
        setSel(side, { [it.n]: true })
        setPin(side, i)
        setAt(side, i)
    }
    function flipOne(side, i) {
        const it = list(side)[i]
        if (!it) return
        const set = Object.assign({}, selOf(side))
        if (set[it.n]) delete set[it.n]
        else set[it.n] = true
        setSel(side, set)
        setPin(side, i)
        setAt(side, i)
    }
    function reach(side, i) {
        const all = list(side), pin = side === "local" ? localPin : remotePin, a = Math.max(0, Math.min(pin < 0 ? 0 : pin, i)), b = Math.max(pin < 0 ? 0 : pin, i), set = {}
        for (let k = a; k <= b && k < all.length; k++) set[all[k].n] = true
        setSel(side, set)
        setAt(side, i)
    }
    function all(side) {
        const items = list(side), old = selOf(side), set = {}
        if (Object.keys(old).length < items.length) for (const it of items) set[it.n] = true
        setSel(side, set)
    }
    function tap(side, i, mods) {
        if (mods & Qt.ShiftModifier) reach(side, i)
        else if (mods & Qt.ControlModifier) flipOne(side, i)
        else only(side, i)
    }
    function launch(side, i) {
        const it = list(side)[i]
        if (!it) return
        if (it.d) go(side, join(pathOf(side), it.n))
        else if (side === "local") Quickshell.execDetached(["xdg-open", join(localPath, it.n)])
    }
    function lift(side, i) {
        const it = list(side)[i]
        if (!it) return
        if (!selOf(side)[it.n]) only(side, i)
        drag = { side: side, names: Object.keys(selOf(side)) }
    }
    function land() {
        const d = drag, to = dropSide, sub = dropName
        drag = null
        dropSide = ""
        dropName = ""
        if (!d || to === "" || to === d.side) return
        if (d.side === "local") transfer("send", d.names.map(n => join(localPath, n)), sub !== "" ? join(remotePath, sub) : remotePath)
        else transfer("get", d.names.map(n => join(remotePath, n)), sub !== "" ? join(localPath, sub) : localPath)
    }
    function transfer(kind, files, to) {
        const p = peer(pick)
        if (busy || !p || p.state !== "online" || !files.length) return
        fade.stop()
        job = { kind: kind, state: "wait", peer: p.name, name: "", at: 0, of: 0, done: 0, total: 0 }
        tell({ cmd: kind, id: pick, files: files, to: to, over: s("share_Overwrite") })
    }
    function copy() { transfer("send", Object.keys(localSel).map(n => join(localPath, n)), remotePath) }
    function download() { transfer("get", Object.keys(remoteSel).map(n => join(remotePath, n)), localPath) }
    function sendPaths(urls) {
        const files = []
        for (const u of Array.from(urls)) {
            const t = String(u)
            if (t.startsWith("file://")) files.push(decodeURIComponent(t.slice(7)))
        }
        transfer("send", files, remotePath)
    }
    function jobHead() {
        const j = job
        if (!j) return ""
        if (j.state === "wait") return word("Awaiting response from") + " " + String(j.peer ?? "")
        if (j.state === "run") return word(j.kind === "send" ? "Copying" : "Downloading") + (j.name ? "  " + String(j.name).split("/").pop() : "")
        if (j.state === "done") return word("Done") + "  ·  " + (j.of ?? 0) + " " + word("files") + "  ·  " + bytes(j.total ?? 0)
        if (j.state === "stop") return word("Stopped")
        return word("Failed") + "  ·  " + word(String(j.note ?? ""))
    }
    function jobTail() {
        const j = job
        if (!j) return ""
        if (j.state === "wait") return word("The other computer must allow this transfer")
        if (j.state !== "run") return ""
        let t = (j.at ?? 0) + " / " + (j.of ?? 0) + "  ·  " + bytes(j.done ?? 0) + " / " + bytes(j.total ?? 0)
        if (j.rate > 0) t += "  ·  " + bytes(j.rate) + "/s"
        if (j.rate > 0 && j.left >= 0) t += "  ·  " + span(j.left)
        return t
    }
    function jobPart() {
        const j = job
        if (!j) return 0
        if (j.state === "done") return 1
        if (j.total > 0) return Math.max(0, Math.min(1, j.done / j.total))
        return j.of > 0 ? Math.max(0, Math.min(1, j.at / j.of)) : 0
    }
    function jobSign() {
        const st = job ? String(job.state) : ""
        return st === "wait" ? "f017" : st === "done" ? "f00c" : st === "stop" ? "f04d" : st === "fail" ? "f071" : job && job.kind === "send" ? "f093" : "f019"
    }
    function nav(k) {
        keys = true
        if (pick === "+") return
        const p = peer(pick)
        if (k === "tab" || k === "backtab") {
            const order = p ? ["peers", "local", "remote"] : ["peers"], i = Math.max(0, order.indexOf(pane))
            pane = order[(i + (k === "tab" ? 1 : order.length - 1)) % order.length]
            return
        }
        if (pane === "peers" || !p) {
            const n = peers.length + 1
            pane = "peers"
            if (k === "up" || k === "down") peerAt = (Math.min(peerAt, n - 1) + (k === "down" ? 1 : n - 1)) % n
            else if (k === "enter" || k === "space") { if (peerAt < peers.length) choose(peers[peerAt].id); else addNew() }
            return
        }
        const local = pane === "local", n = list(pane).length, cols = Math.max(1, local ? localCols : remoteCols), at = Math.min(local ? localAt : remoteAt, Math.max(0, n - 1))
        if (k === "back") { climb(pane); return }
        if (!n) return
        const step = k === "up" ? -cols : k === "down" ? cols : k === "left" ? -1 : k === "right" ? 1 : 0
        if (step !== 0) { if (at + step >= 0 && at + step < n) setAt(pane, at + step) }
        else if (k === "enter") launch(pane, at)
        else if (k === "space") flipOne(pane, at)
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
    function leave() {
        if (drag) drag = null
        else if (pick === "+") pick = ""
        else open = false
    }

    ListModel { id: asks }
    ListModel { id: flows }

    Process {
        id: daemon
        stdinEnabled: true
        stdout: SplitParser { onRead: data => root.heard(data) }
        onExited: (exitCode, exitStatus) => {
            asks.clear()
            flows.clear()
            if (root.serveSig !== "" && exitCode !== 2 && exitCode !== 3) again.restart()
        }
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
    Timer { id: fade; interval: 6000; onTriggered: if (root.job && !root.busy) root.job = null }
    Timer { id: unsure; interval: 3000; onTriggered: root.sure = false }
    Timer {
        interval: Math.max(1000, Math.min(10000, root.s("share_Interval")))
        running: root.open && helper.running
        repeat: true
        onTriggered: root.tell({ cmd: "peers" })
    }
    Timer {
        interval: 1000
        running: flows.count > 0
        repeat: true
        onTriggered: {
            for (let i = flows.count - 1; i >= 0; i--) {
                const f = flows.get(i)
                if (f.ended > 0 && Date.now() - f.ended > 4000) flows.remove(i)
            }
        }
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

    component G: Text {
        property string code: ""
        text: root.glyph(code)
        color: root.fg
        font.family: root.iconFont
        font.pixelSize: root.px
    }

    component Btn: Rectangle {
        id: btn
        property string label: ""
        property string code: ""
        property bool live: true
        property bool fill: false
        readonly property bool hot: live && btnArea.containsMouse
        readonly property color ink: fill ? root.onHi : root.fg
        signal tapped()
        implicitWidth: Math.ceil(btnRow.width + root.px * 1.8)
        implicitHeight: Math.round(root.px * 2.3)
        radius: Math.min(root.rad, height / 2)
        color: fill ? (hot ? Qt.lighter(root.hi, 1.12) : root.hi) : hot ? root.soft : "transparent"
        border.width: fill ? 0 : 1
        border.color: root.line
        opacity: live ? 1 : 0.4
        scale: btnArea.pressed && live ? 0.96 : 1
        Behavior on color { ColorAnimation { duration: root.quick } }
        Behavior on scale { NumberAnimation { duration: root.quick } }
        Behavior on opacity { NumberAnimation { duration: root.quick } }
        Row {
            id: btnRow
            anchors.centerIn: parent
            spacing: 7
            G { visible: btn.code !== ""; anchors.verticalCenter: parent.verticalCenter; code: btn.code; color: btn.ink; font.pixelSize: root.px - 1 }
            T { visible: btn.label !== ""; anchors.verticalCenter: parent.verticalCenter; text: btn.label; color: btn.ink; font.bold: true }
        }
        MouseArea { id: btnArea; anchors.fill: parent; hoverEnabled: true; onClicked: if (btn.live) btn.tapped() }
    }

    component IconBtn: Rectangle {
        id: ib
        property string code: ""
        property bool live: true
        property bool lit: false
        signal tapped()
        width: Math.round(root.px * 2.3)
        height: width
        radius: width / 2
        color: lit ? root.pale : live && ibArea.containsMouse ? root.soft : "transparent"
        opacity: live ? 1 : 0.3
        scale: ibArea.pressed && live ? 0.9 : 1
        Behavior on color { ColorAnimation { duration: root.quick } }
        Behavior on scale { NumberAnimation { duration: root.quick } }
        Behavior on opacity { NumberAnimation { duration: root.quick } }
        G { anchors.centerIn: parent; code: ib.code; color: ib.lit ? root.hi : root.fg }
        MouseArea { id: ibArea; anchors.fill: parent; hoverEnabled: true; onClicked: if (ib.live) ib.tapped() }
    }

    component Field: Rectangle {
        id: fd
        property alias text: fdIn.text
        property string hint: ""
        property int most: 64
        signal entered()
        function grab() { fdIn.forceActiveFocus() }
        implicitWidth: Math.round(root.px * 18)
        implicitHeight: Math.round(root.px * 2.5)
        radius: Math.min(root.rad, height / 2)
        color: root.soft
        border.width: 1
        border.color: fdIn.activeFocus ? root.hi : root.line
        Behavior on border.color { ColorAnimation { duration: root.quick } }
        TextInput {
            id: fdIn
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 12
            verticalAlignment: TextInput.AlignVCenter
            clip: true
            selectByMouse: true
            maximumLength: fd.most
            color: root.fg
            selectionColor: root.hi
            selectedTextColor: root.onHi
            font.family: root.font
            font.pixelSize: root.px
            onAccepted: fd.entered()
            Keys.onEscapePressed: root.blur()
        }
        T { visible: fdIn.text === "" && fd.hint !== ""; x: 12; anchors.verticalCenter: parent.verticalCenter; text: fd.hint; opacity: 0.4 }
    }

    component Dot: Rectangle {
        property string mode: "offline"
        width: Math.round(root.px * 0.65)
        height: width
        radius: width / 2
        color: mode === "online" ? root.hi : "transparent"
        border.width: mode === "online" ? 0 : 1
        border.color: root.tint(root.fg, 0.5)
        opacity: mode === "removed" ? 0.4 : 1
        Behavior on color { ColorAnimation { duration: root.slow } }
    }

    component Meter: Rectangle {
        id: meter
        property real part: 0
        property bool waiting: false
        property bool faint: false
        height: 4
        radius: 2
        color: root.line
        clip: true
        Rectangle {
            visible: !meter.waiting
            width: Math.round(parent.width * Math.max(0, Math.min(1, meter.part)))
            height: parent.height
            radius: parent.radius
            color: meter.faint ? root.tint(root.fg, 0.4) : root.hi
            Behavior on width { NumberAnimation { duration: Motion.span(160) } }
        }
        Rectangle {
            id: meterRun
            visible: meter.waiting
            width: Math.round(parent.width * 0.28)
            height: parent.height
            radius: parent.radius
            color: root.hi
            SequentialAnimation on x {
                running: meter.waiting && meter.visible && Motion.on
                loops: Animation.Infinite
                NumberAnimation { from: 0; to: meter.width - meterRun.width; duration: 900; easing.type: Easing.InOutSine }
                NumberAnimation { from: meter.width - meterRun.width; to: 0; duration: 900; easing.type: Easing.InOutSine }
            }
        }
    }

    component Pane: Rectangle {
        id: fp
        property string side: "local"
        property string title: ""
        property string sub: ""
        property string badge: "f108"
        property string path: ""
        property var items: []
        property var sel: ({})
        property var places: []
        property var trail: []
        property string note: ""
        property bool live: true
        property bool canBack: false
        property bool canFwd: false
        property int at: 0
        property real spare: 0
        property string action: ""
        property string actionSign: ""
        property int hover: -1
        property var band: null
        property bool fresh: false
        readonly property bool grid: root.s("share_View") !== "list"
        readonly property bool active: root.pane === side
        readonly property int picked: Object.keys(sel).length
        readonly property real weight: {
            let n = 0
            for (const it of items) if (sel[it.n]) n += it.s
            return n
        }
        readonly property real tile: Math.round(root.px * Math.max(1.5, Math.min(8, root.s("share_IconSize"))))
        readonly property real cellH: grid ? Math.round(tile + root.px * 4.3) : root.rowH
        readonly property int cols: grid ? Math.max(1, Math.floor(pool.width / Math.max(tile + root.px * 3.4, root.px * 7.2))) : 1
        readonly property real stepW: Math.floor(pool.width / cols)
        readonly property point spotAt: root.drag ? fp.mapFromItem(null, root.dragX, root.dragY) : Qt.point(-1, -1)
        readonly property bool target: !!root.drag && root.drag.side !== side && live && spotAt.x >= 0 && spotAt.y >= 0 && spotAt.x < width && spotAt.y < height
        readonly property int dropAt: target ? folderAt(spotAt.x - pool.x, spotAt.y - pool.y) : -1
        readonly property bool lit: target || outside.containsDrag
        signal acted()

        function hit(x, y) {
            if (x < 0 || y < 0 || x >= pool.width || y >= pool.height) return -1
            const col = Math.floor(x / stepW), row = Math.floor((y + pool.contentY) / cellH)
            if (col >= cols) return -1
            if (grid && (x - col * stepW < 4 || x - col * stepW > stepW - 4)) return -1
            const i = row * cols + col
            return i >= 0 && i < items.length ? i : -1
        }
        function folderAt(x, y) {
            const i = hit(x, y)
            return i >= 0 && items[i].d ? i : -1
        }
        function sweep(x0, y0, x1, y1) {
            const l = Math.min(x0, x1), r = Math.max(x0, x1), t = Math.min(y0, y1), b = Math.max(y0, y1), set = {}
            for (let i = 0; i < items.length; i++) {
                const cx = (i % cols) * stepW, cy = Math.floor(i / cols) * cellH
                if (cx < r && cx + stepW > l && cy < b && cy + cellH > t) set[items[i].n] = true
            }
            root.setSel(side, set)
        }

        radius: root.rad
        color: root.card
        border.width: lit ? 2 : 1
        border.color: lit ? root.hi : root.keys && active ? root.tint(root.fg, 0.4) : root.line
        Behavior on border.color { ColorAnimation { duration: root.quick } }
        onItemsChanged: { fresh = true; settle.restart(); hover = -1; band = null }
        onColsChanged: root.setCols(side, cols)
        Component.onCompleted: root.setCols(side, cols)
        onAtChanged: if (active && root.keys) pool.positionViewAtIndex(at, GridView.Contain)
        onTargetChanged: {
            if (target) root.dropSide = side
            else if (root.dropSide === side) { root.dropSide = ""; root.dropName = "" }
        }
        onDropAtChanged: if (target) root.dropName = dropAt >= 0 ? String(items[dropAt].n) : ""

        Timer { id: settle; interval: 420; onTriggered: fp.fresh = false }

        Item {
            id: fpHead
            width: parent.width
            height: Math.round(root.px * 3.3)
            Rectangle {
                id: fpBadge
                x: 12
                anchors.verticalCenter: parent.verticalCenter
                width: Math.round(root.px * 2.1)
                height: width
                radius: width / 2
                color: root.pale
                G { anchors.centerIn: parent; code: fp.badge; color: root.hi; font.pixelSize: root.px - 1 }
            }
            T { id: fpTitle; x: fpBadge.x + fpBadge.width + 10; anchors.verticalCenter: parent.verticalCenter; width: Math.min(implicitWidth, Math.max(0, parent.width - x - fp.spare - 12)); elide: Text.ElideRight; text: fp.title; font.bold: true; font.pixelSize: root.px + 1 }
            T { x: fpTitle.x + fpTitle.width + 10; anchors.verticalCenter: parent.verticalCenter; width: Math.max(0, parent.width - x - fp.spare - 12); elide: Text.ElideRight; text: fp.sub; opacity: 0.5; font.pixelSize: root.px - 1 }
        }

        Row {
            id: fpNav
            x: 8
            y: fpHead.height
            spacing: 1
            IconBtn { code: "f053"; live: fp.canBack; onTapped: root.back(fp.side) }
            IconBtn { code: "f054"; live: fp.canFwd; onTapped: root.fwd(fp.side) }
            IconBtn { code: "f062"; live: fp.trail.length > 1; onTapped: root.climb(fp.side) }
            IconBtn { code: "f021"; onTapped: root.reload(fp.side) }
        }
        Rectangle {
            id: fpTrail
            x: fpNav.x + fpNav.width + 6
            y: fpNav.y + Math.round((fpNav.height - height) / 2)
            width: Math.max(0, parent.width - x - 12)
            height: Math.round(root.px * 2.2)
            radius: height / 2
            color: root.soft
            ListView {
                id: fpCrumbs
                anchors.fill: parent
                anchors.leftMargin: 5
                anchors.rightMargin: 5
                orientation: ListView.Horizontal
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: fp.trail
                onModelChanged: Qt.callLater(() => fpCrumbs.positionViewAtEnd())
                delegate: Item {
                    id: crumb
                    required property var modelData
                    required property int index
                    readonly property bool last: index === fp.trail.length - 1
                    width: crumbRow.width
                    height: fpCrumbs.height
                    Row {
                        id: crumbRow
                        height: parent.height
                        G { visible: crumb.index > 0; anchors.verticalCenter: parent.verticalCenter; code: "f054"; font.pixelSize: Math.round(root.px * 0.6); opacity: 0.35; leftPadding: 2; rightPadding: 2 }
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: crumbText.x + crumbText.width + 8
                            height: Math.round(root.px * 1.7)
                            radius: height / 2
                            color: crumbArea.containsMouse ? root.pale : "transparent"
                            Behavior on color { ColorAnimation { duration: root.quick } }
                            G { id: crumbSign; visible: crumb.modelData.g !== ""; x: 8; anchors.verticalCenter: parent.verticalCenter; code: crumb.modelData.g; font.pixelSize: root.px - 1; opacity: 0.8 }
                            T { id: crumbText; x: crumbSign.visible ? crumbSign.x + crumbSign.width + 6 : 8; anchors.verticalCenter: parent.verticalCenter; text: crumb.modelData.t; font.bold: crumb.last; opacity: crumb.last ? 1 : 0.65 }
                            MouseArea { id: crumbArea; anchors.fill: parent; hoverEnabled: true; onClicked: { root.focusPane(fp.side); root.go(fp.side, crumb.modelData.p) } }
                        }
                    }
                }
            }
        }

        ListView {
            id: fpSpots
            x: 12
            y: fpNav.y + fpNav.height + 6
            width: parent.width - 24
            height: fp.places.length > 0 ? Math.round(root.px * 2.1) : 0
            visible: fp.places.length > 0
            orientation: ListView.Horizontal
            spacing: 6
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: fp.places
            delegate: Rectangle {
                id: chip
                required property var modelData
                readonly property bool on: fp.path === modelData.p
                width: chipRow.width + 20
                height: fpSpots.height
                radius: height / 2
                color: on ? root.pale : chipArea.containsMouse ? root.soft : "transparent"
                border.width: 1
                border.color: on ? root.hi : root.line
                Behavior on color { ColorAnimation { duration: root.quick } }
                Behavior on border.color { ColorAnimation { duration: root.quick } }
                Row {
                    id: chipRow
                    anchors.centerIn: parent
                    spacing: 6
                    G { anchors.verticalCenter: parent.verticalCenter; code: root.spotSign(chip.modelData); font.pixelSize: root.px - 1; color: chip.on ? root.hi : root.fg; opacity: chip.on ? 1 : 0.7 }
                    T { anchors.verticalCenter: parent.verticalCenter; text: root.spotName(chip.modelData); font.pixelSize: root.px - 1 }
                }
                MouseArea { id: chipArea; anchors.fill: parent; hoverEnabled: true; onClicked: { root.focusPane(fp.side); root.go(fp.side, chip.modelData.p) } }
            }
        }

        GridView {
            id: pool
            x: 8
            y: fpSpots.y + fpSpots.height + 8
            width: parent.width - 16
            height: Math.max(0, fpFoot.y - y - 4)
            clip: true
            interactive: false
            cellWidth: fp.stepW
            cellHeight: fp.cellH
            model: fp.items
            delegate: Item {
                id: cell
                required property var modelData
                required property int index
                readonly property bool on: fp.sel[modelData.n] === true
                readonly property bool hot: fp.hover === index
                readonly property bool cur: root.keys && fp.active && fp.at === index
                readonly property bool aim: fp.dropAt === index
                readonly property bool gone: !!root.drag && root.drag.side === fp.side && on
                readonly property bool pic: fp.grid && fp.side === "local" && root.s("share_Thumbs") && !modelData.d && modelData.s < 30000000 && root.isPic(modelData.n)
                width: pool.cellWidth
                height: pool.cellHeight
                opacity: gone ? 0.35 : 1
                Behavior on opacity { NumberAnimation { duration: root.quick } }

                Item {
                    anchors.fill: parent
                    NumberAnimation on opacity { from: fp.fresh ? 0 : 1; to: 1; duration: fp.fresh ? root.slow : 0 }
                    NumberAnimation on scale { from: fp.fresh ? 0.92 : 1; to: 1; duration: fp.fresh ? root.slow : 0; easing.type: Easing.OutCubic }

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: fp.grid ? 3 : 1
                        radius: Math.round(root.rad * 0.6)
                        color: cell.aim ? root.tint(root.hi, 0.4) : cell.on ? root.pale : cell.hot ? root.soft : "transparent"
                        border.width: cell.on || cell.cur || cell.aim ? 1 : 0
                        border.color: cell.on || cell.aim ? root.hi : root.tint(root.fg, 0.5)
                        Behavior on color { ColorAnimation { duration: root.quick } }
                    }

                    Item {
                        visible: fp.grid
                        anchors.fill: parent
                        G {
                            visible: !thumb.visible
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: Math.round(root.px * 0.8)
                            height: fp.tile
                            verticalAlignment: Text.AlignVCenter
                            code: root.sign(cell.modelData)
                            font.pixelSize: Math.round(fp.tile * 0.86)
                            color: cell.modelData.d ? root.hi : root.fg
                            opacity: cell.modelData.d ? 1 : 0.7
                            scale: cell.hot || cell.aim ? 1.1 : 1
                            Behavior on scale { NumberAnimation { duration: root.quick; easing.type: Easing.OutCubic } }
                        }
                        Image {
                            id: thumb
                            visible: cell.pic && status === Image.Ready
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: Math.round(root.px * 0.8)
                            width: Math.min(parent.width - 16, Math.round(fp.tile * 1.5))
                            height: fp.tile
                            source: cell.pic ? root.fileUrl(root.join(fp.path, cell.modelData.n)) : ""
                            sourceSize.width: Math.round(fp.tile * 3)
                            sourceSize.height: Math.round(fp.tile * 2)
                            fillMode: Image.PreserveAspectFit
                            asynchronous: true
                            scale: cell.hot ? 1.06 : 1
                            Behavior on scale { NumberAnimation { duration: root.quick; easing.type: Easing.OutCubic } }
                        }
                        T {
                            x: 7
                            y: Math.round(root.px * 1.2) + fp.tile
                            width: parent.width - 14
                            horizontalAlignment: Text.AlignHCenter
                            wrapMode: Text.WrapAnywhere
                            maximumLineCount: 2
                            elide: Text.ElideRight
                            text: cell.modelData.n
                            font.pixelSize: root.px - 1
                        }
                    }

                    Item {
                        visible: !fp.grid
                        anchors.fill: parent
                        G { id: rowSign; x: 12; width: Math.round(root.px * 1.5); anchors.verticalCenter: parent.verticalCenter; horizontalAlignment: Text.AlignHCenter; code: root.sign(cell.modelData); font.pixelSize: root.px + 1; color: cell.modelData.d ? root.hi : root.fg; opacity: cell.modelData.d ? 1 : 0.7 }
                        T { x: rowSign.x + rowSign.width + 10; width: Math.max(0, rowSize.x - x - 12); anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideMiddle; text: cell.modelData.n }
                        T { id: rowSize; anchors.right: rowDate.left; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; text: cell.modelData.d ? "" : root.bytes(cell.modelData.s); opacity: 0.55; font.pixelSize: root.px - 1 }
                        T { id: rowDate; visible: parent.width > root.px * 34; anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; width: visible ? Math.round(root.px * 10.5) : 0; horizontalAlignment: Text.AlignRight; text: root.stamp(cell.modelData.t); opacity: 0.45; font.pixelSize: root.px - 1 }
                    }
                }
            }
        }

        Item {
            x: pool.x
            y: pool.y
            width: pool.width
            height: pool.height
            clip: true
            Rectangle {
                visible: !!fp.band
                x: fp.band ? fp.band.x : 0
                y: fp.band ? fp.band.y - pool.contentY : 0
                width: fp.band ? fp.band.width : 0
                height: fp.band ? fp.band.height : 0
                radius: 3
                color: root.tint(root.hi, 0.16)
                border.width: 1
                border.color: root.hi
            }
        }

        MouseArea {
            id: area
            property int from: -1
            property real sx: 0
            property real sy: 0
            property bool moved: false
            property bool twice: false
            property int mods: 0
            anchors.fill: pool
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.BackButton | Qt.ForwardButton
            onPressed: m => {
                root.focusPane(fp.side)
                if (m.button === Qt.BackButton) { root.back(fp.side); return }
                if (m.button === Qt.ForwardButton) { root.fwd(fp.side); return }
                from = fp.hit(m.x, m.y)
                sx = m.x
                sy = m.y + pool.contentY
                moved = false
                twice = false
                mods = m.modifiers
            }
            onPositionChanged: m => {
                if (!(pressedButtons & Qt.LeftButton)) { fp.hover = fp.hit(m.x, m.y); return }
                const cy = m.y + pool.contentY
                if (!moved && Math.abs(m.x - sx) + Math.abs(cy - sy) < 8) return
                moved = true
                if (from >= 0) {
                    const p = area.mapToItem(null, m.x, m.y)
                    root.dragX = p.x
                    root.dragY = p.y
                    if (!root.drag) root.lift(fp.side, from)
                } else {
                    fp.band = Qt.rect(Math.min(sx, m.x), Math.min(sy, cy), Math.abs(m.x - sx), Math.abs(cy - sy))
                    fp.sweep(sx, sy, m.x, cy)
                }
            }
            onReleased: m => {
                if (m.button !== Qt.LeftButton) return
                if (root.drag) { root.land(); return }
                if (fp.band) { fp.band = null; return }
                if (moved || twice) return
                if (from < 0) root.setSel(fp.side, {})
                else root.tap(fp.side, from, mods)
            }
            onCanceled: { root.drag = null; fp.band = null }
            onDoubleClicked: m => {
                if (m.button !== Qt.LeftButton) return
                twice = true
                const i = fp.hit(m.x, m.y)
                if (i >= 0) root.launch(fp.side, i)
            }
            onExited: fp.hover = -1
        }
        Scroller { view: pool }
        Rectangle {
            visible: pool.contentHeight > pool.height + 1
            width: 4
            radius: 2
            x: pool.x + pool.width - width
            y: pool.y + Math.round(pool.visibleArea.yPosition * pool.height)
            height: Math.max(root.rowH, Math.round(pool.visibleArea.heightRatio * pool.height))
            color: root.fg
            opacity: 0.35
        }
        DropArea {
            id: outside
            anchors.fill: parent
            enabled: fp.side === "remote" && fp.live
            onDropped: d => { if (d.hasUrls) root.sendPaths(d.urls) }
        }

        Column {
            visible: fp.items.length === 0
            anchors.horizontalCenter: parent.horizontalCenter
            y: pool.y + Math.round(pool.height * 0.3)
            width: Math.min(parent.width - 40, Math.round(root.px * 26))
            spacing: Math.round(root.px * 0.8)
            G { anchors.horizontalCenter: parent.horizontalCenter; code: fp.note !== "" ? "f071" : "f07c"; font.pixelSize: Math.round(root.px * 2.4); opacity: 0.25 }
            T { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; lineHeight: 1.3; text: fp.note !== "" ? root.word(fp.note) : root.word("This folder is empty"); opacity: 0.5 }
        }

        Item {
            id: fpFoot
            y: parent.height - height
            width: parent.width
            height: Math.round(root.px * 3.5)
            Rectangle { x: 12; width: parent.width - 24; height: 1; color: root.line }
            T {
                x: 14
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(0, fpAct.x - x - 10)
                elide: Text.ElideRight
                opacity: 0.6
                font.pixelSize: root.px - 1
                text: fp.picked > 0 ? fp.picked + " " + root.word("selected") + (fp.weight > 0 ? "  ·  " + root.bytes(fp.weight) : "") : fp.items.length + " " + root.word("items")
            }
            Btn { id: fpAct; anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter; label: fp.action; code: fp.actionSign; fill: true; live: fp.picked > 0 && fp.live && !root.busy; onTapped: fp.acted() }
        }
    }

    LazyLoader {
        active: root.s("share_Show") && (asks.count > 0 || flows.count > 0)

        PanelWindow {
            id: toast
            readonly property string corner: String(root.s("share_Corner"))
            readonly property real gap: Math.max(0, Math.round(root.s("share_Margin")))
            screen: root.display
            anchors { top: toast.corner.indexOf("bottom") < 0; bottom: toast.corner.indexOf("bottom") >= 0; left: toast.corner.indexOf("left") >= 0; right: toast.corner.indexOf("left") < 0 }
            margins { top: toast.gap; bottom: toast.gap; left: toast.gap; right: toast.gap }
            implicitWidth: Math.round(root.px * 31)
            implicitHeight: Math.max(1, stack.height)
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "dolphin-share"
            color: "transparent"

            Column {
                id: stack
                width: parent.width
                spacing: 10

                Repeater {
                    model: asks
                    Rectangle {
                        id: ask
                        required property string key
                        required property string peer
                        required property string kind
                        required property int count
                        required property real total
                        required property string names
                        required property int more
                        required property string dest
                        required property int wait
                        property real life: 1
                        width: stack.width
                        height: askCol.height + Math.round(root.px * 2.2)
                        radius: root.rad
                        color: root.bg
                        border.width: 1
                        border.color: root.tint(root.hi, 0.6)
                        clip: true
                        NumberAnimation on opacity { from: 0; to: 1; duration: root.slow }
                        NumberAnimation on scale { from: 0.94; to: 1; duration: root.slow; easing.type: Easing.OutCubic }
                        NumberAnimation on life { from: 1; to: 0; duration: ask.wait * 1000 }

                        Column {
                            id: askCol
                            x: Math.round(root.px * 1.1)
                            y: Math.round(root.px * 1.1)
                            width: parent.width - x * 2
                            spacing: Math.round(root.px * 0.7)
                            Row {
                                spacing: 10
                                Rectangle {
                                    width: Math.round(root.px * 2.6)
                                    height: width
                                    radius: width / 2
                                    color: root.pale
                                    G { anchors.centerIn: parent; code: ask.kind === "send" ? "f019" : "f093"; color: root.hi; font.pixelSize: root.px + 1 }
                                }
                                Column {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: askCol.width - Math.round(root.px * 2.6) - 10
                                    T { width: parent.width; elide: Text.ElideRight; text: ask.peer; font.bold: true; font.pixelSize: root.px + 1 }
                                    T { width: parent.width; wrapMode: Text.Wrap; opacity: 0.7; text: root.word(ask.kind === "send" ? "wants to copy files to this computer" : "wants to download files from this computer") }
                                }
                            }
                            T { width: parent.width; elide: Text.ElideRight; font.bold: true; text: ask.count + " " + root.word("files") + "  ·  " + root.bytes(ask.total) + (ask.kind === "send" && ask.dest !== "" ? "  →  " + ask.dest : "") }
                            T { visible: ask.names !== ""; width: parent.width; wrapMode: Text.WrapAnywhere; maximumLineCount: 3; elide: Text.ElideRight; opacity: 0.6; font.pixelSize: root.px - 1; text: ask.names + (ask.more > 0 ? "  +" + ask.more : "") }
                            Row {
                                spacing: 8
                                Btn { label: root.word("Allow"); code: "f00c"; fill: true; onTapped: root.answer(ask.key, true, false) }
                                Btn { label: root.word("Always allow"); onTapped: root.answer(ask.key, true, true) }
                                Btn { label: root.word("Decline"); onTapped: root.answer(ask.key, false, false) }
                            }
                        }
                        Rectangle { y: parent.height - height; width: Math.round(parent.width * ask.life); height: 3; color: root.hi; opacity: 0.8 }
                    }
                }

                Repeater {
                    model: flows
                    Rectangle {
                        id: flow
                        required property string peer
                        required property string kind
                        required property string phase
                        required property int num
                        required property int outOf
                        required property real done
                        required property real total
                        required property string file
                        required property real rate
                        readonly property bool into: kind === "send"
                        width: stack.width
                        height: flowCol.height + Math.round(root.px * 1.8)
                        radius: root.rad
                        color: root.bg
                        border.width: 1
                        border.color: root.line
                        NumberAnimation on opacity { from: 0; to: 1; duration: root.slow }

                        Column {
                            id: flowCol
                            x: Math.round(root.px * 1.1)
                            y: Math.round(root.px * 0.9)
                            width: parent.width - x * 2
                            spacing: Math.round(root.px * 0.5)
                            Row {
                                spacing: 8
                                G { anchors.verticalCenter: parent.verticalCenter; code: flow.phase === "done" ? "f00c" : flow.phase === "stop" ? "f04d" : flow.into ? "f019" : "f093"; color: root.hi }
                                T {
                                    width: flowCol.width - Math.round(root.px * 1.8)
                                    elide: Text.ElideRight
                                    font.bold: true
                                    text: flow.phase === "stop" ? root.word("Stopped") + "  ·  " + flow.peer : root.word(flow.phase === "done" ? (flow.into ? "Received from" : "Sent to") : flow.into ? "Receiving from" : "Sending to") + " " + flow.peer
                                }
                            }
                            T {
                                width: parent.width
                                elide: Text.ElideMiddle
                                opacity: 0.6
                                font.pixelSize: root.px - 1
                                text: flow.num + " / " + flow.outOf + "  ·  " + root.bytes(flow.done) + " / " + root.bytes(flow.total) + (flow.phase === "run" && flow.rate > 0 ? "  ·  " + root.bytes(flow.rate) + "/s" : "") + (flow.phase === "run" && flow.file !== "" ? "  ·  " + flow.file : "")
                            }
                            Meter { width: parent.width; part: flow.phase === "done" ? 1 : flow.total > 0 ? flow.done / flow.total : 0; faint: flow.phase === "stop" }
                        }
                    }
                }
            }
        }
    }

    LazyLoader {
        active: root.open && root.s("share_Show")

        FloatingWindow {
            id: win
            property int mine: -1
            title: "dolphin-share"
            implicitWidth: Math.max(900, root.keepW > 0 ? root.keepW : Math.round((win.screen?.width ?? 1440) * root.s("share_Width")))
            implicitHeight: Math.max(540, root.keepH > 0 ? root.keepH : Math.round((win.screen?.height ?? 900) * root.s("share_Height")))
            color: root.bg
            Component.onCompleted: mine = root.epoch
            onVisibleChanged: if (!visible && mine === root.epoch && !root.hopping) root.open = false
            onWidthChanged: if (visible && width >= 900) root.nowW = Math.round(width)
            onHeightChanged: if (visible && height >= 540) root.nowH = Math.round(height)

            Item {
                id: face
                readonly property var p: root.peer(root.pick)
                readonly property bool live: !!p && p.state === "online"
                readonly property real headH: Math.round(root.px * 3.8)
                readonly property real sideW: Math.round(root.px * Math.max(12, root.s("share_ListWidth")))
                readonly property real pad: 12
                anchors.fill: parent
                focus: true
                NumberAnimation on opacity { from: 0; to: 1; duration: root.slow }
                Keys.onEscapePressed: root.leave()
                Keys.onPressed: e => {
                    const k = root.arrows[e.key], side = root.pane === "remote" ? "remote" : "local"
                    if ((e.modifiers & Qt.AltModifier) && e.key === Qt.Key_Left) root.back(side)
                    else if ((e.modifiers & Qt.AltModifier) && e.key === Qt.Key_Right) root.fwd(side)
                    else if ((e.modifiers & Qt.AltModifier) && e.key === Qt.Key_Up) root.climb(side)
                    else if ((e.modifiers & Qt.ControlModifier) && e.key === Qt.Key_A) root.all(side)
                    else if (e.key === Qt.Key_F5) root.refresh()
                    else if (k) root.nav(k)
                    else if (e.key === Qt.Key_C) root.copy()
                    else if (e.key === Qt.Key_D) root.download()
                    else if (e.key === Qt.Key_N) root.addNew()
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
                    Rectangle {
                        id: headBadge
                        x: 16
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.round(root.px * 2.3)
                        height: width
                        radius: Math.round(root.rad * 0.7)
                        color: root.hi
                        G { anchors.centerIn: parent; code: "f1e0"; color: root.onHi }
                    }
                    T { x: headBadge.x + headBadge.width + 12; anchors.verticalCenter: parent.verticalCenter; text: root.word(root.s("share_Title")); font.pixelSize: root.px + 3; font.bold: true }
                    Row {
                        anchors.right: parent.right
                        anchors.rightMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2
                        IconBtn { code: "f00a"; lit: root.s("share_View") !== "list"; onTapped: root.save("share_View", "grid") }
                        IconBtn { code: "f03a"; lit: root.s("share_View") === "list"; onTapped: root.save("share_View", "list") }
                        IconBtn { code: root.dots ? "f06e" : "f070"; lit: root.dots; onTapped: root.save("share_Hidden", !root.dots) }
                        Item { width: 8; height: 1 }
                        IconBtn { code: "f00d"; onTapped: root.open = false }
                    }
                }

                Item {
                    id: rail
                    x: face.pad
                    y: face.headH
                    width: face.sideW
                    height: parent.height - y - face.pad

                    T { id: sideTitle; x: 6; y: 4; text: root.word("COMPUTERS"); font.pixelSize: root.px - 2; font.letterSpacing: 1.5; opacity: 0.5 }
                    ListView {
                        id: roll
                        y: sideTitle.y + sideTitle.height + 8
                        width: parent.width
                        height: Math.max(0, plus.y - y - 8)
                        clip: true
                        spacing: 4
                        boundsBehavior: Flickable.StopAtBounds
                        model: root.peers
                        delegate: Rectangle {
                            id: mate
                            required property var modelData
                            required property int index
                            readonly property bool on: root.pick === modelData.id
                            readonly property bool cur: root.keys && root.pane === "peers" && root.peerAt === index
                            width: roll.width
                            height: Math.round(root.px * 3.6)
                            radius: root.rad
                            color: on ? root.pale : mateArea.containsMouse ? root.soft : "transparent"
                            border.width: on || cur ? 1 : 0
                            border.color: on ? root.hi : root.tint(root.fg, 0.5)
                            Behavior on color { ColorAnimation { duration: root.quick } }
                            Rectangle {
                                id: mateBadge
                                x: 10
                                anchors.verticalCenter: parent.verticalCenter
                                width: Math.round(root.px * 2.3)
                                height: width
                                radius: width / 2
                                color: mate.on ? root.hi : root.soft
                                Behavior on color { ColorAnimation { duration: root.quick } }
                                G { anchors.centerIn: parent; code: "f108"; color: mate.on ? root.onHi : root.fg; font.pixelSize: root.px - 1 }
                            }
                            Column {
                                x: mateBadge.x + mateBadge.width + 10
                                width: Math.max(0, mateDot.x - x - 8)
                                anchors.verticalCenter: parent.verticalCenter
                                T { width: parent.width; elide: Text.ElideRight; text: mate.modelData.name; font.bold: true }
                                T { width: parent.width; elide: Text.ElideRight; text: root.label(mate.modelData.state); font.pixelSize: root.px - 2; opacity: 0.55 }
                            }
                            Dot { id: mateDot; anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; mode: mate.modelData.state }
                            MouseArea { id: mateArea; anchors.fill: parent; hoverEnabled: true; onClicked: { root.keys = false; root.peerAt = mate.index; root.choose(mate.modelData.id) } }
                        }
                    }
                    Scroller { view: roll }
                    T { visible: root.peers.length === 0; x: 6; y: roll.y + 4; width: parent.width - 12; wrapMode: Text.Wrap; text: root.word("No computer yet"); opacity: 0.4 }

                    Rectangle {
                        id: plus
                        readonly property bool on: root.pick === "+"
                        readonly property bool cur: root.keys && root.pane === "peers" && root.peerAt >= root.peers.length
                        y: selfBox.y - height - 10
                        width: parent.width
                        height: Math.round(root.px * 2.8)
                        radius: root.rad
                        color: on ? root.pale : plusArea.containsMouse ? root.soft : "transparent"
                        border.width: 1
                        border.color: on ? root.hi : cur ? root.tint(root.fg, 0.5) : root.line
                        Behavior on color { ColorAnimation { duration: root.quick } }
                        Row {
                            anchors.centerIn: parent
                            spacing: 8
                            G { anchors.verticalCenter: parent.verticalCenter; code: "f067"; color: root.hi; font.pixelSize: root.px - 1 }
                            T { anchors.verticalCenter: parent.verticalCenter; text: root.word("Add new computer"); font.bold: true }
                        }
                        MouseArea { id: plusArea; anchors.fill: parent; hoverEnabled: true; onClicked: { root.keys = false; root.addNew() } }
                    }

                    Rectangle {
                        id: selfBox
                        y: parent.height - height
                        width: parent.width
                        height: selfCol.height + 26
                        radius: root.rad
                        color: root.card
                        border.width: 1
                        border.color: root.line
                        Column {
                            id: selfCol
                            x: 14
                            y: 13
                            width: parent.width - 28
                            spacing: 3
                            T { text: root.word("THIS COMPUTER"); font.pixelSize: root.px - 2; font.letterSpacing: 1.5; opacity: 0.5 }
                            T { width: parent.width; elide: Text.ElideRight; text: root.me.name; font.bold: true }
                            T { width: parent.width; elide: Text.ElideRight; text: root.me.addr?.length ? root.me.addr.join("  ") : root.word("No network"); font.pixelSize: root.px - 1; opacity: 0.6 }
                            Item { width: 1; height: 6 }
                            T { text: root.word("CODE"); font.pixelSize: root.px - 2; font.letterSpacing: 1.5; opacity: 0.5 }
                            T { text: root.code(root.me.code); font.pixelSize: root.px + 9; font.bold: true; font.letterSpacing: 2; color: root.hi }
                        }
                    }
                }

                Item {
                    id: main
                    x: rail.x + rail.width + face.pad
                    y: face.headH
                    width: parent.width - x - face.pad
                    height: parent.height - y - face.pad

                    Column {
                        opacity: root.pick === "" ? 1 : 0
                        visible: opacity > 0
                        anchors.centerIn: parent
                        width: Math.min(parent.width - 60, Math.round(root.px * 34))
                        spacing: Math.round(root.px * 1.2)
                        Behavior on opacity { NumberAnimation { duration: root.slow } }
                        G { anchors.horizontalCenter: parent.horizontalCenter; code: "f1e0"; font.pixelSize: Math.round(root.px * 4); color: root.hi; opacity: 0.8 }
                        T {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            wrapMode: Text.Wrap
                            lineHeight: 1.3
                            text: root.peers.length ? root.word("Pick a computer on the left.") : root.word("Add a computer to share files with it.")
                            opacity: 0.55
                        }
                        Btn { anchors.horizontalCenter: parent.horizontalCenter; visible: root.peers.length === 0; label: root.word("Add new computer"); code: "f067"; fill: true; onTapped: root.addNew() }
                    }

                    Rectangle {
                        id: joinBox
                        opacity: root.pick === "+" ? 1 : 0
                        visible: opacity > 0
                        width: Math.min(parent.width, Math.round(root.px * 48))
                        height: Math.min(parent.height, joinCol.height + Math.round(root.px * 3.6))
                        radius: root.rad
                        color: root.card
                        border.width: 1
                        border.color: root.line
                        clip: true
                        Behavior on opacity { NumberAnimation { duration: root.slow } }
                        onVisibleChanged: if (visible) { digits.text = ""; address.text = "" }

                        Column {
                            id: joinCol
                            x: Math.round(root.px * 1.8)
                            y: Math.round(root.px * 1.8)
                            width: parent.width - x * 2
                            spacing: Math.round(root.px * 1.1)

                            T { text: root.word("Add new computer"); font.pixelSize: root.px + 3; font.bold: true }
                            T { width: parent.width; wrapMode: Text.Wrap; lineHeight: 1.35; opacity: 0.7; text: root.word("1. Open File Sharing on the other computer.") + "\n" + root.word("2. Type the code that it shows, here.") + "\n" + root.word("Each computer then lists the other one.") }
                            Item {
                                width: parent.width
                                height: Math.round(root.px * 2.4)
                                T { anchors.verticalCenter: parent.verticalCenter; text: root.word("FOUND ON THIS NETWORK"); font.pixelSize: root.px - 2; font.letterSpacing: 1.5; opacity: 0.5 }
                                Btn { anchors.right: parent.right; label: root.word("Search again"); code: "f021"; live: !root.seeking; onTapped: root.seek() }
                            }
                            Column {
                                width: parent.width
                                spacing: 4
                                Repeater {
                                    model: root.found
                                    Rectangle {
                                        id: hit
                                        required property var modelData
                                        readonly property string where: modelData.host + (modelData.port !== root.port ? ":" + modelData.port : "")
                                        readonly property bool on: address.text === where
                                        width: joinCol.width
                                        height: Math.round(root.px * 2.8)
                                        radius: Math.round(root.rad * 0.7)
                                        color: on ? root.pale : hitArea.containsMouse ? root.soft : "transparent"
                                        border.width: 1
                                        border.color: on ? root.hi : root.line
                                        Behavior on color { ColorAnimation { duration: root.quick } }
                                        G { id: hitSign; x: 12; anchors.verticalCenter: parent.verticalCenter; code: "f108"; color: root.hi }
                                        T { x: hitSign.x + hitSign.width + 10; anchors.verticalCenter: parent.verticalCenter; text: hit.modelData.name; font.bold: true }
                                        T { anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; text: hit.where; opacity: 0.6 }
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
                                    code: "f0c1"
                                    fill: true
                                    live: !root.pairing && address.text.trim() !== "" && digits.text.replace(/\D/g, "").length === 6
                                    onTapped: root.link(address.text, digits.text.replace(/\D/g, ""))
                                }
                                T { anchors.verticalCenter: parent.verticalCenter; width: Math.max(0, joinCol.width - goBtn.width - 14); wrapMode: Text.Wrap; text: root.word(root.pairNote) }
                            }
                        }
                    }

                    Item {
                        id: desk
                        property real rise: root.job ? bar.height + face.pad : 0
                        opacity: face.p ? 1 : 0
                        visible: opacity > 0
                        anchors.fill: parent
                        Behavior on opacity { NumberAnimation { duration: root.slow } }
                        Behavior on rise { NumberAnimation { duration: root.slow; easing.type: Easing.OutCubic } }

                        Pane {
                            id: paneA
                            width: Math.floor((parent.width - face.pad) / 2)
                            height: Math.max(0, parent.height - desk.rise)
                            side: "local"
                            badge: "f109"
                            title: root.word("This computer")
                            sub: root.me.name
                            path: root.localPath
                            items: root.localItems
                            sel: root.localSel
                            places: root.localSpots
                            trail: root.crumbs("local", root.localPath, "")
                            note: root.localNote
                            canBack: root.localBack.length > 0
                            canFwd: root.localFwd.length > 0
                            at: root.localAt
                            live: face.live
                            action: root.word("Copy files")
                            actionSign: "f061"
                            onActed: root.copy()
                        }
                        Pane {
                            id: paneB
                            x: paneA.width + face.pad
                            width: parent.width - x
                            height: paneA.height
                            side: "remote"
                            badge: "f108"
                            title: face.p ? face.p.name : ""
                            sub: face.p ? root.label(face.p.state) + "  ·  " + face.p.host : ""
                            path: root.remotePath
                            items: face.live ? root.remoteItems : []
                            sel: root.remoteSel
                            places: face.live ? root.remoteSpots : []
                            trail: root.crumbs("remote", root.remotePath, face.p ? face.p.name : "")
                            note: !face.p || face.live ? root.remoteNote : face.p.state === "removed" ? "The other computer removed this computer. Remove it here, then add it again." : "This computer is offline. Dolphin must run on it, with File Sharing on."
                            canBack: root.remoteBack.length > 0
                            canFwd: root.remoteFwd.length > 0
                            at: root.remoteAt
                            live: face.live
                            spare: tools.width + 10
                            action: root.word("Download files")
                            actionSign: "f060"
                            onActed: root.download()
                        }
                        Row {
                            id: tools
                            x: paneB.x + paneB.width - width - 10
                            y: paneB.y + Math.round((root.px * 3.3 - height) / 2)
                            spacing: 6
                            Btn {
                                visible: root.s("share_Confirm")
                                code: face.p && face.p.trust ? "f09c" : "f023"
                                label: root.word(face.p && face.p.trust ? "Always allowed" : "Asks first")
                                onTapped: root.tell({ cmd: "trust", id: root.pick, on: !(face.p && face.p.trust) })
                            }
                            Btn {
                                code: "f1f8"
                                label: root.sure ? root.word("Click again to remove") : ""
                                fill: root.sure
                                onTapped: {
                                    if (root.sure) { root.remove(root.pick); return }
                                    root.sure = true
                                    unsure.restart()
                                }
                            }
                        }

                        Rectangle {
                            id: bar
                            readonly property string mode: root.job ? String(root.job.state) : ""
                            y: parent.height - desk.rise + face.pad
                            width: parent.width
                            height: Math.round(root.px * 4.6)
                            visible: desk.rise > 1
                            opacity: Math.min(1, desk.rise / height)
                            radius: root.rad
                            color: root.card
                            border.width: 1
                            border.color: mode === "wait" ? root.tint(root.hi, 0.6) : root.line
                            Behavior on border.color { ColorAnimation { duration: root.slow } }
                            Rectangle {
                                id: barBadge
                                x: 12
                                anchors.verticalCenter: parent.verticalCenter
                                width: Math.round(root.px * 2.6)
                                height: width
                                radius: width / 2
                                color: root.pale
                                G { anchors.centerIn: parent; code: root.jobSign(); color: root.hi; font.pixelSize: root.px + 1 }
                            }
                            T { id: barHead; x: barBadge.x + barBadge.width + 12; y: Math.round(root.px * 0.75); width: Math.min(implicitWidth, Math.max(0, halt.x - x - 12)); elide: Text.ElideMiddle; text: root.jobHead(); font.bold: true }
                            T { x: barHead.x + barHead.width + 14; y: barHead.y + 1; width: Math.max(0, halt.x - x - 12); elide: Text.ElideRight; horizontalAlignment: Text.AlignRight; text: root.jobTail(); opacity: 0.6; font.pixelSize: root.px - 1 }
                            Meter { x: barHead.x; y: parent.height - Math.round(root.px * 1.3); width: Math.max(0, halt.x - x - 12); part: root.jobPart(); waiting: bar.mode === "wait"; faint: bar.mode === "fail" || bar.mode === "stop" }
                            Btn {
                                id: halt
                                x: parent.width - (root.busy ? width + 12 : 0)
                                visible: root.busy
                                anchors.verticalCenter: parent.verticalCenter
                                label: root.word(bar.mode === "wait" ? "Cancel" : "Stop")
                                code: "f04d"
                                onTapped: root.tell({ cmd: "stop" })
                            }
                        }
                    }
                }

                Rectangle {
                    visible: !!root.drag
                    z: 100
                    x: Math.max(0, Math.min(face.width - width, root.dragX + 14))
                    y: Math.max(0, Math.min(face.height - height, root.dragY + 12))
                    width: ghostRow.width + 22
                    height: Math.round(root.px * 2.3)
                    radius: height / 2
                    color: root.hi
                    opacity: root.dropSide !== "" ? 1 : 0.75
                    scale: root.dropSide !== "" ? 1.06 : 1
                    Behavior on opacity { NumberAnimation { duration: root.quick } }
                    Behavior on scale { NumberAnimation { duration: root.quick } }
                    Row {
                        id: ghostRow
                        anchors.centerIn: parent
                        spacing: 7
                        G { anchors.verticalCenter: parent.verticalCenter; code: "f0c5"; color: root.onHi; font.pixelSize: root.px - 1 }
                        T {
                            anchors.verticalCenter: parent.verticalCenter
                            color: root.onHi
                            font.bold: true
                            text: !root.drag ? "" : (root.drag.names.length === 1 ? String(root.drag.names[0]) : root.drag.names.length + " " + root.word("items")) + (root.dropSide === "" ? "" : "  →  " + (root.dropName !== "" ? root.dropName : root.dropSide === "remote" && face.p ? face.p.name : root.word("This computer")))
                        }
                    }
                }
            }
        }
    }
}
