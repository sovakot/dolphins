pragma Singleton
import QtQuick
import Quickshell
import "../Data/Dynamic"

Singleton {
    id: reveal

    property bool all: false
    property bool editor: false
    property rect desk: Qt.rect(0, 0, 0, 0)
    property bool shut: false
    property bool veiled: false
    property bool sure: true
    property real shade: veiled ? 0 : 1
    readonly property real glass: sure ? 1 : shade
    readonly property string paper: String(Config.values.dolphin_Background ?? "")
    readonly property bool still: paper === "" || /\.(mp4|mkv|webm|mov|avi|m4v)$/i.test(paper) || String(Config.values.lockscreen_UnlockTransition ?? "wave") === "none"
    readonly property int pause: still ? 150 : Math.round(Math.max(0, Number(Config.values.lockscreen_UnlockDuration ?? 1) || 0) * 1000) + 250
    readonly property int fade: Motion.span(Math.max(0, Number(Config.values.dolphin_UnlockFade ?? 600) || 0))

    property var live: ({})
    property bool held: false

    signal inspect(string key)
    signal player()
    signal stage(string name, bool on)

    function hold(key, value) {
        const next = Object.assign({}, live)
        next[key] = value
        live = next
    }
    function drop() { if (Object.keys(live).length) live = ({}) }

    function gate(locked) {
        shut = locked
        if (locked) {
            wait.stop()
            last.stop()
            sure = false
            veiled = true
            return
        }
        if (!veiled) { sure = true; return }
        if (Config.values.dolphin_WaitUnlock === false) { veiled = false; sure = true; return }
        if (!wait.running) wait.start()
    }
    function lift() {
        if (shut) return
        veiled = false
        last.restart()
    }

    Behavior on shade { NumberAnimation { duration: reveal.veiled ? 0 : reveal.fade; easing.type: Easing.OutCubic } }
    Timer { id: wait; interval: reveal.pause; onTriggered: reveal.lift() }
    Timer { id: last; interval: reveal.fade + 250; onTriggered: if (!reveal.shut) reveal.sure = true }
    Timer { interval: reveal.pause + reveal.fade + 3000; running: reveal.veiled && !reveal.shut; onTriggered: reveal.lift() }
}
