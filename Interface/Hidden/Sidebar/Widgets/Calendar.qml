import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import "../../../../Backend"

FloatingWindow {
    id: root

    signal gone()

    readonly property var words: ({
        zh: { name: "日历", task: "任务", event: "事件", holiday: "节日", class: "课程", calendar: "日历", schedule: "课表", weekly: "每周课表", new: "新建", today: "今天", add: "新建{x}", edit: "编辑{x}", date: "日期", day: "星期", start: "开始", end: "结束", yearly: "每年的这一天都会显示", done: "已完成", title: "标题", note: "描述（可选）", delete: "删除", cancel: "取消", save: "保存", color: "自定义颜色", dup: "复制" },
        en: { name: "Calendar", task: "Task", event: "Event", holiday: "Holiday", class: "Class", calendar: "Calendar", schedule: "Schedule", weekly: "Weekly schedule", new: "New", today: "Today", add: "New {x}", edit: "Edit {x}", date: "Date", day: "Day", start: "Start", end: "End", yearly: "Shows on this date every year", done: "Done", title: "Title", note: "Description (optional)", delete: "Delete", cancel: "Cancel", save: "Save", color: "Custom color", dup: "Duplicate" },
        ru: { name: "Календарь", task: "Задача", event: "Событие", holiday: "Праздник", class: "Занятие", calendar: "Календарь", schedule: "Расписание", weekly: "Расписание на неделю", new: "Создать", today: "Сегодня", add: "Создать: {x}", edit: "Изменить: {x}", date: "Дата", day: "День недели", start: "Начало", end: "Конец", yearly: "Показывается в этот день каждый год", done: "Выполнено", title: "Название", note: "Описание (необязательно)", delete: "Удалить", cancel: "Отмена", save: "Сохранить", color: "Свой цвет", dup: "Дублировать" },
        vi: { name: "Lịch", task: "Nhiệm vụ", event: "Sự kiện", holiday: "Ngày lễ", class: "Lớp học", calendar: "Lịch", schedule: "Thời khóa biểu", weekly: "Thời khóa biểu tuần", new: "Thêm mới", today: "Hôm nay", add: "Thêm: {x}", edit: "Sửa: {x}", date: "Ngày", day: "Thứ", start: "Bắt đầu", end: "Kết thúc", yearly: "Hiển thị vào ngày này hằng năm", done: "Đã xong", title: "Tiêu đề", note: "Mô tả (tùy chọn)", delete: "Xóa", cancel: "Hủy", save: "Lưu", color: "Màu tùy chỉnh", dup: "Nhân bản" },
        mn: { name: "Хуанли", task: "Даалгавар", event: "Үйл явдал", holiday: "Баяр", class: "Хичээл", calendar: "Хуанли", schedule: "Хуваарь", weekly: "Долоо хоногийн хуваарь", new: "Шинэ", today: "Өнөөдөр", add: "Шинэ: {x}", edit: "Засах: {x}", date: "Огноо", day: "Гараг", start: "Эхлэх", end: "Дуусах", yearly: "Жил бүр энэ өдөр харагдана", done: "Дууссан", title: "Гарчиг", note: "Тайлбар (заавал биш)", delete: "Устгах", cancel: "Болих", save: "Хадгалах", color: "Өөр өнгө", dup: "Хуулах" },
        sr: { name: "Календар", task: "Задатак", event: "Догађај", holiday: "Празник", class: "Час", calendar: "Календар", schedule: "Распоред", weekly: "Недељни распоред", new: "Ново", today: "Данас", add: "Ново: {x}", edit: "Измени: {x}", date: "Датум", day: "Дан", start: "Почетак", end: "Крај", yearly: "Приказује се овог дана сваке године", done: "Завршено", title: "Наслов", note: "Опис (опционо)", delete: "Обриши", cancel: "Откажи", save: "Сачувај", color: "Прилагођена боја", dup: "Дуплирај" },
        ja: { name: "カレンダー", task: "タスク", event: "予定", holiday: "記念日", class: "授業", calendar: "カレンダー", schedule: "時間割", weekly: "週間時間割", new: "新規", today: "今日", add: "新規{x}", edit: "{x}を編集", date: "日付", day: "曜日", start: "開始", end: "終了", yearly: "毎年この日に表示されます", done: "完了", title: "タイトル", note: "説明（任意）", delete: "削除", cancel: "キャンセル", save: "保存", color: "カスタムカラー", dup: "複製" },
        ko: { name: "캘린더", task: "할 일", event: "일정", holiday: "기념일", class: "수업", calendar: "캘린더", schedule: "시간표", weekly: "주간 시간표", new: "새로 만들기", today: "오늘", add: "새 {x}", edit: "{x} 편집", date: "날짜", day: "요일", start: "시작", end: "종료", yearly: "매년 이 날짜에 표시됩니다", done: "완료", title: "제목", note: "설명 (선택)", delete: "삭제", cancel: "취소", save: "저장", color: "사용자 지정 색", dup: "복제" },
        fi: { name: "Kalenteri", task: "Tehtävä", event: "Tapahtuma", holiday: "Juhlapäivä", class: "Oppitunti", calendar: "Kalenteri", schedule: "Lukujärjestys", weekly: "Viikon lukujärjestys", new: "Uusi", today: "Tänään", add: "Uusi: {x}", edit: "Muokkaa: {x}", date: "Päivämäärä", day: "Viikonpäivä", start: "Alkaa", end: "Päättyy", yearly: "Näkyy tänä päivänä joka vuosi", done: "Valmis", title: "Otsikko", note: "Kuvaus (valinnainen)", delete: "Poista", cancel: "Peruuta", save: "Tallenna", color: "Oma väri", dup: "Monista" }
    })
    readonly property var locales: ({ zh: "zh_CN", en: "en_US", ru: "ru_RU", vi: "vi_VN", mn: "mn_MN", sr: "sr_RS", ja: "ja_JP", ko: "ko_KR", fi: "fi_FI" })
    readonly property var palette: ["#8fa3b8", "#e57ab8", "#6fd39a", "#e8c86a", "#ee9a5c", "#a98be8", "#e86f86", "#7aa2e8"]
    readonly property var types: ["task", "event", "holiday"]
    readonly property var order: ({ holiday: 0, event: 1, task: 2 })
    readonly property var fields: ({ task: ["kinds", "date", "done"], event: ["kinds", "date", "time"], holiday: ["kinds", "date", "yearly"], class: ["day", "time"] })

    readonly property bool follow: kit.s("calendar_FollowTheme")
    readonly property real z: Math.max(0.5, Math.min(3, kit.s("calendar_Scale")))
    readonly property color back: follow ? kit.col("Background") : kit.col(kit.s("calendar_Color"))
    readonly property color ink: follow ? kit.col("Text") : kit.col(kit.s("calendar_TextColor"))
    readonly property color card: follow ? kit.col("Accent") : kit.col(kit.s("calendar_CardColor"))
    readonly property color lit: follow ? kit.col("Active") : ink
    readonly property color onLit: follow ? kit.col("Background") : "#000000"
    readonly property color muted: Qt.alpha(ink, 0.52)
    readonly property color faint: Qt.alpha(ink, 0.32)
    readonly property color line: Qt.alpha(ink, 0.10)
    readonly property color hover: Qt.alpha(ink, 0.06)
    readonly property color active: Qt.alpha(ink, 0.12)
    readonly property color danger: "#e0806f"
    readonly property string fam: kit.s("calendar_Font") || (follow ? kit.font : "sans-serif")
    readonly property string wall: kit.s("calendar_Background")
    readonly property string badge: kit.s("calendar_Icon")
    readonly property int slideTime: Motion.span(kit.s("calendar_SlideTime"))
    readonly property string lang: words[kit.lang] ? kit.lang : "en"
    readonly property var loc: Qt.locale(locales[lang] ?? "en_US")
    readonly property string today: ymd(Now.date)

    property var items: []
    property var classes: []
    property int rev: 0
    property string written: ""
    property string view: kit.s("calendar_View") === "week" ? "week" : "month"
    property var ref: new Date(Now.date.getFullYear(), Now.date.getMonth(), 1)
    property var editing: null
    property string mode: "task"
    property string paint: palette[0]
    property bool custom: false
    property string dayKey: ""
    property string modal: ""

    function px(n) { return Math.round(n * z) }
    function url(p) { return p === "" ? "" : p.startsWith("/") ? "file://" + p : p.startsWith("~") ? "file://" + Quickshell.env("HOME") + p.slice(1) : Qt.resolvedUrl("../../../../" + p) }
    function t(k) { return (words[lang] ?? words.en)[k] ?? words.en[k] }
    function pad(n) { return String(n).padStart(2, "0") }
    function ymd(d) { return d.getFullYear() + "-" + pad(d.getMonth() + 1) + "-" + pad(d.getDate()) }
    function mins(v) { return v ? Number(v.slice(0, 2)) * 60 + Number(v.slice(3, 5)) : 0 }
    function hhmm(m) { const c = Math.max(0, Math.min(m, 1439)); return pad(Math.floor(c / 60)) + ":" + pad(c % 60) }
    function later(s, e) { return mins(e) > mins(s) ? e : hhmm(mins(s) + 60) }
    function uid() { return Date.now().toString(36) + Math.random().toString(36).slice(2, 6) }
    function weekday(d) { return (d.getDay() + 6) % 7 }
    function goodTime(v) { return /^([01]\d|2[0-3]):[0-5]\d$/.test(v ?? "") }
    function goodDate(v) { return /^\d{4}-\d\d-\d\d$/.test(v ?? "") && !isNaN(new Date(v + "T00:00").getTime()) }
    function goodHex(v) { return /^#[0-9a-fA-F]{6}$/.test(v ?? "") }
    function dayName(i, long) { return loc.dayName((i + 1) % 7, long ? Locale.LongFormat : Locale.ShortFormat) }
    function cap(s) { return s.charAt(0).toUpperCase() + s.slice(1) }
    function monthTitle(d) {
        const y = d.getFullYear(), m = d.getMonth()
        if (lang === "zh" || lang === "ja") return y + "年" + (m + 1) + "月"
        if (lang === "ko") return y + "년 " + (m + 1) + "월"
        return cap(loc.standaloneMonthName(m, Locale.LongFormat)) + " " + y
    }
    function dayTitle(k) {
        const d = new Date(k + "T00:00"), w = dayName(weekday(d), true), m = d.getMonth(), n = d.getDate()
        if (lang === "zh" || lang === "ja") return (m + 1) + "月" + n + "日" + w
        if (lang === "ko") return (m + 1) + "월 " + n + "일 " + w
        if (lang === "en") return w + ", " + loc.monthName(m, Locale.LongFormat) + " " + n
        return cap(w) + ", " + n + " " + loc.monthName(m, Locale.LongFormat)
    }
    function mix(c, p, a) {
        const al = p + (1 - p) * a
        return Qt.rgba(c.r * p / al, c.g * p / al, c.b * p / al, al)
    }

    function item(r) {
        const type = types.includes(r.type) ? r.type : "task", start = type === "event" ? (goodTime(r.start) ? r.start : "09:00") : ""
        return {
            id: r.id || uid(), type: type, title: String(r.title || "—"),
            date: goodDate(r.date) ? r.date : ymd(new Date()),
            start: start, end: start ? later(start, goodTime(r.end) ? r.end : "") : "",
            color: goodHex(r.color) ? r.color : palette[0], note: String(r.note ?? ""),
            done: r.done === true || r.done === "true"
        }
    }
    function lesson(r) {
        const start = goodTime(r.start) ? r.start : "08:00"
        return {
            id: r.id || uid(), title: String(r.title || "—"),
            day: Math.min(6, Math.max(0, Number(r.day) || 0)),
            start: start, end: later(start, goodTime(r.end) ? r.end : ""),
            color: goodHex(r.color) ? r.color : palette[5], note: String(r.note ?? "")
        }
    }
    function read(text) {
        if (text === written) return
        let data = {}
        try { data = JSON.parse(text || "{}") } catch (e) { return }
        items = (data.items ?? []).map(item)
        classes = (data.classes ?? []).map(lesson)
        rev++
    }
    function save() {
        written = JSON.stringify({ items: items, classes: classes }, null, 4) + "\n"
        store.setText(written)
        rev++
    }
    function on(k, r) {
        return items.filter(i => i.type === "holiday" ? i.date.slice(5) === k.slice(5) : i.date === k)
            .sort((a, b) => order[a.type] - order[b.type] || mins(a.start) - mins(b.start))
    }
    function classesOn(day, r) { return classes.filter(c => c.day === day).sort((a, b) => mins(a.start) - mins(b.start)) }
    function lanes(boxes) {
        let cols = [], group = [], last = 0
        const flush = () => { group.forEach(b => b.n = cols.length); cols = []; group = [] }
        for (const b of boxes) {
            if (b.top >= last) flush()
            let i = cols.findIndex(e => e <= b.top)
            if (i < 0) i = cols.length
            cols[i] = b.bottom
            b.lane = i
            group.push(b)
            last = Math.max(last, b.bottom)
        }
        flush()
        return boxes
    }

    function go(n) {
        const now = Now.date
        const dir = n || Math.sign((now.getFullYear() - ref.getFullYear()) * 12 + now.getMonth() - ref.getMonth())
        ref = n ? new Date(ref.getFullYear(), ref.getMonth() + n, 1) : new Date(now.getFullYear(), now.getMonth(), 1)
        stage.show(ref, dir)
        heading.nudge(dir)
    }
    function setView(v) {
        if (v === view) return
        view = v
        stage.show(ref, 0)
        heading.nudge(0)
    }
    function toggle(i) {
        const at = items.findIndex(v => v.id === i.id)
        if (at < 0) return
        items[at].done = !items[at].done
        save()
    }
    function showDay(k) {
        dayKey = k
        modal = "day"
    }
    function edit(kind, x) {
        editing = { kind: kind, id: x.id ?? null }
        titleIn.text = x.title ?? ""
        noteIn.text = x.note ?? ""
        dateIn.text = x.date ?? ymd(new Date())
        dayPick.value = x.day ?? weekday(new Date())
        startIn.text = x.start || "09:00"
        endIn.text = x.end || "10:00"
        doneBox.checked = !!x.done
        paint = x.color ?? palette[kind === "class" ? 5 : 0]
        custom = !palette.includes(paint)
        hexIn.text = paint
        mode = kind === "class" ? "class" : x.type
        modal = "edit"
        titleIn.forceActiveFocus()
    }
    function commit() {
        const name = titleIn.text.trim()
        if (!name) return titleIn.forceActiveFocus()
        const x = { id: editing.id, title: name, color: paint, note: noteIn.text.trim(), start: startIn.text, end: endIn.text }
        const isClass = mode === "class"
        const made = isClass ? lesson(Object.assign(x, { day: dayPick.value })) : item(Object.assign(x, { type: mode, date: dateIn.text, done: doneBox.checked }))
        const list = isClass ? classes : items
        const at = list.findIndex(v => v.id === made.id)
        if (at < 0) list.push(made)
        else list.splice(at, 1, made)
        save()
        close()
    }
    function remove() {
        const list = mode === "class" ? classes : items
        const at = list.findIndex(v => v.id === editing.id)
        if (at >= 0) list.splice(at, 1)
        save()
        close()
    }
    function duplicate() {
        const found = (mode === "class" ? classes : items).find(v => v.id === editing.id)
        if (found) edit(editing.kind, Object.assign({}, found, { id: null }))
    }
    function close() {
        modal = ""
        keys.forceActiveFocus()
    }
    function shift(input, d) {
        if (input === dateIn) {
            const v = goodDate(dateIn.text) ? new Date(dateIn.text + "T00:00") : new Date()
            dateIn.text = ymd(new Date(v.getFullYear(), v.getMonth(), v.getDate() + d))
        } else {
            const v = goodTime(input.text) ? mins(input.text) : 9 * 60
            input.text = hhmm(Math.round((v + d * 15) / 15) * 15)
        }
    }

    title: "dolphin-calendar"
    implicitWidth: Math.round((Quickshell.screens[0]?.width ?? 1440) * kit.s("calendar_Width"))
    implicitHeight: Math.round((Quickshell.screens[0]?.height ?? 900) * kit.s("calendar_Height"))
    color: back
    onVisibleChanged: if (!visible) gone()
    Behavior on color { ColorAnimation { duration: Motion.time } }

    Kit {
        id: kit
        base: ({
            calendar_Width: 0.7, calendar_Height: 0.75, calendar_X: 0.15, calendar_Y: 0.125, calendar_Scale: 1,
            calendar_FollowTheme: false, calendar_Color: "#000000", calendar_TextColor: "#eaeaea", calendar_CardColor: "#0e0e0e",
            calendar_Font: "", calendar_Icon: "Data/Static/Images/Calendar/calendar.jpg", calendar_Background: "", calendar_BackgroundDim: 0.6, calendar_View: "month",
            calendar_HourHeight: 52, calendar_SlideTime: 320
        })
    }

    FileView {
        id: store
        path: Qt.resolvedUrl("../../../../Data/Dynamic/calendar.json")
        blockLoading: true
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: root.read(text())
    }

    Component.onCompleted: { root.read(store.text()); stage.show(root.ref, -2) }

    Image {
        anchors.fill: parent
        visible: root.wall !== ""
        source: root.url(root.wall)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
    }
    Rectangle {
        anchors.fill: parent
        visible: root.wall !== ""
        color: Qt.alpha(root.back, Math.max(0, Math.min(1, kit.s("calendar_BackgroundDim"))))
    }

    readonly property var snappy: [0.2, 0.9, 0.3, 1, 1, 1]

    component Txt: Text {
        font.family: root.fam
        font.pixelSize: root.px(13)
        color: root.ink
        Behavior on color { ColorAnimation { duration: Motion.time } }
    }

    component Btn: Rectangle {
        id: btn
        property string label: ""
        property bool primary: false
        property bool framed: true
        property color tone: root.muted
        signal hit()
        implicitWidth: btnText.implicitWidth + root.px(28)
        implicitHeight: root.px(30)
        radius: root.px(8)
        color: primary ? (btnArea.containsMouse ? Qt.darker(root.lit, 1.18) : root.lit) : (btnArea.containsMouse ? root.hover : "transparent")
        border.width: framed && !primary ? 1 : 0
        border.color: root.line
        scale: btnArea.pressed ? 0.95 : 1
        Behavior on scale { NumberAnimation { duration: Motion.span(100) } }
        Behavior on color { ColorAnimation { duration: Motion.span(120) } }
        Txt {
            id: btnText
            anchors.centerIn: parent
            text: btn.label
            font.bold: btn.primary
            color: btn.primary ? root.onLit : (btnArea.containsMouse ? root.ink : btn.tone)
        }
        MouseArea { id: btnArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: btn.hit() }
    }

    component Seg: Rectangle {
        id: seg
        property var keys: []
        property var names: []
        property string current: ""
        property bool stretch: false
        signal pick(string key)
        implicitWidth: segRow.implicitWidth + 4
        implicitHeight: root.px(30)
        radius: root.px(9)
        color: "transparent"
        border.width: 1
        border.color: root.line
        Row {
            id: segRow
            anchors.centerIn: parent
            Repeater {
                model: seg.keys
                Rectangle {
                    id: sb
                    required property string modelData
                    required property int index
                    readonly property bool on: seg.current === modelData
                    width: seg.stretch ? (seg.width - 4) / Math.max(1, seg.keys.length) : sbText.implicitWidth + root.px(24)
                    height: seg.height - 4
                    radius: root.px(6)
                    color: on ? root.active : "transparent"
                    scale: sbArea.pressed ? 0.95 : 1
                    Behavior on color { ColorAnimation { duration: Motion.span(120) } }
                    Behavior on scale { NumberAnimation { duration: Motion.span(100) } }
                    Txt { id: sbText; anchors.centerIn: parent; text: seg.names[sb.index] ?? sb.modelData; color: sb.on || sbArea.containsMouse ? root.ink : root.muted }
                    MouseArea { id: sbArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: seg.pick(sb.modelData) }
                }
            }
        }
    }

    component Field: Rectangle {
        id: fd
        property alias input: fdIn
        property alias text: fdIn.text
        property string hint: ""
        property string mask: ""
        signal step(int d)
        signal enter()
        implicitHeight: root.px(36)
        radius: root.px(8)
        color: Qt.rgba(0, 0, 0, 0.35)
        border.width: 1
        border.color: fdIn.activeFocus ? root.muted : root.line
        Behavior on border.color { ColorAnimation { duration: Motion.span(120) } }
        TextInput {
            id: fdIn
            anchors.fill: parent
            anchors.leftMargin: root.px(10)
            anchors.rightMargin: root.px(10)
            verticalAlignment: TextInput.AlignVCenter
            font.family: root.fam
            font.pixelSize: root.px(13)
            color: root.ink
            selectionColor: root.active
            selectedTextColor: root.ink
            clip: true
            inputMask: fd.mask
            Keys.onUpPressed: fd.step(1)
            Keys.onDownPressed: fd.step(-1)
            Keys.onReturnPressed: fd.enter()
            Keys.onEnterPressed: fd.enter()
            Keys.onEscapePressed: root.close()
        }
        Txt {
            anchors.left: parent.left
            anchors.leftMargin: root.px(10)
            anchors.verticalCenter: parent.verticalCenter
            visible: fdIn.text === "" && fd.mask === ""
            text: fd.hint
            color: root.faint
        }
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.NoButton; cursorShape: Qt.IBeamCursor }
    }

    component Label: Column {
        property string label: ""
        spacing: root.px(5)
        Txt { text: parent.label; font.pixelSize: root.px(11); color: root.muted }
    }

    component Check: Item {
        id: ck
        property color tint: root.ink
        property bool on: false
        property real size: root.px(12)
        width: size
        height: size
        Rectangle {
            anchors.fill: parent
            radius: root.px(3)
            color: ck.on ? ck.tint : "transparent"
            border.width: Math.max(1, root.px(1.5))
            border.color: ck.tint
            Behavior on color { ColorAnimation { duration: Motion.span(120) } }
        }
        Shape {
            anchors.fill: parent
            visible: ck.on
            scale: ck.on ? 1 : 0
            preferredRendererType: Shape.CurveRenderer
            Behavior on scale { NumberAnimation { duration: Motion.span(180); easing.type: Easing.OutBack } }
            ShapePath {
                strokeColor: "#000000"
                strokeWidth: Math.max(1, root.px(1.5))
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                joinStyle: ShapePath.RoundJoin
                startX: ck.size * 0.22; startY: ck.size * 0.52
                PathLine { x: ck.size * 0.42; y: ck.size * 0.72 }
                PathLine { x: ck.size * 0.78; y: ck.size * 0.28 }
            }
        }
    }

    component Chip: Rectangle {
        id: cp
        property var info: ({})
        property bool big: false
        property bool more: false
        property string moreText: ""
        signal open()
        signal expand()
        readonly property color tint: info.color ?? root.ink
        readonly property bool isTask: !more && info.type === "task"
        readonly property bool isEvent: !more && info.type === "event"
        readonly property bool isHoliday: !more && info.type === "holiday"
        height: big ? root.px(32) : root.px(20)
        radius: root.px(5)
        clip: true
        opacity: !more && info.done ? 0.45 : 1
        color: isHoliday ? root.mix(tint, cpArea.containsMouse ? 0.24 : 0.16, 0) : (cpArea.containsMouse ? Qt.alpha(more ? root.ink : tint, 0.10) : "transparent")
        Behavior on opacity { NumberAnimation { duration: Motion.span(150) } }
        Behavior on color { ColorAnimation { duration: Motion.span(120) } }
        Rectangle { visible: cp.isTask; width: root.px(2); height: parent.height; color: cp.tint }
        MouseArea {
            id: cpArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: cp.more ? cp.expand() : cp.open()
        }
        Row {
            anchors.verticalCenter: parent.verticalCenter
            x: cp.more ? (parent.width - width) / 2 : (cp.isTask ? root.px(8) : root.px(6))
            width: cp.more ? implicitWidth : parent.width - x - root.px(6)
            spacing: root.px(6)
            Rectangle { id: dot; visible: cp.isEvent; anchors.verticalCenter: parent.verticalCenter; width: root.px(6); height: width; radius: width / 2; color: cp.tint }
            Check {
                id: box
                visible: cp.isTask
                anchors.verticalCenter: parent.verticalCenter
                tint: cp.tint
                on: !!cp.info.done
                MouseArea { anchors.fill: parent; anchors.margins: -root.px(4); cursorShape: Qt.PointingHandCursor; onClicked: root.toggle(cp.info) }
            }
            Txt {
                id: when
                visible: cp.isEvent
                anchors.verticalCenter: parent.verticalCenter
                text: cp.info.start ?? ""
                font.pixelSize: root.px(cp.big ? 11.5 : 10.5)
                font.features: ({ "tnum": 1 })
                color: root.muted
            }
            Txt {
                anchors.verticalCenter: parent.verticalCenter
                width: cp.more ? implicitWidth : Math.max(0, parent.width - (box.visible ? box.width + parent.spacing : 0) - (cp.isEvent ? dot.width + when.implicitWidth + parent.spacing * 2 : 0))
                text: cp.more ? cp.moreText : (cp.info.title ?? "")
                elide: Text.ElideRight
                font.pixelSize: root.px(cp.big ? 12.5 : 11.5)
                font.bold: cp.more
                font.letterSpacing: cp.more ? 0.6 : 0
                font.strikeout: !cp.more && !!cp.info.done
                color: cp.more ? (cpArea.containsMouse ? root.ink : root.muted) : root.ink
            }
        }
    }

    component MonthPage: Item {
        id: mp
        property var first: new Date()
        readonly property real dowH: root.px(26)
        readonly property real cw: width / 7
        readonly property real ch: Math.max(1, (height - dowH) / 6)
        readonly property real chipH: root.px(20)
        readonly property int fit: Math.max(1, Math.floor((ch - root.px(12) - root.px(24) - root.px(4) + root.px(3)) / (chipH + root.px(3))))
        readonly property var days: {
            const f = first, lead = root.weekday(f)
            return Array.from({ length: 42 }, (_, i) => new Date(f.getFullYear(), f.getMonth(), i + 1 - lead))
        }

        Repeater {
            model: 7
            Item {
                required property int index
                x: index * mp.cw
                width: mp.cw
                height: mp.dowH
                Txt { x: root.px(10); anchors.verticalCenter: parent.verticalCenter; text: root.dayName(parent.index, false); font.pixelSize: root.px(11); color: root.muted }
            }
        }

        Repeater {
            model: mp.days
            Rectangle {
                id: cell
                required property var modelData
                required property int index
                readonly property string key: root.ymd(modelData)
                readonly property bool other: modelData.getMonth() !== mp.first.getMonth()
                readonly property bool now: key === root.today
                readonly property var list: root.on(key, root.rev)
                readonly property bool over: list.length > mp.fit
                readonly property var shown: over ? list.slice(0, Math.max(1, mp.fit - 1)) : list
                x: (index % 7) * mp.cw
                y: mp.dowH + Math.floor(index / 7) * mp.ch
                width: mp.cw
                height: mp.ch
                color: cellArea.pressed ? root.active : (cellArea.containsMouse ? root.hover : "transparent")
                Behavior on color { ColorAnimation { duration: Motion.span(120) } }

                MouseArea { id: cellArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.edit("item", { type: "task", date: cell.key }) }

                Item {
                    anchors.fill: parent
                    anchors.margins: root.px(6)
                    opacity: cell.other ? 0.35 : 1

                    Rectangle {
                        id: num
                        anchors.right: parent.right
                        width: root.px(24)
                        height: width
                        radius: width / 2
                        color: cell.now ? root.lit : "transparent"
                        Txt {
                            anchors.centerIn: parent
                            text: cell.modelData.getDate()
                            font.pixelSize: root.px(12)
                            font.bold: cell.now
                            color: cell.now ? root.onLit : root.ink
                        }
                    }

                    Column {
                        y: num.height + root.px(4)
                        width: parent.width
                        spacing: root.px(3)
                        Repeater {
                            model: cell.shown
                            Chip {
                                required property var modelData
                                width: parent.width
                                info: modelData
                                onOpen: root.edit("item", modelData)
                            }
                        }
                        Chip {
                            visible: cell.over
                            width: parent.width
                            more: true
                            moreText: "… +" + (cell.list.length - cell.shown.length)
                            onExpand: root.showDay(cell.key)
                        }
                    }
                }
            }
        }

        Repeater {
            model: 6
            Rectangle { required property int index; y: mp.dowH + index * mp.ch - 1; width: mp.width; height: 1; color: root.line }
        }
        Rectangle { y: mp.dowH + 6 * mp.ch - 1; width: mp.width; height: 1; color: root.line }
        Rectangle { width: mp.width; height: 1; color: root.line }
        Repeater {
            model: 6
            Rectangle { required property int index; x: (index + 1) * mp.cw - 1; width: 1; height: mp.height; color: root.line }
        }
    }

    component WeekPage: Item {
        Flickable {
        id: wk
        anchors.fill: parent
        readonly property real hour: root.px(kit.s("calendar_HourHeight"))
        readonly property real headH: root.px(34)
        readonly property real hoursW: root.px(48)
        readonly property int from: Math.min(8, ...root.classes.map(c => Math.floor(root.mins(c.start) / 60)), root.rev * 0 + 8)
        readonly property int to: Math.max(20, ...root.classes.map(c => Math.ceil(root.mins(c.end) / 60)), root.rev * 0 + 20)
        readonly property real colW: (contentWidth - hoursW) / 7
        readonly property int minute: Now.date.getHours() * 60 + Now.date.getMinutes() - from * 60
        readonly property int todayCol: root.weekday(Now.date)
        contentWidth: Math.max(width, root.px(640))
        contentHeight: headH + (to - from) * hour
        boundsBehavior: Flickable.StopAtBounds
        clip: true

        Item {
            y: wk.headH
            width: wk.contentWidth
            height: (wk.to - wk.from) * wk.hour

            Repeater {
                model: wk.to - wk.from
                Txt {
                    required property int index
                    x: 0
                    width: wk.hoursW - root.px(8)
                    y: index * wk.hour - (index ? root.px(6) : 0)
                    horizontalAlignment: Text.AlignRight
                    text: root.pad(wk.from + index) + ":00"
                    font.pixelSize: root.px(10)
                    color: root.faint
                }
            }

            Repeater {
                model: 7
                Item {
                    id: col
                    required property int index
                    readonly property var boxes: root.lanes(root.classesOn(index, root.rev).map(c => ({ c: c, top: root.mins(c.start), bottom: root.mins(c.end) })))
                    readonly property bool isToday: index === wk.todayCol
                    x: wk.hoursW + index * wk.colW
                    width: wk.colW
                    height: parent.height

                    Rectangle { anchors.fill: parent; color: col.isToday ? root.hover : "transparent" }
                    Rectangle { width: 1; height: parent.height; color: root.line }
                    Repeater {
                        model: wk.to - wk.from
                        Rectangle { required property int index; y: (index + 1) * wk.hour - 1; width: col.width; height: 1; color: root.line }
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.CrossCursor
                        onClicked: e => {
                            const start = wk.from * 60 + Math.floor(e.y / col.height * (wk.to - wk.from) * 2) * 30
                            root.edit("class", { day: col.index, start: root.hhmm(start), end: root.hhmm(start + 60) })
                        }
                    }

                    Repeater {
                        model: col.boxes
                        Rectangle {
                            id: lessonBox
                            required property var modelData
                            readonly property color tint: modelData.c.color
                            x: modelData.lane * col.width / modelData.n + root.px(3)
                            y: (modelData.top - wk.from * 60) * wk.hour / 60 - (boxArea.containsMouse ? 1 : 0)
                            width: col.width / modelData.n - root.px(6)
                            height: Math.max(root.px(8), (modelData.bottom - modelData.top) * wk.hour / 60 - root.px(3))
                            radius: root.px(6)
                            clip: true
                            color: root.mix(tint, boxArea.containsMouse ? 0.22 : 0.14, 0.55)
                            Behavior on y { NumberAnimation { duration: Motion.span(150); easing.type: Easing.OutCubic } }
                            Behavior on color { ColorAnimation { duration: Motion.span(120) } }
                            Rectangle { width: root.px(3); height: parent.height; color: lessonBox.tint }
                            Column {
                                x: root.px(11)
                                y: root.px(5)
                                width: parent.width - root.px(19)
                                spacing: root.px(1)
                                Txt { width: parent.width; text: lessonBox.modelData.c.title; font.pixelSize: root.px(12); font.bold: true; elide: Text.ElideRight }
                                Txt { text: lessonBox.modelData.c.start + " – " + lessonBox.modelData.c.end; font.pixelSize: root.px(10.5); color: root.muted; font.features: ({ "tnum": 1 }) }
                                Txt { visible: text !== ""; width: parent.width; text: lessonBox.modelData.c.note; font.pixelSize: root.px(10.5); color: root.muted; wrapMode: Text.Wrap }
                            }
                            MouseArea { id: boxArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.edit("class", lessonBox.modelData.c) }
                        }
                    }

                    Rectangle {
                        visible: col.isToday && wk.minute >= 0 && wk.minute < (wk.to - wk.from) * 60
                        y: wk.minute * wk.hour / 60
                        width: col.width
                        height: Math.max(1, root.px(1.5))
                        color: root.ink
                    }
                }
            }
        }

        Rectangle {
            y: wk.contentY
            width: wk.contentWidth
            height: wk.headH
            z: 3
            color: Qt.alpha(root.back, 0.85)
            Rectangle { width: parent.width; height: 1; color: root.line }
            Rectangle { y: parent.height - 1; width: parent.width; height: 1; color: root.line }
            Repeater {
                model: 7
                Txt {
                    required property int index
                    x: wk.hoursW + index * wk.colW
                    width: wk.colW
                    height: wk.headH
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: root.dayName(index, false)
                    font.pixelSize: root.px(12)
                    font.bold: index === wk.todayCol
                    color: index === wk.todayCol ? root.ink : root.muted
                }
            }
        }
        }
        Scroller { view: wk }
    }

    Component { id: weekComp; WeekPage {} }

    Item {
        id: keys
        anchors.fill: parent
        focus: true
        Component.onCompleted: forceActiveFocus()
        Keys.onPressed: e => {
            if (e.key === Qt.Key_Escape) {
                if (root.modal !== "") root.close()
                else root.visible = false
            } else if (root.modal === "" && root.view === "month" && e.key === Qt.Key_Left) root.go(-1)
            else if (root.modal === "" && root.view === "month" && e.key === Qt.Key_Right) root.go(1)
            else return
            e.accepted = true
        }

        Item {
            id: header
            width: parent.width
            height: root.px(54)

            Image {
                id: badgeImg
                x: root.px(16)
                anchors.verticalCenter: parent.verticalCenter
                visible: root.badge !== "" && status !== Image.Error
                width: visible ? root.px(22) : 0
                height: root.px(22)
                source: root.url(root.badge)
                sourceSize: Qt.size(96, 96)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                smooth: true
                mipmap: true
            }

            Row {
                id: nav
                x: badgeImg.visible ? badgeImg.x + badgeImg.width + root.px(12) : root.px(16)
                anchors.verticalCenter: parent.verticalCenter
                spacing: root.px(4)
                visible: root.view === "month"
                Btn { label: "‹"; implicitWidth: root.px(30); onHit: root.go(-1) }
                Btn { label: "›"; implicitWidth: root.px(30); onHit: root.go(1) }
                Btn { label: root.t("today"); onHit: root.go(0) }
            }

            Txt {
                id: heading
                function nudge(d) {
                    nudgeAnim.from = d * 10
                    nudgeAnim.restart()
                    fadeAnim.restart()
                }
                property real shiftX: 0
                x: (nav.visible ? nav.x + nav.width + root.px(14) : nav.x) + shiftX
                anchors.verticalCenter: parent.verticalCenter
                text: root.view === "month" ? root.monthTitle(root.ref) : root.t("weekly")
                font.pixelSize: root.px(18)
                font.weight: Font.DemiBold
                NumberAnimation { id: nudgeAnim; target: heading; property: "shiftX"; to: 0; duration: Motion.span(240); easing.type: Easing.BezierSpline; easing.bezierCurve: root.snappy }
                NumberAnimation { id: fadeAnim; target: heading; property: "opacity"; from: 0; to: 1; duration: Motion.span(240); easing.type: Easing.OutCubic }
            }

            Row {
                anchors.right: parent.right
                anchors.rightMargin: root.px(16)
                anchors.verticalCenter: parent.verticalCenter
                spacing: root.px(8)
                Seg {
                    keys: ["month", "week"]
                    names: [root.t("calendar"), root.t("schedule")]
                    current: root.view
                    onPick: k => root.setView(k)
                }
                Btn {
                    label: "+ " + root.t("new")
                    primary: true
                    onHit: root.view === "month" ? root.edit("item", { type: "task" }) : root.edit("class", { start: "08:00", end: "09:00" })
                }
            }
        }

        Item {
            id: stage
            property int front: 0
            readonly property var pages: [pageA, pageB]
            anchors.top: header.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            clip: true

            function show(first, dir) {
                if (slide.running) slide.complete()
                if (pop.running) pop.complete()
                const a = pages[front], b = pages[1 - front]
                if (root.view === "week") { a.first = first; return }
                if (dir === 0 || dir === -2) {
                    a.first = first
                    if (dir === -2) return
                    popTarget.target = a
                    popScale.target = a
                    pop.start()
                    return
                }
                b.first = first
                b.x = dir * stage.width
                b.opacity = 0.4
                outX.target = a; outX.to = -dir * stage.width
                outO.target = a
                inX.target = b
                inO.target = b
                front = 1 - front
                slide.start()
            }

            MonthPage { id: pageA; width: stage.width; height: stage.height; visible: root.view === "month" && stage.front === 0 || slide.running }
            MonthPage { id: pageB; width: stage.width; height: stage.height; visible: root.view === "month" && stage.front === 1 || slide.running }

            ParallelAnimation {
                id: slide
                NumberAnimation { id: outX; property: "x"; duration: root.slideTime; easing.type: Easing.BezierSpline; easing.bezierCurve: root.snappy }
                NumberAnimation { id: outO; property: "opacity"; to: 0.4; duration: root.slideTime; easing.type: Easing.BezierSpline; easing.bezierCurve: root.snappy }
                NumberAnimation { id: inX; property: "x"; to: 0; duration: root.slideTime; easing.type: Easing.BezierSpline; easing.bezierCurve: root.snappy }
                NumberAnimation { id: inO; property: "opacity"; to: 1; duration: root.slideTime; easing.type: Easing.BezierSpline; easing.bezierCurve: root.snappy }
                onStopped: {
                    const old = stage.pages[1 - stage.front]
                    old.x = 0
                    old.opacity = 1
                }
            }
            ParallelAnimation {
                id: pop
                NumberAnimation { id: popTarget; property: "opacity"; from: 0; to: 1; duration: Motion.span(220); easing.type: Easing.BezierSpline; easing.bezierCurve: root.snappy }
                NumberAnimation { id: popScale; property: "scale"; from: 0.985; to: 1; duration: Motion.span(220); easing.type: Easing.BezierSpline; easing.bezierCurve: root.snappy }
            }

            Loader {
                id: weekLoader
                anchors.fill: parent
                active: root.view === "week"
                sourceComponent: weekComp
                opacity: 0
                onLoaded: weekPop.restart()
                NumberAnimation { id: weekPop; target: weekLoader; property: "opacity"; from: 0; to: 1; duration: Motion.span(220); easing.type: Easing.OutCubic }
            }
        }
    }

    Item {
        id: overlay
        anchors.fill: parent
        visible: root.modal !== "" || shade.opacity > 0
        z: 10

        Rectangle {
            id: shade
            anchors.fill: parent
            color: Qt.rgba(0, 0, 0, 0.5)
            opacity: root.modal !== "" ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Motion.span(160); easing.type: Easing.OutCubic } }
            MouseArea { anchors.fill: parent; onClicked: root.close() }
        }

        Rectangle {
            id: dayCard
            readonly property bool shown: root.modal === "day"
            anchors.centerIn: parent
            anchors.verticalCenterOffset: shown ? 0 : root.px(8)
            width: Math.min(root.px(400), parent.width * 0.92)
            height: Math.min(dayCol.implicitHeight + root.px(36), parent.height * 0.88)
            radius: root.px(14)
            color: Qt.alpha(root.card, 0.94)
            border.width: 1
            border.color: root.line
            opacity: shown ? 1 : 0
            scale: shown ? 1 : 0.97
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: Motion.span(140); easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: Motion.span(200); easing.type: Easing.BezierSpline; easing.bezierCurve: root.snappy } }
            Behavior on anchors.verticalCenterOffset { NumberAnimation { duration: Motion.span(200); easing.type: Easing.BezierSpline; easing.bezierCurve: root.snappy } }
            MouseArea { anchors.fill: parent }

            Column {
                id: dayCol
                x: root.px(18)
                y: root.px(18)
                width: parent.width - root.px(36)
                spacing: root.px(10)
                Txt { text: root.dayKey ? root.dayTitle(root.dayKey) : ""; font.pixelSize: root.px(15); font.bold: true }
                Column {
                    width: parent.width
                    spacing: root.px(4)
                    Repeater {
                        model: dayCard.shown ? root.on(root.dayKey, root.rev) : []
                        Chip {
                            id: dayChip
                            required property var modelData
                            required property int index
                            width: parent.width
                            big: true
                            info: modelData
                            onOpen: root.edit("item", modelData)
                            transform: Translate { id: rise; y: 0 }
                            Component.onCompleted: riseAnim.start()
                            SequentialAnimation {
                                id: riseAnim
                                PropertyAction { target: dayChip; property: "opacity"; value: 0 }
                                PropertyAction { target: rise; property: "y"; value: root.px(4) }
                                PauseAnimation { duration: Motion.span(Math.min(3, dayChip.index) * 20) }
                                ParallelAnimation {
                                    NumberAnimation { target: dayChip; property: "opacity"; to: dayChip.info.done ? 0.45 : 1; duration: Motion.span(200); easing.type: Easing.BezierSpline; easing.bezierCurve: root.snappy }
                                    NumberAnimation { target: rise; property: "y"; to: 0; duration: Motion.span(200); easing.type: Easing.BezierSpline; easing.bezierCurve: root.snappy }
                                }
                            }
                        }
                    }
                }
                Item {
                    width: parent.width
                    height: root.px(38)
                    Btn {
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        label: "+ " + root.t("new")
                        primary: true
                        implicitHeight: root.px(32)
                        onHit: root.edit("item", { type: "task", date: root.dayKey })
                    }
                }
            }
        }

        Rectangle {
            id: editCard
            readonly property bool shown: root.modal === "edit"
            readonly property var want: root.fields[root.mode] ?? []
            anchors.centerIn: parent
            anchors.verticalCenterOffset: shown ? 0 : root.px(8)
            width: Math.min(root.px(400), parent.width * 0.92)
            height: Math.min(form.implicitHeight + root.px(36), parent.height * 0.88)
            radius: root.px(14)
            color: Qt.alpha(root.card, 0.94)
            border.width: 1
            border.color: root.line
            clip: true
            opacity: shown ? 1 : 0
            scale: shown ? 1 : 0.97
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: Motion.span(140); easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: Motion.span(200); easing.type: Easing.BezierSpline; easing.bezierCurve: root.snappy } }
            Behavior on anchors.verticalCenterOffset { NumberAnimation { duration: Motion.span(200); easing.type: Easing.BezierSpline; easing.bezierCurve: root.snappy } }
            MouseArea { anchors.fill: parent }

            Flickable {
                id: formView
                anchors.fill: parent
                anchors.margins: root.px(18)
                contentHeight: form.implicitHeight
                boundsBehavior: Flickable.StopAtBounds
                clip: true

                Column {
                    id: form
                    width: formView.width
                    spacing: root.px(10)

                    Txt {
                        text: root.t(root.editing?.id ? "edit" : "add").replace("{x}", root.t(root.mode))
                        font.pixelSize: root.px(15)
                        font.bold: true
                    }

                    Seg {
                        visible: editCard.want.includes("kinds")
                        width: parent.width
                        stretch: true
                        keys: root.types
                        names: root.types.map(k => root.t(k))
                        current: root.mode
                        onPick: k => root.mode = k
                    }

                    Field { id: titleIn; width: parent.width; hint: root.t("title"); onEnter: root.commit() }

                    Label {
                        visible: editCard.want.includes("date")
                        width: parent.width
                        label: root.t("date")
                        Field { id: dateIn; width: parent.width; mask: "9999-99-99;_"; onStep: d => root.shift(dateIn, d); onEnter: root.commit() }
                    }

                    Label {
                        id: dayPick
                        property int value: 0
                        visible: editCard.want.includes("day")
                        width: parent.width
                        label: root.t("day")
                        Row {
                            spacing: root.px(4)
                            Repeater {
                                model: 7
                                Rectangle {
                                    id: dp
                                    required property int index
                                    readonly property bool on: dayPick.value === index
                                    width: (dayPick.width - root.px(24)) / 7
                                    height: root.px(30)
                                    radius: root.px(7)
                                    color: on ? root.active : (dpArea.containsMouse ? root.hover : "transparent")
                                    border.width: 1
                                    border.color: on ? root.muted : root.line
                                    Behavior on color { ColorAnimation { duration: Motion.span(120) } }
                                    Txt { anchors.centerIn: parent; text: root.dayName(dp.index, false); font.pixelSize: root.px(12); color: dp.on ? root.ink : root.muted }
                                    MouseArea { id: dpArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: dayPick.value = dp.index }
                                }
                            }
                        }
                    }

                    Row {
                        visible: editCard.want.includes("time")
                        width: parent.width
                        spacing: root.px(10)
                        Label {
                            width: (parent.width - root.px(10)) / 2
                            label: root.t("start")
                            Field { id: startIn; width: parent.width; mask: "99:99;_"; onStep: d => root.shift(startIn, d); onEnter: root.commit() }
                        }
                        Label {
                            width: (parent.width - root.px(10)) / 2
                            label: root.t("end")
                            Field { id: endIn; width: parent.width; mask: "99:99;_"; onStep: d => root.shift(endIn, d); onEnter: root.commit() }
                        }
                    }

                    Txt {
                        visible: editCard.want.includes("yearly")
                        width: parent.width
                        wrapMode: Text.Wrap
                        text: root.t("yearly")
                        font.pixelSize: root.px(11.5)
                        color: root.muted
                    }

                    Row {
                        id: doneBox
                        property bool checked: false
                        visible: editCard.want.includes("done")
                        spacing: root.px(8)
                        Check { anchors.verticalCenter: parent.verticalCenter; size: root.px(14); on: doneBox.checked }
                        Txt { anchors.verticalCenter: parent.verticalCenter; text: root.t("done"); font.pixelSize: root.px(12.5) }
                        TapHandler { onTapped: doneBox.checked = !doneBox.checked }
                    }

                    Flow {
                        width: parent.width
                        spacing: root.px(9)
                        padding: 2
                        Repeater {
                            model: root.palette
                            Rectangle {
                                id: sw
                                required property string modelData
                                readonly property bool on: !root.custom && root.paint === modelData
                                width: root.px(22)
                                height: width
                                radius: width / 2
                                color: modelData
                                border.width: on ? 2 : 0
                                border.color: root.ink
                                scale: swArea.containsMouse ? 1.1 : 1
                                Behavior on scale { NumberAnimation { duration: Motion.span(120) } }
                                MouseArea { id: swArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { root.custom = false; root.paint = sw.modelData; hexIn.text = sw.modelData } }
                            }
                        }
                        Item {
                            width: root.px(22)
                            height: width
                            scale: pickArea.containsMouse ? 1.1 : 1
                            Behavior on scale { NumberAnimation { duration: Motion.span(120) } }
                            Shape {
                                anchors.fill: parent
                                preferredRendererType: Shape.CurveRenderer
                                ShapePath {
                                    strokeColor: root.custom ? root.ink : "transparent"
                                    strokeWidth: root.custom ? 2 : 0
                                    fillGradient: ConicalGradient {
                                        centerX: root.px(11); centerY: root.px(11); angle: 90
                                        GradientStop { position: 0.0; color: "#ff6666" }
                                        GradientStop { position: 0.17; color: "#ee66ff" }
                                        GradientStop { position: 0.33; color: "#7766ff" }
                                        GradientStop { position: 0.5; color: "#55ddff" }
                                        GradientStop { position: 0.67; color: "#66ff88" }
                                        GradientStop { position: 0.83; color: "#ffdd66" }
                                        GradientStop { position: 1.0; color: "#ff6666" }
                                    }
                                    PathAngleArc { centerX: root.px(11); centerY: root.px(11); radiusX: root.px(11); radiusY: root.px(11); startAngle: 0; sweepAngle: 360 }
                                }
                            }
                            Rectangle { anchors.centerIn: parent; width: root.px(14); height: width; radius: width / 2; color: root.paint }
                            MouseArea { id: pickArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { root.custom = true; hexIn.input.forceActiveFocus(); hexIn.input.selectAll() } }
                        }
                    }

                    Field {
                        id: hexIn
                        visible: root.custom
                        width: parent.width
                        hint: root.t("color")
                        onTextChanged: if (root.goodHex(text)) root.paint = text.toLowerCase()
                        onEnter: root.commit()
                    }

                    Rectangle {
                        width: parent.width
                        height: Math.max(root.px(72), noteIn.contentHeight + root.px(18))
                        radius: root.px(8)
                        color: Qt.rgba(0, 0, 0, 0.35)
                        border.width: 1
                        border.color: noteIn.activeFocus ? root.muted : root.line
                        Behavior on border.color { ColorAnimation { duration: Motion.span(120) } }
                        TextEdit {
                            id: noteIn
                            anchors.fill: parent
                            anchors.margins: root.px(9)
                            wrapMode: TextEdit.Wrap
                            font.family: root.fam
                            font.pixelSize: root.px(13)
                            color: root.ink
                            selectionColor: root.active
                            selectedTextColor: root.ink
                            Keys.onEscapePressed: root.close()
                        }
                        Txt { x: root.px(10); y: root.px(9); visible: noteIn.text === ""; text: root.t("note"); color: root.faint }
                        MouseArea { anchors.fill: parent; acceptedButtons: Qt.NoButton; cursorShape: Qt.IBeamCursor }
                    }

                    Item {
                        width: parent.width
                        height: root.px(38)
                        Row {
                            anchors.bottom: parent.bottom
                            spacing: root.px(8)
                            visible: !!root.editing?.id
                            Btn { label: root.t("delete"); tone: root.danger; implicitHeight: root.px(32); onHit: root.remove() }
                            Btn { label: root.t("dup"); implicitHeight: root.px(32); onHit: root.duplicate() }
                        }
                        Row {
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            spacing: root.px(8)
                            Btn { label: root.t("cancel"); implicitHeight: root.px(32); onHit: root.close() }
                            Btn { label: root.t("save"); primary: true; implicitHeight: root.px(32); onHit: root.commit() }
                        }
                    }
                }
            }
            Scroller { view: formView }
        }
    }
}
