pragma ComponentBehavior: Bound

import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Search.js" as Search
import "Nav.js" as Nav

// Offline reader panel for the Constitution of India (v0.4.0).
// Clean bare official text; dedicated Amendments history tab; zero italics;
// zero network calls, writes no files, starts no programs.
Panel {
    id: root
    moduleName: "io.github.advocu.constitution-of-india"
    manageIpc: false

    property var anchorItem: null
    property var hostWidget: null

    readonly property color textColor: root.barForeground
    readonly property color bodyText: Qt.rgba(root.textColor.r, root.textColor.g, root.textColor.b, 0.92)
    readonly property color secondaryText: Qt.rgba(root.textColor.r, root.textColor.g, root.textColor.b, 0.72)
    readonly property color accentColor: Commons.Color.accent
    readonly property color warnColor: Commons.Color.urgent
    readonly property var fontTokens: Style.font
    readonly property string fontFamily: root.bar ? root.bar.fontFamily : Style.font.family

    property var store: null
    property bool storeFailed: false
    property var shardCache: ({})
    property var shardFailed: ({})
    property var readingOrder: null

    property var amendmentsData: null
    property bool amendmentsFailed: false
    property string amendFilter: ""
    property string amendProvisionFilter: ""
    property string activeAmendGroupId: ""
    property int amendDirIndex: -1
    property real amendDirScrollY: 0
    property int amendPageIndex: -1
    property real amendPageScrollY: 0
    property var amendmentsModel: []
    property var amendPageModel: []

    readonly property bool ready: !!(root.store && root.store.index)
    readonly property string loadError: root.storeFailed
        ? "The Constitution index (data/index-meta.js) is missing from this install."
        : (root.store && root.store.error ? root.store.error : "")

    property string query: ""
    property var results: []
    property int selectedIndex: -1
    // v0.5.0: results show the first 50 hits plus a count and a "Show all" row.
    readonly property int searchPageSize: 50
    property bool showAllResults: false
    property bool showAllSelected: false
    readonly property bool resultsCapped: !root.showAllResults && root.results.length > root.searchPageSize
    readonly property var shownResults: root.resultsCapped ? root.results.slice(0, root.searchPageSize) : root.results
    readonly property string searchCountLabel: {
        var n = root.results.length
        if (n === 0) return ""
        if (root.resultsCapped) return root.searchPageSize + " of " + n + " results"
        return n + (n === 1 ? " result" : " results")
    }

    property string tab: "home"
    readonly property var tabNames: ["home", "articles", "landmark", "schedules", "appendices", "glossary", "amendments"]
    property string landmarkTopic: "All"
    property int landmarkIndex: -1
    property real landmarkScrollY: 0
    property var landmarkModel: []

    readonly property var landmarkTopics: [
        "All",
        "Preamble & Duties",
        "Fundamental Rights",
        "Directive Principles",
        "Courts & Writs",
        "Governance & Emergency",
        "Federalism & Amendments"
    ]

    readonly property var landmarkSpecs: [
        { id: "preamble", label: "Preamble", topic: "Preamble & Duties" },
        { id: "art-1", label: "Art. 1", topic: "Federalism & Amendments" },
        { id: "art-13", label: "Art. 13", topic: "Fundamental Rights" },
        { id: "art-14", label: "Art. 14", topic: "Fundamental Rights" },
        { id: "art-15", label: "Art. 15", topic: "Fundamental Rights" },
        { id: "art-17", label: "Art. 17", topic: "Fundamental Rights" },
        { id: "art-19", label: "Art. 19", topic: "Fundamental Rights" },
        { id: "art-21", label: "Art. 21", topic: "Fundamental Rights" },
        { id: "art-21A", label: "Art. 21A", topic: "Fundamental Rights" },
        { id: "art-25", label: "Art. 25", topic: "Fundamental Rights" },
        { id: "art-32", label: "Art. 32", topic: "Courts & Writs" },
        { id: "art-44", label: "Art. 44", topic: "Directive Principles" },
        { id: "art-50", label: "Art. 50", topic: "Directive Principles" },
        { id: "art-51A", label: "Art. 51A", topic: "Preamble & Duties" },
        { id: "art-72", label: "Art. 72", topic: "Governance & Emergency" },
        { id: "art-110", label: "Art. 110", topic: "Governance & Emergency" },
        { id: "art-123", label: "Art. 123", topic: "Governance & Emergency" },
        { id: "art-124", label: "Art. 124", topic: "Courts & Writs" },
        { id: "art-136", label: "Art. 136", topic: "Courts & Writs" },
        { id: "art-142", label: "Art. 142", topic: "Courts & Writs" },
        { id: "art-226", label: "Art. 226", topic: "Courts & Writs" },
        { id: "art-246", label: "Art. 246", topic: "Federalism & Amendments" },
        { id: "art-352", label: "Art. 352", topic: "Governance & Emergency" },
        { id: "art-356", label: "Art. 356", topic: "Governance & Emergency" },
        { id: "art-368", label: "Art. 368", topic: "Federalism & Amendments" },
        { id: "sch-7", label: "Seventh Schedule", topic: "Federalism & Amendments" }
    ]
    property string activePartNumber: ""
    property int directoryIndex: -1
    property real directoryScrollY: 0
    property var partPageModel: []
    property var partJumpChips: []
    property int partPageIndex: -1
    property real partPageScrollY: 0
    property string activeSectionId: ""
    property int browseIndex: -1
    property var articlesBrowseModel: []

    property var detailItem: null
    property var detailShardEntry: null
    property string detailClause: ""
    property int detailTargetBlock: -1
    property string activeListNumber: "I"
    property string scheduleFilter: ""
    property var backStack: []
    property string copyFlash: ""

    property bool coldLogged: false
    property var coldStartMs: 0
    property bool awaitingFrame: false

    readonly property bool searching: root.query.trim() !== ""
    readonly property bool inDetail: !!root.detailItem
    readonly property bool inHome: root.tab === "home" && !root.inDetail && !root.searching
    readonly property bool inLandmark: root.tab === "landmark" && !root.inDetail && !root.searching
    readonly property bool inDirectory: root.tab === "articles" && root.activePartNumber === "" && !root.inDetail && !root.searching
    readonly property bool inPartPage: root.tab === "articles" && root.activePartNumber !== "" && !root.inDetail && !root.searching
    readonly property bool inAmendDirectory: root.tab === "amendments" && root.activeAmendGroupId === "" && root.amendProvisionFilter === "" && !root.inDetail && !root.searching
    readonly property bool inAmendActPage: root.tab === "amendments" && root.activeAmendGroupId !== "" && !root.inDetail && !root.searching
    readonly property bool inAmendProvisionView: root.tab === "amendments" && root.amendProvisionFilter !== "" && !root.inDetail && !root.searching
    readonly property bool usesListEntries: !!(root.detailShardEntry && root.detailShardEntry.lists && root.detailShardEntry.lists.length > 0 && root.detailShardEntry.lists[0].entries && root.detailShardEntry.lists[0].entries.length > 0)

    readonly property int desiredWidth: Style.space(1120)
    readonly property int desiredInnerHeight: Style.space(880)
    readonly property bool compact: bodySlot.height < Style.space(520)
    readonly property int gapLine: Style.space(4)
    readonly property int gapPara: Style.space(10)
    readonly property int gapBlock: root.compact ? Style.space(12) : Style.space(18)
    readonly property int gapChrome: Style.space(10)

    // v0.2.0 Typography scale (derived from Style.font so omarchy font set scales cleanly)
    // Title 28 (compact 24), Reader body 18 (compact 16), Lists/Controls/Search 16,
    // Secondary/Chips 14, Minimum >= 13. Zero italics anywhere.
    readonly property int fontTitle: root.compact ? root.fontTokens.display : root.fontTokens.displayLarge
    readonly property int fontPageTitle: root.fontTokens.display
    readonly property int fontReader: root.compact ? root.fontTokens.heading : Math.round(root.fontTokens.heading * 1.125)
    readonly property int fontHeading: root.fontTokens.heading
    readonly property int fontBody: root.fontTokens.heading
    readonly property int fontControl: root.fontTokens.heading
    readonly property int fontNote: root.fontTokens.title
    readonly property int fontFine: root.fontTokens.subtitle

    onActivePartNumberChanged: root.rebuildPartPageModel()
    onLandmarkTopicChanged: root.rebuildLandmarkModel()
    onAmendFilterChanged: root.rebuildAmendmentsModel()
    onAmendProvisionFilterChanged: root.rebuildAmendmentsModel()
    onActiveAmendGroupIdChanged: root.rebuildAmendmentsModel()

    function markColdStart() {
        if (!root.coldLogged && !root.coldStartMs)
            root.coldStartMs = Date.now()
    }

    function logColdBind() {
        if (root.coldLogged || !root.coldStartMs) return
        root.coldLogged = true
        root.awaitingFrame = false
        console.log("constitution-of-india cold_bind_ms=" + Math.round(Date.now() - root.coldStartMs))
    }

    function onListBound() {
        if (root.coldLogged || !root.coldStartMs) return
        if (!root.awaitingFrame && root.Window.window) {
            root.awaitingFrame = true
            Qt.callLater(function() { root.logColdBind() })
            return
        }
        if (!root.awaitingFrame)
            root.logColdBind()
    }

    function onOpenedNow() {
        root.markColdStart()
        root.requestIndex()
        if (root.ready) root.onListBound()
        Qt.callLater(function() { if (searchField) searchField.forceActiveFocus() })
    }

    onOpenedChanged: {
        if (root.opened) {
            root.onOpenedNow()
        } else {
            root.selectedIndex = -1
            root.browseIndex = -1
            copyTimer.stop()
            root.copyFlash = ""
        }
    }

    Component.onCompleted: {
        if (root.opened) root.onOpenedNow()
    }

    Connections {
        target: root.Window.window
        enabled: root.awaitingFrame
        function onFrameSwapped() { root.logColdBind() }
    }

    function open() {
        if (!root.opened) root.markColdStart()
        root.requestIndex()
        root.controller.show()
    }

    function close() {
        root.selectedIndex = -1
        root.browseIndex = -1
        copyTimer.stop()
        root.copyFlash = ""
        root.controller.hide()
    }

    function switchPanel(direction) {
        if (root.bar && typeof root.bar.switchPanelFrom === "function")
            return root.bar.switchPanelFrom(root.hostWidget || root, direction)
        return false
    }

    function visibleTabNames() {
        return root.tabNames
    }

    function tabLabel(name) {
        if (name === "home") return "Home"
        if (name === "articles") return "Articles"
        if (name === "landmark") return "Landmark"
        if (name === "schedules") return "Schedules"
        if (name === "appendices") return "Appendices"
        if (name === "glossary") return "Glossary"
        if (name === "amendments") return "Amendments"
        return name
    }

    function selectTab(name) {
        if (root.tabNames.indexOf(name) < 0) name = "home"
        root.tab = name
        root.detailItem = null
        root.detailShardEntry = null
        root.detailClause = ""
        root.detailTargetBlock = -1
        root.scheduleFilter = ""
        root.selectedIndex = -1
        root.browseIndex = -1
        root.activePartNumber = ""
        root.activeAmendGroupId = ""
        root.amendProvisionFilter = ""
        if (name === "amendments") root.requestAmendments()
        if (name === "landmark") root.rebuildLandmarkModel()
    }

    function cycleTab(dir) {
        var i = root.tabNames.indexOf(root.tab)
        if (i < 0) i = 0
        var n = root.tabNames.length
        root.selectTab(root.tabNames[((i + dir) % n + n) % n])
    }

    function moduleData(holder) {
        return holder ? holder.data : null
    }

    function joinIndexParts(holder, count) {
        if (!holder || count <= 0) return null
        var first = holder["p0"]
        if (!first) return null
        var out = {}
        for (var k in first) if (k !== "rows") out[k] = first[k]
        var rows = []
        for (var i = 0; i < count; i++) {
            var part = holder["p" + i]
            if (!part || !part.rows) return null
            rows = rows.concat(part.rows)
        }
        out.rows = rows
        return out
    }

    function requestIndex() {
        if (root.store || root.storeFailed) return
        var started = Date.now()
        var metaHolder = null
        try {
            metaHolder = Qt.createQmlObject(
                'import QtQuick; import "data/index-meta.js" as M; QtObject { readonly property var data: M.DATA }',
                root,
                Qt.resolvedUrl("Panel.qml").toString()
            )
        } catch (e) {
            root.storeFailed = true
            return
        }
        var meta = root.moduleData(metaHolder)
        if (!Search.validMetaData(meta)) {
            storeHolder.error = "The Constitution index metadata is missing or malformed."
            root.store = storeHolder
            return
        }
        var src = Search.indexImportSource(meta.indexParts)
        if (!src) {
            storeHolder.error = "The Constitution index part list is malformed."
            root.store = storeHolder
            return
        }
        var partsHolder = null
        try {
            partsHolder = Qt.createQmlObject(src, root, Qt.resolvedUrl("Panel.qml").toString())
        } catch (e2) {
            root.storeFailed = true
            return
        }
        var joined = root.joinIndexParts(partsHolder, meta.indexParts.length)
        if (!Search.validIndexData(joined)) {
            storeHolder.error = "The Constitution index parts are missing or malformed."
            root.store = storeHolder
            return
        }
        var idx = Search.buildIndex(meta, joined)
        storeHolder.index = idx
        storeHolder.meta = meta
        storeHolder.loadMs = Date.now() - started
        root.readingOrder = Nav.buildReadingOrder(idx)
        console.info("constitution-of-india: index_load_ms=" + storeHolder.loadMs + " rows=" + idx.items.length)
        root.store = storeHolder
        root.rebuildArticlesModel()
        root.rebuildLandmarkModel()
        root.runSearch()
        root.onListBound()
    }

    function loadShard(name) {
        if (root.shardCache[name]) return root.shardCache[name]
        if (root.shardFailed[name]) return null
        var file = Search.shardFile(name)
        if (!file) {
            root.shardFailed[name] = true
            return null
        }
        var started = Date.now()
        var importer = null
        try {
            importer = Qt.createQmlObject(
                Search.shardImportSource(file),
                root,
                Qt.resolvedUrl("Panel.qml").toString()
            )
        } catch (e) {
            root.shardFailed[name] = true
            return null
        }
        var data = root.moduleData(importer)
        if (!Search.validShardData(data, name)) {
            root.shardFailed[name] = true
            return null
        }
        root.shardCache[name] = data
        console.info("constitution-of-india: shard_open_ms=" + (Date.now() - started) + " shard=" + name)
        return data
    }

    function requestAmendments() {
        if (root.amendmentsData || root.amendmentsFailed) {
            root.rebuildAmendmentsModel()
            return
        }
        var name = "amendments"
        if (root.ready && root.store.meta && root.store.meta.amendmentParts && root.store.meta.amendmentParts.length > 0) {
            name = root.store.meta.amendmentParts[0]
        }
        var src = Search.amendmentsImportSource(name)
        if (!src) {
            root.amendmentsFailed = true
            return
        }
        var started = Date.now()
        var holder = null
        try {
            holder = Qt.createQmlObject(src, root, Qt.resolvedUrl("Panel.qml").toString())
        } catch (e) {
            root.amendmentsFailed = true
            return
        }
        var data = root.moduleData(holder)
        if (!Search.validAmendmentsData(data)) {
            root.amendmentsFailed = true
            return
        }
        root.amendmentsData = data
        console.info("constitution-of-india: amendments_load_ms=" + (Date.now() - started) + " groups=" + data.groups.length)
        root.rebuildAmendmentsModel()
    }

    function rebuildAmendmentsModel() {
        if (!root.amendmentsData) {
            root.amendmentsModel = []
            root.amendPageModel = []
            return
        }
        if (root.activeAmendGroupId !== "") {
            var notes = Search.buildAmendmentGroupNotes(root.amendmentsData, root.activeAmendGroupId)
            root.amendPageModel = notes
            if (root.amendPageIndex >= notes.length) root.amendPageIndex = notes.length - 1
            return
        }
        if (root.amendProvisionFilter !== "") {
            var prows = Search.buildProvisionAmendmentRows(root.amendmentsData, root.amendProvisionFilter, root.amendFilter)
            root.amendPageModel = prows
            if (root.amendPageIndex >= prows.length) root.amendPageIndex = prows.length - 1
            return
        }
        var rows = Search.buildAmendmentsDirectoryRows(root.amendmentsData, root.amendFilter)
        root.amendmentsModel = rows
        if (root.amendDirIndex >= rows.length) root.amendDirIndex = rows.length - 1
    }

    function activeAmendGroupObj() {
        if (!root.amendmentsData || !root.activeAmendGroupId) return null
        return Search.findAmendmentGroup(root.amendmentsData, root.activeAmendGroupId)
    }

    function amendActNeighbors() {
        if (!root.amendmentsData || !root.activeAmendGroupId) return { prev: null, next: null }
        return Nav.amendGroupNeighbors(root.amendmentsData.groups || [], root.activeAmendGroupId)
    }

    function activeAmendNoteCount() {
        var c = 0
        for (var i = 0; i < root.amendPageModel.length; i++) {
            if (root.amendPageModel[i].rowKind === "note") c++
        }
        return c
    }

    function provisionAmendmentCount(itemId) {
        if (!itemId || !root.ready || !root.store.meta || !root.store.meta.amendmentCounts) return 0
        return Number(root.store.meta.amendmentCounts[itemId] || 0)
    }

    function openAmendActPage(groupId, pushHistory, restoreIndex, restoreScrollY) {
        if (!groupId) return
        if (pushHistory !== false) {
            if (root.inAmendDirectory && amendmentsView) root.amendDirScrollY = amendmentsView.contentY
            root.backStack = Nav.pushBack(root.backStack, root.currentViewState())
        }
        root.detailItem = null
        root.detailShardEntry = null
        root.tab = "amendments"
        root.amendProvisionFilter = ""
        root.activeAmendGroupId = String(groupId)
        root.requestAmendments()
        root.rebuildAmendmentsModel()
        var targetIdx = (restoreIndex !== undefined && restoreIndex >= 0) ? restoreIndex : 0
        root.amendPageIndex = root.amendPageModel.length > 0 ? Math.min(targetIdx, root.amendPageModel.length - 1) : -1
        var sy = restoreScrollY || 0
        Qt.callLater(function() {
            if (amendPageView) {
                var maxY = Math.max(0, amendPageView.contentHeight - amendPageView.height)
                amendPageView.contentY = Math.max(0, Math.min(maxY, sy))
            }
            keyCatcher.forceActiveFocus()
        })
    }

    function stepAmendGroup(delta) {
        if (!root.inAmendActPage) return false
        var nb = root.amendActNeighbors()
        var nextGrp = delta < 0 ? nb.prev : nb.next
        if (!nextGrp) return false
        root.openAmendActPage(nextGrp.id, false, 0, 0)
        return true
    }

    function openProvisionAmendments(itemId) {
        if (!itemId) return
        root.backStack = Nav.pushBack(root.backStack, root.currentViewState())
        root.detailItem = null
        root.detailShardEntry = null
        root.detailClause = ""
        root.detailTargetBlock = -1
        root.tab = "amendments"
        root.activeAmendGroupId = ""
        root.amendFilter = ""
        root.amendProvisionFilter = itemId
        root.amendPageIndex = -1
        root.requestAmendments()
        root.rebuildAmendmentsModel()
        for (var i = 0; i < root.amendPageModel.length; i++) {
            if (root.amendPageModel[i].selectable) { root.amendPageIndex = i; break }
        }
        Qt.callLater(function() {
            if (amendPageView) amendPageView.contentY = 0
            keyCatcher.forceActiveFocus()
        })
    }

    // Present-Constitution-only: a note jumps only if its target is in the shipped active index.
    function amendmentTargetShipped(targetId) {
        if (!targetId || !root.ready) return false
        var t = String(targetId)
        if (root.store.index.byId[t]) return true
        if (t.indexOf("part-") === 0) {
            var pnum = t.slice(5)
            var parts = root.store.meta.parts || []
            for (var i = 0; i < parts.length; i++) if (parts[i].number === pnum) return true
        }
        return false
    }

    function openAmendmentTarget(targetId) {
        if (!targetId || !root.ready) return
        if (!root.amendmentTargetShipped(targetId)) return
        var item = root.store.index.byId[targetId]
        if (item) {
            root.openItem(item, "", "", true)
            return
        }
        if (String(targetId).indexOf("part-") === 0) {
            var pnum = String(targetId).slice(5)
            root.openPartPage(pnum, true, "", "", "")
        }
    }

    // ---- Parts Directory (Level 1) & Dedicated Part Page (Level 2)
    function partOutlineCounts(partNum) {
        var ch = 0
        var sub = 0
        if (!root.ready || !root.store.meta || !root.store.meta.outlineHeadings) return { chapters: 0, sections: 0 }
        var oh = root.store.meta.outlineHeadings
        for (var i = 0; i < oh.length; i++) {
            if (oh[i].part === partNum) {
                if (oh[i].kind === "chapter") ch++
                else if (oh[i].kind === "subheading") sub++
            }
        }
        return { chapters: ch, sections: sub }
    }

    function partMetaByNumber(partNum) {
        if (!root.ready || !root.store.meta || !root.store.meta.parts) return null
        var parts = root.store.meta.parts
        for (var i = 0; i < parts.length; i++) {
            if (parts[i].number === partNum) return parts[i]
        }
        return null
    }

    function partDirectorySubtitle(p) {
        if (!p) return ""
        var cnt = Number(p.articleCount || 0)
        var rng = String(p.articleRange || "")
        if (cnt === 1) return "Article " + rng + " \u00b7 1 Article"
        var oc = root.partOutlineCounts(p.number)
        var segs = ["Articles " + rng]
        if (oc.chapters > 0) segs.push(oc.chapters + (oc.chapters === 1 ? " Chapter" : " Chapters"))
        else if (oc.sections > 0) segs.push(oc.sections + (oc.sections === 1 ? " Section" : " Sections"))
        segs.push(cnt + " Articles")
        return segs.join(" \u00b7 ")
    }

    function partPageSubtitle(p) {
        if (!p) return ""
        var cnt = Number(p.articleCount || 0)
        var rng = String(p.articleRange || "")
        if (cnt === 1) return "Article " + rng
        var oc = root.partOutlineCounts(p.number)
        var segs = ["Articles " + rng, cnt + " Articles"]
        if (oc.chapters > 0) segs.push(oc.chapters + (oc.chapters === 1 ? " Chapter" : " Chapters"))
        else if (oc.sections > 0) segs.push(oc.sections + (oc.sections === 1 ? " Section" : " Sections"))
        return segs.join(" \u00b7 ")
    }

    function activePartObj() {
        return root.partMetaByNumber(root.activePartNumber)
    }

    function activePartNeighbors() {
        if (!root.ready || !root.store.meta || !root.activePartNumber) return { prev: null, next: null }
        return Nav.partNeighbors(root.store.meta.parts || [], root.activePartNumber)
    }

    function rebuildLandmarkModel() {
        if (!root.ready || !root.store.index) {
            root.landmarkModel = []
            return
        }
        var byId = root.store.index.byId || {}
        var topic = root.landmarkTopic || "All"
        var out = []
        for (var i = 0; i < root.landmarkSpecs.length; i++) {
            var sp = root.landmarkSpecs[i]
            if (topic !== "All" && sp.topic !== topic) continue
            var it = byId[sp.id]
            if (!it) continue
            var head = it.heading || ""
            if (it.kind === "preamble" && it.text) head = it.text.slice(0, 100).replace(/\s+\S*$/, "") + "\u2026"
            else if (it.kind === "schedule" && it.partHeading) head = it.partHeading
            out.push({
                id: sp.id,
                label: sp.label,
                heading: head,
                topic: sp.topic,
                item: it
            })
        }
        root.landmarkModel = out
        if (root.landmarkIndex >= out.length) root.landmarkIndex = out.length - 1
    }

    function rebuildArticlesModel() {
        if (!root.ready || !root.store.meta) {
            root.articlesBrowseModel = []
            return
        }
        var out = []
        out.push({ rowKind: "preamble", selectable: true })
        var parts = root.store.meta.parts || []
        for (var i = 0; i < parts.length; i++) {
            var p = parts[i]
            out.push({
                rowKind: "part",
                part: p,
                subtitle: root.partDirectorySubtitle(p),
                selectable: true
            })
        }
        root.articlesBrowseModel = out
        if (root.directoryIndex >= out.length) root.directoryIndex = out.length - 1
    }

    function rebuildPartPageModel() {
        if (!root.ready || !root.store.meta || !root.activePartNumber) {
            root.partPageModel = []
            root.partJumpChips = []
            root.activeSectionId = ""
            return
        }
        var pnum = root.activePartNumber
        var arts = root.articlesForPart(pnum)
        var outline = root.store.index.outline || {}
        var out = []
        var lastCh = ""
        var lastSub = ""
        var hasChapters = false
        var chDividers = []
        var subDividers = []

        for (var j = 0; j < arts.length; j++) {
            var art = arts[j]
            var pair = outline[art.number]
            var ch = pair ? (pair[0] || "") : ""
            var sub = pair ? (pair[1] || "") : ""
            if (ch && ch !== lastCh) {
                hasChapters = true
                var chIdx = out.length
                var chId = "ch-" + chIdx
                out.push({ rowKind: "chapter", sectionId: chId, text: ch, part: pnum, selectable: false })
                chDividers.push({ id: chId, text: ch, label: Nav.shortOutlineLabel(ch), kind: "chapter", dividerIndex: chIdx, firstArticleIndex: -1 })
                lastCh = ch
                lastSub = ""
            }
            if (sub && sub !== lastSub) {
                var subIdx = out.length
                var subId = "sub-" + subIdx
                out.push({ rowKind: "subheading", sectionId: subId, text: sub, part: pnum, selectable: false })
                subDividers.push({ id: subId, text: sub, label: Nav.shortOutlineLabel(sub), kind: "subheading", dividerIndex: subIdx, firstArticleIndex: -1 })
                lastSub = sub
            }
            var artIdx = out.length
            out.push({ rowKind: "article", item: art, part: pnum, selectable: true })
            if (chDividers.length > 0 && chDividers[chDividers.length - 1].firstArticleIndex < 0)
                chDividers[chDividers.length - 1].firstArticleIndex = artIdx
            if (subDividers.length > 0 && subDividers[subDividers.length - 1].firstArticleIndex < 0)
                subDividers[subDividers.length - 1].firstArticleIndex = artIdx
        }

        root.partPageModel = out
        root.partJumpChips = hasChapters ? chDividers : subDividers
        root.activeSectionId = root.partJumpChips.length > 0 ? root.partJumpChips[0].id : ""
    }

    function openPartPage(partNum, pushHistory, focusArticleId, focusOutlineText, restoreState) {
        if (!partNum || !root.ready) return
        if (pushHistory !== false) {
            if (root.inDirectory && articlesListView) root.directoryScrollY = articlesListView.contentY
            root.backStack = Nav.pushBack(root.backStack, root.currentViewState())
        }
        // Keep directoryIndex aligned with this Part so Back highlights it
        for (var di = 0; di < root.articlesBrowseModel.length; di++) {
            var dr = root.articlesBrowseModel[di]
            if (dr.rowKind === "part" && dr.part.number === partNum) {
                root.directoryIndex = di
                break
            }
        }
        root.tab = "articles"
        root.detailItem = null
        root.detailShardEntry = null
        root.detailClause = ""
        root.detailTargetBlock = -1
        root.activePartNumber = String(partNum)
        root.rebuildPartPageModel()

        var selIdx = -1
        var scrollIdx = -1
        var scrollMode = ListView.Beginning
        if (focusOutlineText) {
            for (var oi = 0; oi < root.partPageModel.length; oi++) {
                var orow = root.partPageModel[oi]
                if ((orow.rowKind === "chapter" || orow.rowKind === "subheading") && orow.text === focusOutlineText) {
                    scrollIdx = oi
                    if (orow.sectionId) root.activeSectionId = orow.sectionId
                }
                if (scrollIdx >= 0 && selIdx < 0 && orow.rowKind === "article") {
                    selIdx = oi
                    break
                }
            }
        } else if (focusArticleId) {
            for (var ai = 0; ai < root.partPageModel.length; ai++) {
                var arow = root.partPageModel[ai]
                if (arow.rowKind === "article" && arow.item && arow.item.id === focusArticleId) {
                    selIdx = ai
                    scrollIdx = ai
                    scrollMode = ListView.Center
                    break
                }
            }
        }
        if (selIdx < 0) {
            for (var fi = 0; fi < root.partPageModel.length; fi++) {
                if (root.partPageModel[fi].selectable) { selIdx = fi; break }
            }
        }
        if (restoreState && restoreState.partPageIndex !== undefined && restoreState.partPageIndex >= 0) {
            selIdx = Math.min(restoreState.partPageIndex, root.partPageModel.length - 1)
        }
        root.partPageIndex = selIdx
        var savedY = (restoreState && restoreState.partPageScrollY !== undefined) ? restoreState.partPageScrollY : -1

        Qt.callLater(function() {
            if (partArticlesView) {
                if (savedY >= 0) {
                    var maxY = Math.max(0, partArticlesView.contentHeight - partArticlesView.height)
                    partArticlesView.contentY = Math.max(0, Math.min(maxY, savedY))
                } else if (scrollIdx >= 0) {
                    partArticlesView.positionViewAtIndex(scrollIdx, scrollMode)
                } else {
                    partArticlesView.contentY = 0
                }
                root.syncActiveSectionFromScroll()
            }
            keyCatcher.forceActiveFocus()
        })
    }

    function stepPart(delta) {
        if (!root.inPartPage) return false
        var nb = root.activePartNeighbors()
        var nextPart = delta < 0 ? nb.prev : nb.next
        if (!nextPart) return false
        root.openPartPage(nextPart.number, false, "", "", null)
        return true
    }

    function jumpToPartSection(sectionId) {
        var chips = root.partJumpChips || []
        for (var i = 0; i < chips.length; i++) {
            if (chips[i].id === sectionId) {
                root.activeSectionId = sectionId
                if (chips[i].firstArticleIndex >= 0) root.partPageIndex = chips[i].firstArticleIndex
                if (partArticlesView) {
                    partArticlesView.positionViewAtIndex(chips[i].dividerIndex, ListView.Beginning)
                }
                keyCatcher.forceActiveFocus()
                return
            }
        }
    }

    function syncActiveSectionFromScroll() {
        if (!partArticlesView || !root.partJumpChips || root.partJumpChips.length === 0) return
        var topIdx = partArticlesView.indexAt(Style.space(8), partArticlesView.contentY + Style.space(6))
        if (topIdx < 0) return
        var active = root.partJumpChips[0].id
        for (var i = 0; i < root.partJumpChips.length; i++) {
            if (root.partJumpChips[i].dividerIndex <= topIdx) active = root.partJumpChips[i].id
            else break
        }
        root.activeSectionId = active
    }

    function handleBreadcrumbClick(seg) {
        if (!seg || seg.kind === "article" || !root.detailItem) return
        if (seg.kind === "articles") {
            root.backStack = Nav.pushBack(root.backStack, root.currentViewState())
            root.detailItem = null
            root.detailShardEntry = null
            root.detailClause = ""
            root.detailTargetBlock = -1
            root.tab = "articles"
            root.activePartNumber = ""
            keyCatcher.forceActiveFocus()
            return
        }
        if (seg.kind === "part") {
            root.openPartPage(seg.target, true, root.detailItem.id, "", null)
            return
        }
        if (seg.kind === "chapter" || seg.kind === "subheading") {
            root.openPartPage(seg.part || root.detailItem.part, true, "", seg.target, null)
            return
        }
    }

    function runSearch() {
        root.selectedIndex = -1
        root.showAllResults = false
        root.showAllSelected = false
        if (root.ready && root.query.trim() !== "") {
            var t0 = Date.now()
            root.results = Search.search(root.store.index, root.query)
            console.info("constitution-of-india: search_ms=" + (Date.now() - t0) + " results=" + root.results.length)
        } else {
            root.results = []
        }
    }

    function selectResult(index) {
        root.showAllSelected = false
        if (index < 0 || root.shownResults.length === 0) {
            root.selectedIndex = -1
            searchField.forceActiveFocus()
            return
        }
        root.selectedIndex = Math.max(0, Math.min(index, root.shownResults.length - 1))
        resultsView.forceActiveFocus()
        resultsView.positionViewAtIndex(root.selectedIndex, ListView.Contain)
    }

    function selectShowAllRow() {
        if (!root.resultsCapped) return
        root.showAllSelected = true
        root.selectedIndex = root.shownResults.length - 1
        resultsView.forceActiveFocus()
        resultsView.positionViewAtIndex(root.shownResults.length - 1, ListView.Contain)
    }

    function revealAllResults() {
        if (!root.resultsCapped) return
        var keep = root.selectedIndex
        root.showAllResults = true
        root.showAllSelected = false
        root.selectedIndex = Math.max(0, keep)
        resultsView.forceActiveFocus()
        Qt.callLater(function() {
            if (root.selectedIndex >= 0) resultsView.positionViewAtIndex(root.selectedIndex, ListView.Contain)
        })
    }

    function moveResultDown() {
        if (root.showAllSelected) return
        if (root.selectedIndex < root.shownResults.length - 1) root.selectResult(root.selectedIndex + 1)
        else if (root.resultsCapped) root.selectShowAllRow()
    }

    function moveResultUp() {
        if (root.showAllSelected) {
            root.selectResult(root.shownResults.length - 1)
            return
        }
        if (root.selectedIndex <= 0) root.selectResult(-1)
        else root.selectResult(root.selectedIndex - 1)
    }

    function activateResult() {
        if (root.showAllSelected) {
            root.revealAllResults()
            return
        }
        if (root.selectedIndex >= 0 && root.selectedIndex < root.shownResults.length)
            root.openHit(root.shownResults[root.selectedIndex])
    }

    function activeBrowseListView() {
        if (root.inHome) return null
        if (root.inDirectory) return articlesListView
        if (root.inPartPage) return partArticlesView
        if (root.inLandmark) return landmarkView
        if (root.tab === "schedules") return schedulesView
        if (root.tab === "appendices") return appendicesView
        if (root.tab === "glossary") return glossaryView
        if (root.inAmendDirectory) return amendmentsView
        if (root.inAmendActPage || root.inAmendProvisionView) return amendPageView
        return null
    }

    function activeBrowseCount() {
        if (root.inHome) return 6
        if (root.inDirectory) return root.articlesBrowseModel.length
        if (root.inPartPage) return root.partPageModel.length
        if (root.inLandmark) return root.landmarkModel.length
        if (root.inAmendDirectory) return root.amendmentsModel.length
        if (root.inAmendActPage || root.inAmendProvisionView) return root.amendPageModel.length
        var lv = root.activeBrowseListView()
        return lv ? lv.count : 0
    }

    function activeBrowseIndexValue() {
        if (root.inDirectory) return root.directoryIndex
        if (root.inPartPage) return root.partPageIndex
        if (root.inLandmark) return root.landmarkIndex
        if (root.inAmendDirectory) return root.amendDirIndex
        if (root.inAmendActPage || root.inAmendProvisionView) return root.amendPageIndex
        return root.browseIndex
    }

    function setActiveBrowseIndexValue(v) {
        if (root.inDirectory) root.directoryIndex = v
        else if (root.inPartPage) root.partPageIndex = v
        else if (root.inLandmark) root.landmarkIndex = v
        else if (root.inAmendDirectory) root.amendDirIndex = v
        else if (root.inAmendActPage || root.inAmendProvisionView) root.amendPageIndex = v
        else root.browseIndex = v
    }

    function isBrowseRowSelectable(idx) {
        if (idx < 0) return false
        if (root.inDirectory) return idx < root.articlesBrowseModel.length && !!root.articlesBrowseModel[idx].selectable
        if (root.inPartPage) return idx < root.partPageModel.length && !!root.partPageModel[idx].selectable
        if (root.inLandmark) return idx < root.landmarkModel.length
        if (root.inAmendDirectory) return idx < root.amendmentsModel.length && !!root.amendmentsModel[idx].selectable
        if (root.inAmendActPage || root.inAmendProvisionView) return idx < root.amendPageModel.length && !!root.amendPageModel[idx].selectable
        return idx < root.activeBrowseCount()
    }

    // Home tiles: 3 columns x 2 rows (2 columns when narrow). browseIndex is the focused tile, -1 = none.
    function homeTileColumns() {
        return homeGrid && homeGrid.columns ? homeGrid.columns : 3
    }

    function moveHomeTile(dx, dy) {
        var cols = root.homeTileColumns()
        var n = 6
        var cur = root.browseIndex
        if (cur < 0) {
            if (dy < 0 && dx === 0) {
                root.browseIndex = -1
                searchField.forceActiveFocus()
                return
            }
            root.browseIndex = 0
            keyCatcher.forceActiveFocus()
            return
        }
        var next = cur
        if (dx !== 0) {
            next = cur + dx
            if (next < 0 || next >= n) next = cur
        } else if (dy > 0) {
            next = cur + cols
            if (next >= n) next = cur
        } else if (dy < 0) {
            next = cur - cols
            if (next < 0) {
                root.browseIndex = -1
                searchField.forceActiveFocus()
                return
            }
        }
        root.browseIndex = next
        keyCatcher.forceActiveFocus()
    }

    function moveBrowse(delta) {
        if (root.inHome) {
            root.moveHomeTile(0, delta)
            return
        }
        var n = root.activeBrowseCount()
        if (n <= 0) return
        var cur = root.activeBrowseIndexValue()
        if (cur < 0) {
            cur = delta > 0 ? 0 : n - 1
        } else {
            cur = cur + delta
        }
        while (cur >= 0 && cur < n && !root.isBrowseRowSelectable(cur)) {
            cur += (delta >= 0 ? 1 : -1)
        }
        if (cur < 0) {
            root.setActiveBrowseIndexValue(-1)
            if (root.inAmendDirectory) amendFilterField.forceActiveFocus()
            else searchField.forceActiveFocus()
            return
        }
        if (cur >= n) cur = n - 1
        while (cur >= 0 && !root.isBrowseRowSelectable(cur)) cur--
        root.setActiveBrowseIndexValue(cur)
        var lv = root.activeBrowseListView()
        if (lv && cur >= 0) {
            lv.positionViewAtIndex(cur, ListView.Contain)
        }
        keyCatcher.forceActiveFocus()
    }

    function activateBrowseRow() {
        if (root.inHome) {
            var tiles = ["articles", "landmark", "schedules", "amendments", "glossary", "appendices"]
            if (root.browseIndex >= 0 && root.browseIndex < tiles.length) root.selectTab(tiles[root.browseIndex])
            return
        }
        var idx = root.activeBrowseIndexValue()
        if (idx < 0) return
        if (root.inDirectory) {
            if (idx >= root.articlesBrowseModel.length) return
            var row = root.articlesBrowseModel[idx]
            if (row.rowKind === "preamble") {
                if (articlesListView) root.directoryScrollY = articlesListView.contentY
                if (root.store.index.byId["preamble"]) root.openItem(root.store.index.byId["preamble"], "", "", true)
            } else if (row.rowKind === "part") {
                root.openPartPage(row.part.number, true, "", "", null)
            }
            return
        }
        if (root.inPartPage) {
            if (idx >= root.partPageModel.length) return
            var prow = root.partPageModel[idx]
            if (prow.rowKind === "article" && prow.item) {
                root.openItem(prow.item, "", "", true)
            }
            return
        }
        if (root.inLandmark) {
            if (idx >= root.landmarkModel.length) return
            var lrow = root.landmarkModel[idx]
            if (lrow && lrow.item) {
                if (landmarkView) root.landmarkScrollY = landmarkView.contentY
                root.openItem(lrow.item, "", "", true)
            }
            return
        }
        if (root.inAmendDirectory) {
            if (idx >= root.amendmentsModel.length) return
            var arow = root.amendmentsModel[idx]
            if (arow.rowKind === "group") {
                root.openAmendActPage(arow.groupId, true, 0, 0)
            } else if (arow.rowKind === "note" && arow.note && arow.note.primaryTarget) {
                if (root.amendmentTargetShipped(arow.note.primaryTarget))
                    root.openAmendmentTarget(arow.note.primaryTarget)
            }
            return
        }
        if (root.inAmendActPage || root.inAmendProvisionView) {
            if (idx >= root.amendPageModel.length) return
            var nrow = root.amendPageModel[idx]
            if (nrow.rowKind === "note" && nrow.note && nrow.note.primaryTarget) {
                if (root.amendmentTargetShipped(nrow.note.primaryTarget))
                    root.openAmendmentTarget(nrow.note.primaryTarget)
            }
            return
        }
        var kind = root.tab === "schedules" ? "schedule" : (root.tab === "appendices" ? "appendix" : "glossary")
        var list = root.itemsOfKind(kind)
        if (idx >= 0 && idx < list.length) {
            root.openItem(list[idx], "", "", true)
        }
    }

    function browseSideways(dx) {
        if (root.inHome) {
            root.moveHomeTile(dx, 0)
            return
        }
        if (dx > 0) {
            root.activateBrowseRow()
            return
        }
        if (dx < 0) {
            if (root.inPartPage || root.inAmendActPage || root.inAmendProvisionView) {
                root.goBack()
            }
        }
    }

    function currentViewState() {
        return {
            tab: root.tab,
            query: root.query,
            selectedIndex: root.selectedIndex,
            activePartNumber: root.activePartNumber,
            directoryIndex: root.directoryIndex,
            directoryScrollY: (root.inDirectory && articlesListView) ? articlesListView.contentY : root.directoryScrollY,
            partPageIndex: root.partPageIndex,
            partPageScrollY: (root.inPartPage && partArticlesView) ? partArticlesView.contentY : root.partPageScrollY,
            activeAmendGroupId: root.activeAmendGroupId,
            amendDirIndex: root.amendDirIndex,
            amendDirScrollY: (root.inAmendDirectory && amendmentsView) ? amendmentsView.contentY : root.amendDirScrollY,
            amendPageIndex: root.amendPageIndex,
            amendPageScrollY: ((root.inAmendActPage || root.inAmendProvisionView) && amendPageView) ? amendPageView.contentY : root.amendPageScrollY,
            amendFilter: root.amendFilter,
            amendProvisionFilter: root.amendProvisionFilter,
            browseIndex: root.browseIndex,
            landmarkTopic: root.landmarkTopic,
            landmarkIndex: root.landmarkIndex,
            landmarkScrollY: (root.inLandmark && landmarkView) ? landmarkView.contentY : root.landmarkScrollY,
            detailItem: root.detailItem,
            detailClause: root.detailClause,
            activeListNumber: root.activeListNumber,
            scrollY: detailFlick ? detailFlick.contentY : 0
        }
    }

    function openItem(item, clause, listNum, pushHistory, restoreScrollY) {
        if (!item) return
        if (pushHistory !== false) {
            root.backStack = Nav.pushBack(root.backStack, root.currentViewState())
        }
        var shard = root.loadShard(item.shard)
        var entry = (shard && shard.entries && item.pos >= 0 && item.pos < shard.entries.length)
            ? shard.entries[item.pos] : null

        root.detailItem = item
        root.detailShardEntry = entry
        root.detailClause = clause || ""
        root.scheduleFilter = ""
        if (listNum) root.activeListNumber = listNum
        else if (entry && entry.lists && entry.lists.length > 0) root.activeListNumber = entry.lists[0].number || "I"

        if (item.kind === "article" || item.kind === "preamble") root.tab = "articles"
        else if (item.kind === "schedule") root.tab = "schedules"
        else if (item.kind === "appendix") root.tab = "appendices"
        else if (item.kind === "glossary") root.tab = "glossary"

        var targetIdx = -1
        if (clause && entry && entry.blocks) {
            targetIdx = Nav.findClauseBlockIndex(entry.blocks, clause)
        } else if (clause && entry && entry.lists) {
            var pm = String(clause).match(/^para\s+(\d+[A-Z]*)/i)
            if (pm) targetIdx = Nav.findClauseBlockIndex(entry.blocks, pm[1] + ".")
        }
        root.detailTargetBlock = targetIdx
        detailFlick.contentY = 0
        if (restoreScrollY !== undefined && restoreScrollY > 0) {
            Qt.callLater(function() {
                var maxY = Math.max(0, detailFlick.contentHeight - detailFlick.height)
                detailFlick.contentY = Math.max(0, Math.min(maxY, restoreScrollY))
            })
        } else if (targetIdx >= 0) {
            Qt.callLater(function() { root.scrollToBlock(targetIdx) })
        }
        keyCatcher.forceActiveFocus()
    }

    function scrollToBlock(idx) {
        if (idx < 0 || !blockRepeater || idx >= blockRepeater.count) return
        var item = blockRepeater.itemAt(idx)
        if (!item) return
        var maxY = Math.max(0, detailFlick.contentHeight - detailFlick.height)
        detailFlick.contentY = Math.max(0, Math.min(maxY, item.y))
    }

    function handleReaderLink(link) {
        if (!link || !root.ready) return
        var s = String(link)
        if (s.indexOf("art:") === 0) {
            var rest = s.slice(4)
            var sep = rest.indexOf(":")
            var artNum = (sep >= 0 ? rest.slice(0, sep) : rest).toUpperCase()
            var clause = sep >= 0 ? rest.slice(sep + 1) : ""
            var art = root.store.index.articleByNum[artNum]
            if (art) root.openItem(art, clause, "", true)
            return
        }
        if (s.indexOf("sch:") === 0) {
            var snum = s.slice(4)
            var sch = root.store.index.scheduleByNum[snum]
            if (sch) root.openItem(sch, "", "", true)
            return
        }
    }

    function openHit(hit) {
        if (!hit) return
        if (hit.jump) {
            if (hit.jump.kind === "amendments") {
                root.backStack = Nav.pushBack(root.backStack, root.currentViewState())
                searchField.text = ""
                root.selectTab("amendments")
                keyCatcher.forceActiveFocus()
                return
            }
            if (hit.jump.kind === "part") {
                root.backStack = Nav.pushBack(root.backStack, root.currentViewState())
                searchField.text = ""
                root.openPartPage(hit.jump.part.number, false, "", "", null)
                return
            }
            if (hit.jump.kind === "outline") {
                root.backStack = Nav.pushBack(root.backStack, root.currentViewState())
                searchField.text = ""
                root.openPartPage(hit.jump.part, false, "", hit.jump.text, null)
                return
            }
            if (hit.jump.kind === "schedule_list") {
                root.openItem(hit.jump.item, "", hit.jump.listNumber, true)
                return
            }
            if (hit.jump.kind === "item") {
                root.openItem(hit.jump.item, hit.jump.clause || "", "", true)
                return
            }
        }
        if (hit.entry) {
            root.openItem(hit.entry, "", "", true)
        }
    }

    function jumpToGlossaryCitation() {
        if (!root.detailItem || root.detailItem.kind !== "glossary" || !root.detailShardEntry) return
        var targetId = root.detailShardEntry.targetId || ""
        var targetClause = root.detailShardEntry.targetClause || ""
        if (!targetClause) {
            var para = String(root.detailShardEntry.citation || "").match(/para\s+\d+[A-Za-z]*(\([^)]+\))?/i)
            if (para) targetClause = para[0]
        }
        if (targetId && root.ready && root.store.index.byId[targetId]) {
            root.openItem(root.store.index.byId[targetId], targetClause, "", true)
            return
        }
        if (root.detailShardEntry.citation && root.ready) {
            var jmp = Search.parseSmartJump(root.store.index, root.detailShardEntry.citation)
            if (jmp && jmp.item) {
                root.openItem(jmp.item, jmp.clause || "", "", true)
            }
        }
    }

    function stepProvision(delta) {
        if (!root.detailItem || !root.readingOrder) return false
        var next = Nav.neighbor(root.readingOrder, root.detailItem.id, delta)
        if (!next) return false
        root.openItem(next, "", "", false)
        return true
    }

    function goBack() {
        var wasDetail = root.detailItem
        if (root.backStack.length === 0) {
            if (wasDetail) {
                root.detailItem = null
                root.detailShardEntry = null
                root.detailClause = ""
                root.detailTargetBlock = -1
                root.scheduleFilter = ""
                // §4.2: No history at all on an Article -> open that Article's Part Page (Article selected)
                if (wasDetail.kind === "article" && wasDetail.part) {
                    root.openPartPage(wasDetail.part, false, wasDetail.id, "", null)
                    return
                }
                root.activePartNumber = ""
                keyCatcher.forceActiveFocus()
                return
            }
            if (root.inPartPage) {
                root.activePartNumber = ""
                var savedDirY = root.directoryScrollY || 0
                Qt.callLater(function() {
                    if (articlesListView) {
                        var maxY = Math.max(0, articlesListView.contentHeight - articlesListView.height)
                        articlesListView.contentY = Math.max(0, Math.min(maxY, savedDirY))
                    }
                    keyCatcher.forceActiveFocus()
                })
                return
            }
            if (root.inAmendActPage || root.inAmendProvisionView) {
                root.activeAmendGroupId = ""
                root.amendProvisionFilter = ""
                root.rebuildAmendmentsModel()
                var savedAmY = root.amendDirScrollY || 0
                Qt.callLater(function() {
                    if (amendmentsView) {
                        var maxY = Math.max(0, amendmentsView.contentHeight - amendmentsView.height)
                        amendmentsView.contentY = Math.max(0, Math.min(maxY, savedAmY))
                    }
                    keyCatcher.forceActiveFocus()
                })
                return
            }
            return
        }

        var popped = Nav.popBack(root.backStack)
        root.backStack = popped.stack
        var st = popped.state
        if (st && st.detailItem) {
            root.openItem(
                st.detailItem,
                st.detailClause || "",
                st.activeListNumber || "",
                false,
                st.scrollY || 0
            )
            return
        }
        root.detailItem = null
        root.detailShardEntry = null
        root.detailClause = ""
        root.detailTargetBlock = -1
        root.scheduleFilter = ""
        if (st) {
            root.tab = st.tab || root.tab
            if (st.query && st.query.trim() !== "") {
                if (searchField.text !== st.query) searchField.text = st.query
                if (st.selectedIndex >= 0 && st.selectedIndex < root.results.length) {
                    root.selectResult(st.selectedIndex)
                    return
                }
            }
            if (st.tab === "articles") {
                if (st.activePartNumber) {
                    root.openPartPage(st.activePartNumber, false, "", "", st)
                    return
                }
                root.activePartNumber = ""
                if (st.directoryIndex !== undefined && st.directoryIndex >= 0) root.directoryIndex = st.directoryIndex
                var dy = st.directoryScrollY || 0
                Qt.callLater(function() {
                    if (articlesListView) {
                        var maxY = Math.max(0, articlesListView.contentHeight - articlesListView.height)
                        articlesListView.contentY = Math.max(0, Math.min(maxY, dy))
                    }
                    keyCatcher.forceActiveFocus()
                })
                return
            }
            if (st.tab === "landmark") {
                root.landmarkTopic = st.landmarkTopic || "All"
                root.rebuildLandmarkModel()
                root.landmarkIndex = (st.landmarkIndex !== undefined && st.landmarkIndex >= 0) ? st.landmarkIndex : -1
                var ly = st.landmarkScrollY || 0
                Qt.callLater(function() {
                    if (landmarkView) {
                        var maxY = Math.max(0, landmarkView.contentHeight - landmarkView.height)
                        landmarkView.contentY = Math.max(0, Math.min(maxY, ly))
                    }
                    keyCatcher.forceActiveFocus()
                })
                return
            }
            if (st.tab === "amendments") {
                root.amendFilter = st.amendFilter || ""
                root.amendProvisionFilter = st.amendProvisionFilter || ""
                root.activeAmendGroupId = st.activeAmendGroupId || ""
                root.requestAmendments()
                root.rebuildAmendmentsModel()
                if (root.activeAmendGroupId !== "" || root.amendProvisionFilter !== "") {
                    root.amendPageIndex = st.amendPageIndex >= 0 ? st.amendPageIndex : -1
                    var apy = st.amendPageScrollY || 0
                    Qt.callLater(function() {
                        if (amendPageView) {
                            var maxY = Math.max(0, amendPageView.contentHeight - amendPageView.height)
                            amendPageView.contentY = Math.max(0, Math.min(maxY, apy))
                        }
                        keyCatcher.forceActiveFocus()
                    })
                } else {
                    root.amendDirIndex = st.amendDirIndex >= 0 ? st.amendDirIndex : -1
                    var ady = st.amendDirScrollY || 0
                    Qt.callLater(function() {
                        if (amendmentsView) {
                            var maxY = Math.max(0, amendmentsView.contentHeight - amendmentsView.height)
                            amendmentsView.contentY = Math.max(0, Math.min(maxY, ady))
                        }
                        keyCatcher.forceActiveFocus()
                    })
                }
                return
            }
            if (st.browseIndex >= 0) {
                root.browseIndex = st.browseIndex
                keyCatcher.forceActiveFocus()
                return
            }
        }
        searchField.forceActiveFocus()
    }

    function clearOrClose() {
        if (root.detailItem) {
            root.goBack()
        } else if (root.inPartPage || root.inAmendActPage || root.inAmendProvisionView) {
            root.goBack()
        } else if (root.tab === "amendments" && root.amendFilter.length > 0) {
            root.amendFilter = ""
            if (amendFilterField) amendFilterField.text = ""
            keyCatcher.forceActiveFocus()
        } else if (root.query.length > 0) {
            searchField.text = ""
            searchField.forceActiveFocus()
        } else {
            root.close()
        }
    }

    function typeIntoSearch(text) {
        if (text === "/") {
            searchField.forceActiveFocus()
            searchField.selectAll()
            return
        }
        root.detailItem = null
        root.detailShardEntry = null
        root.browseIndex = -1
        if (text === "\b") {
            searchField.text = searchField.text.substring(0, Math.max(0, searchField.text.length - 1))
        } else {
            searchField.text += text
        }
        searchField.forceActiveFocus()
    }

    function scrollDetail(dy) {
        var step = Style.space(64)
        var maxY = Math.max(0, detailFlick.contentHeight - detailFlick.height)
        detailFlick.contentY = Math.max(0, Math.min(maxY, detailFlick.contentY + dy * step))
    }

    function handleCtrlTab(event) {
        if (!(event.modifiers & Qt.ControlModifier)) return false
        if (event.key === Qt.Key_Left || event.key === Qt.Key_Backtab) {
            root.cycleTab(-1); event.accepted = true; return true
        }
        if (event.key === Qt.Key_Right || event.key === Qt.Key_Tab) {
            root.cycleTab(1); event.accepted = true; return true
        }
        if (event.key === Qt.Key_C && root.detailItem) {
            root.copyDetail(); event.accepted = true; return true
        }
        return false
    }

    function copyDetail() {
        if (!root.detailItem) return
        clipper.text = Nav.formatCopyText(root.detailItem, root.detailShardEntry, root.activeListNumber)
        clipper.selectAll()
        clipper.copy()
        root.copyFlash = "Copied"
        copyTimer.restart()
    }

    function articlesForPart(partNum) {
        if (!root.ready) return []
        var items = root.store.index.items
        var out = []
        for (var i = 0; i < items.length; i++) {
            if (items[i].kind === "article" && items[i].part === partNum) out.push(items[i])
        }
        return out
    }

    function itemsOfKind(kind) {
        if (!root.ready) return []
        var items = root.store.index.items
        var out = []
        for (var i = 0; i < items.length; i++) {
            if (items[i].kind === kind) out.push(items[i])
        }
        return out
    }

    function usesListBlocks() {
        var e = root.detailShardEntry
        return !!(e && e.lists && e.lists.length > 0 && e.lists[0].blocks && e.lists[0].blocks.length > 0)
    }

    function activeListBlocks() {
        var lists = root.detailShardEntry.lists
        for (var i = 0; i < lists.length; i++) {
            if (lists[i].number === root.activeListNumber) return lists[i].blocks || []
        }
        return lists[0].blocks || []
    }

    function labelInText(label, text) {
        var core = String(label || "").trim()
        if (!core) return false
        var t = String(text || "").trim()
        if (t.indexOf(core) !== 0) return false
        var last = core.charAt(core.length - 1)
        var next = t.charAt(core.length)
        if (/[0-9A-Za-z]/.test(last) && /[0-9A-Za-z]/.test(next)) return false
        return true
    }

    function blockSplitCols(b) {
        if (!b || !root.detailItem || root.detailItem.kind !== "schedule") return null
        if (Array.isArray(b.cells) && b.cells.length >= 2) {
            return { c1: String(b.cells[0] || ""), c2: String(b.cells.slice(1).join("  ") || ""), alignRight: root.detailItem.number === "4", boldFirst: b.kind === "table_header" || root.detailItem.number === "1" }
        }
        var txt = String(b.text || "")
        if (root.detailItem.number === "1" && b.kind === "item") {
            var nl = txt.indexOf("\n")
            if (nl > 0) {
                return { c1: txt.slice(0, nl), c2: txt.slice(nl + 1), alignRight: false, boldFirst: true }
            }
        }
        if (root.detailItem.number === "4" && b.kind === "item") {
            var m = txt.match(/^([\s\S]*?)\s*\.{4,}\s*([\s\S]+)$/)
            if (m) {
                return { c1: m[1].trim(), c2: m[2].trim(), alignRight: true, boldFirst: false }
            }
        }
        return null
    }

    function blockDisplayText(b) {
        if (!b) return ""
        var lbl = String(b.label || "").trim()
        var txt = String(b.text || "").trim()
        if (lbl && txt !== "" && !root.labelInText(lbl, txt)) return lbl + " " + txt
        return txt !== "" ? txt : lbl
    }

    function blockMarkup(b) {
        var raw = root.blockDisplayText(b)
        if (!root.ready) return Search.escapeHtml(raw)
        return Search.linkifyBlock(raw, root.store.index)
    }

    function subtitleMarkup(text) {
        if (!text) return ""
        if (!root.ready) return Search.escapeHtml(text)
        return Search.linkifyBlock(text, root.store.index)
    }

    function scheduleTableRows() {
        var e = root.detailShardEntry
        if (!e || !root.detailItem || root.detailItem.kind !== "schedule") return []
        var rawRows = null
        if (e.table && Array.isArray(e.table.rows)) rawRows = e.table.rows
        else if (Array.isArray(e.rows)) rawRows = e.rows
        else if (Array.isArray(e.entries)) rawRows = e.entries
        if (!rawRows || rawRows.length === 0) return []
        var f = root.scheduleFilter.trim().toLowerCase()
        var out = []
        for (var i = 0; i < rawRows.length; i++) {
            var r = rawRows[i]
            var col1 = ""
            var col2 = ""
            if (Array.isArray(r.cells)) {
                col1 = String(r.cells[0] || "")
                col2 = String(r.cells.slice(1).join("  ") || "")
            } else if (r.name !== undefined || r.territories !== undefined) {
                col1 = (r.number ? r.number + ". " : "") + String(r.name || "")
                col2 = String(r.territories || "")
            } else if (r.state !== undefined || r.seats !== undefined) {
                col1 = (r.number ? r.number + ". " : "") + String(r.state || "")
                col2 = String(r.seats || "")
            } else {
                col1 = r.number ? (String(r.number) + ".") : ""
                col2 = String(r.text || r.language || "")
            }
            if (f && col1.toLowerCase().indexOf(f) < 0 && col2.toLowerCase().indexOf(f) < 0) continue
            out.push({ col1: col1, col2: col2, header: !!r.header })
        }
        return out
    }

    function scheduleTableHeaders() {
        var e = root.detailShardEntry
        if (!e || !root.detailItem || root.detailItem.kind !== "schedule") return []
        if (e.table && Array.isArray(e.table.headers)) return e.table.headers
        if (Array.isArray(e.headers)) return e.headers
        if (Array.isArray(e.columns)) return e.columns
        if (root.scheduleTableRows().length > 0) {
            if (root.detailItem.number === "1") return ["Name", "Territories"]
            if (root.detailItem.number === "4") return ["State / Union territory", "Seats"]
        }
        return []
    }

    function filteredScheduleBlocks() {
        if (!root.detailShardEntry) return []
        var blocks = root.usesListBlocks() ? root.activeListBlocks() : root.detailShardEntry.blocks
        if (!blocks) return []
        var f = root.scheduleFilter.trim().toLowerCase()
        if (!f || !root.detailItem || root.detailItem.kind !== "schedule") return blocks
        var out = []
        for (var i = 0; i < blocks.length; i++) {
            var b = blocks[i]
            var lbl = String(b.label || "").toLowerCase()
            var txt = String(b.text || "").toLowerCase()
            if (lbl.indexOf(f) >= 0 || txt.indexOf(f) >= 0) out.push(b)
        }
        return out
    }

    function activeScheduleListEntries() {
        if (!root.detailShardEntry || !root.detailShardEntry.lists) return []
        if (root.usesListBlocks()) return []
        var lists = root.detailShardEntry.lists
        var chosen = null
        for (var i = 0; i < lists.length; i++) {
            if (lists[i].number === root.activeListNumber) { chosen = lists[i]; break }
        }
        if (!chosen && lists.length > 0) chosen = lists[0]
        if (!chosen || !chosen.entries) return []
        var f = root.scheduleFilter.trim().toLowerCase()
        if (!f) return chosen.entries
        var out = []
        for (var j = 0; j < chosen.entries.length; j++) {
            var e = chosen.entries[j]
            var numStr = String(e.number || "").toLowerCase()
            var txtStr = String(e.text || "").toLowerCase()
            if (numStr === f || numStr.indexOf(f) === 0 || txtStr.indexOf(f) >= 0) out.push(e)
        }
        return out
    }

    function detailBreadcrumb() {
        if (!root.detailItem) return ""
        var it = root.detailItem
        if (it.kind === "preamble") return "Constitution of India \u203a Preamble"
        if (it.kind === "article") {
            var crumbs = ["Part " + it.part + (it.partHeading ? " (" + it.partHeading + ")" : "")]
            if (root.ready && root.store.index.outline && root.store.index.outline[it.number]) {
                var pair = root.store.index.outline[it.number]
                if (pair[0]) crumbs.push(pair[0])
                if (pair[1]) crumbs.push(pair[1])
            }
            crumbs.push("Article " + it.number)
            return crumbs.join(" \u203a ")
        }
        if (it.kind === "schedule") {
            if (root.detailShardEntry && root.detailShardEntry.lists && root.detailShardEntry.lists.length > 0)
                return it.heading + " \u203a List " + root.activeListNumber
            return "Schedules \u203a " + it.heading
        }
        if (it.kind === "appendix") return "Appendices \u203a " + it.heading
        if (it.kind === "glossary") return "Glossary \u203a " + (root.detailShardEntry ? (root.detailShardEntry.citation || "") : "")
        return ""
    }

    function blockIndent(kind) {
        if (kind === "subclause") return Style.space(22)
        if (kind === "item") return Style.space(42)
        if (kind === "proviso" || kind === "explanation") return Style.space(20)
        return 0
    }

    Item {
        id: storeHolder
        visible: false
        property var index: null
        property var meta: null
        property real loadMs: 0
        property string error: ""
    }

    TextEdit {
        id: clipper
        width: 1
        height: 1
        visible: true
        opacity: 0
        readOnly: true
        textFormat: TextEdit.PlainText
        wrapMode: TextEdit.NoWrap
    }

    Timer {
        id: copyTimer
        interval: 1200
        repeat: false
        onTriggered: root.copyFlash = ""
    }

    component QuietLabel: Text {
        width: parent ? parent.width : 0
        textFormat: Text.PlainText
        wrapMode: Text.WordWrap
        color: root.secondaryText
        font.family: root.fontFamily
        font.pixelSize: root.fontNote
        lineHeight: 1.35
    }

    component BodyText: Text {
        width: parent ? parent.width : 0
        textFormat: Text.PlainText
        wrapMode: Text.WordWrap
        color: root.bodyText
        font.family: root.fontFamily
        font.pixelSize: root.fontReader
        lineHeight: 1.45
    }


    KeyboardPanel {
        id: panel
        anchorItem: root.anchorItem
        owner: root.hostWidget || root
        bar: root.bar
        open: root.opened
        focusTarget: searchField
        contentWidth: panel.fittedContentWidth(root.desiredWidth)
        contentHeight: panel.fittedContentHeight(root.desiredInnerHeight)

        PanelKeyCatcher {
            id: keyCatcher
            anchors.fill: parent
            blocked: searchField.activeFocus || resultsView.activeFocus || schedFilterField.activeFocus || amendFilterField.activeFocus || amendProvFilterField.activeFocus
            onCloseRequested: root.clearOrClose()
            onTabRequested: function(direction) { root.switchPanel(direction) }
            onActivateRequested: function() {
                if (root.detailItem) {
                    if (root.detailItem.kind === "glossary") root.jumpToGlossaryCitation()
                } else if (!root.searching) {
                    root.activateBrowseRow()
                }
            }
            onMoveRequested: function(dx, dy) {
                if (root.detailItem) {
                    if (dx < 0) {
                        if (!root.stepProvision(-1)) root.goBack()
                    } else if (dx > 0) {
                        root.stepProvision(1)
                    } else if (dy !== 0) {
                        root.scrollDetail(dy)
                    }
                } else if (!root.searching) {
                    if (dy !== 0) root.moveBrowse(dy)
                    else if (dx !== 0) root.browseSideways(dx)
                }
            }
            onTextKey: function(text, modifiers) {
                if (modifiers & Qt.ControlModifier) {
                    if ((text === "c" || text === "C") && root.detailItem) root.copyDetail()
                    return
                }
                if (modifiers & (Qt.AltModifier | Qt.MetaModifier)) return
                if (text === "\b" && (root.detailItem || root.inPartPage || root.inAmendActPage || root.inAmendProvisionView)) {
                    root.goBack(); return
                }
                if (text === "[") {
                    if (root.detailItem) { root.stepProvision(-1); return }
                    if (root.inPartPage) { root.stepPart(-1); return }
                    if (root.inAmendActPage) { root.stepAmendGroup(-1); return }
                }
                if (text === "]") {
                    if (root.detailItem) { root.stepProvision(1); return }
                    if (root.inPartPage) { root.stepPart(1); return }
                    if (root.inAmendActPage) { root.stepAmendGroup(1); return }
                }
                if (text === "/") { searchField.forceActiveFocus(); searchField.selectAll(); return }
                if (text.charCodeAt(0) >= 32 || text === "\b") root.typeIntoSearch(text)
            }
            Keys.onPressed: function(event) {
                if (root.handleCtrlTab(event)) return
            }
        }

        Item {
            id: inner
            anchors.fill: parent
            anchors.margins: Style.space(20)
            clip: true

            Column {
                id: topChrome
                anchors.top: parent.top
                width: parent.width
                spacing: root.gapChrome

                TextField {
                    id: searchField
                    objectName: "searchField"
                    width: parent.width
                    placeholderText: "Jump (21, Art 21A, 19(1)(a), Sch 7 List II, Part IVA) or search full text"
                    foreground: root.textColor
                    font.family: root.fontFamily
                    font.pixelSize: root.fontControl
                    maximumLength: 140
                    onTextChanged: {
                        root.query = text
                        if (text.trim() !== "") {
                            root.detailItem = null
                            root.detailShardEntry = null
                            root.browseIndex = -1
                        }
                        root.runSearch()
                    }
                    Keys.onPressed: function(event) {
                        if (root.handleCtrlTab(event)) return
                        if (event.key === Qt.Key_Escape) {
                            root.clearOrClose()
                            event.accepted = true
                        } else if (event.key === Qt.Key_Down || event.key === Qt.Key_Up) {
                            if (root.results.length > 0) {
                                root.selectResult(event.key === Qt.Key_Down ? 0 : root.shownResults.length - 1)
                            } else if (!root.searching && !root.inDetail) {
                                root.moveBrowse(event.key === Qt.Key_Down ? 1 : -1)
                            }
                            event.accepted = true
                        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                            if (root.results.length > 0) root.openHit(root.results[0])
                            event.accepted = true
                        } else if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
                            root.switchPanel(event.key === Qt.Key_Backtab ? -1 : 1)
                            event.accepted = true
                        }
                    }
                }

                Row {
                    id: tabRow
                    objectName: "tabRow"
                    width: parent.width
                    spacing: Style.space(6)
                    visible: root.ready && root.loadError === ""

                    Repeater {
                        model: root.tabNames
                        delegate: Button {
                            id: tabBtn
                            required property string modelData
                            text: root.tabLabel(tabBtn.modelData)
                            bordered: root.tab === tabBtn.modelData
                            foreground: root.tab === tabBtn.modelData ? root.accentColor : root.textColor
                            fontFamily: root.fontFamily
                            fontSize: root.fontControl
                            onClicked: root.selectTab(tabBtn.modelData)
                        }
                    }
                }

                QuietLabel {
                    visible: !root.inDetail && (root.loadError !== "" || !root.ready || (root.searching && root.results.length === 0))
                    text: root.loadError !== "" ? root.loadError
                        : !root.ready ? "Loading\u2026"
                        : "No provisions match \u201c" + root.query.trim() + "\u201d."
                    color: root.loadError !== "" ? root.warnColor : root.secondaryText
                }
            }

            Item {
                id: bodySlot
                objectName: "bodySlot"
                anchors.top: topChrome.bottom
                anchors.bottom: parent.bottom
                anchors.topMargin: root.gapChrome
                width: parent.width
                clip: true

                // ---- Search Results
                ListView {
                    id: resultsView
                    objectName: "resultsView"
                    anchors.fill: parent
                    visible: root.ready && !root.inDetail && root.searching && root.results.length > 0
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    spacing: Style.space(6)
                    model: root.shownResults
                    keyNavigationEnabled: false
                    highlightFollowsCurrentItem: false

                    header: Item {
                        width: resultsView.width
                        height: searchCountText.implicitHeight + Style.space(8)
                        Text {
                            id: searchCountText
                            objectName: "searchCount"
                            x: Style.space(10)
                            textFormat: Text.PlainText
                            text: root.searchCountLabel
                            color: root.secondaryText
                            font.family: root.fontFamily
                            font.pixelSize: root.fontNote
                        }
                    }

                    footer: Item {
                        width: resultsView.width
                        height: root.resultsCapped ? showAllBox.height + Style.space(8) : 0
                        visible: root.resultsCapped
                        Rectangle {
                            id: showAllBox
                            objectName: "showAllResults"
                            x: Style.space(4)
                            width: parent.width - Style.space(8)
                            height: showAllText.implicitHeight + Style.space(14)
                            radius: Style.cornerRadius
                            color: root.showAllSelected && resultsView.activeFocus
                                ? Style.selectionFillFor(root.textColor, root.accentColor)
                                : Style.normalFill
                            border.width: root.showAllSelected && resultsView.activeFocus ? 2 : 1
                            border.color: root.showAllSelected && resultsView.activeFocus ? root.accentColor : Style.normalBorderColor
                            Text {
                                id: showAllText
                                anchors.centerIn: parent
                                textFormat: Text.PlainText
                                text: "Show all " + root.results.length + " results"
                                color: root.accentColor
                                font.family: root.fontFamily
                                font.pixelSize: root.fontBody
                                font.bold: true
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.revealAllResults()
                            }
                        }
                    }

                    Keys.onPressed: function(event) {
                        if (root.handleCtrlTab(event)) return
                        if (event.key === Qt.Key_Escape) {
                            root.clearOrClose(); event.accepted = true
                        } else if (event.key === Qt.Key_Down) {
                            root.moveResultDown()
                            event.accepted = true
                        } else if (event.key === Qt.Key_Up) {
                            root.moveResultUp()
                            event.accepted = true
                        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                            root.activateResult()
                            event.accepted = true
                        } else if (event.text && event.text.length === 1 && event.text.charCodeAt(0) >= 32) {
                            root.typeIntoSearch(event.text); event.accepted = true
                        }
                    }

                    delegate: Item {
                        id: resRow
                        required property var modelData
                        required property int index
                        width: resultsView.width
                        height: resCol.implicitHeight + Style.space(14)
                        readonly property bool selected: resultsView.activeFocus && root.selectedIndex === resRow.index

                        Rectangle {
                            anchors.fill: parent
                            color: resRow.selected ? Style.selectionFillFor(root.textColor, root.accentColor) : "transparent"
                            radius: Style.cornerRadius
                        }

                        Column {
                            id: resCol
                            x: Style.space(10)
                            y: Style.space(7)
                            width: parent.width - Style.space(20)
                            spacing: Style.space(3)

                            Text {
                                textFormat: Text.PlainText
                                text: resRow.modelData.jump ? "\u21b3 " + resRow.modelData.title : resRow.modelData.title
                                color: (resRow.selected || resRow.modelData.jump) ? root.accentColor : root.textColor
                                font.family: root.fontFamily
                                font.pixelSize: root.fontHeading
                                font.bold: true
                                elide: Text.ElideRight
                                width: parent.width
                            }

                            QuietLabel {
                                text: resRow.modelData.subtitle || ""
                                font.pixelSize: root.fontNote
                            }

                            Text {
                                width: parent.width
                                textFormat: Text.StyledText
                                wrapMode: Text.WordWrap
                                maximumLineCount: 2
                                elide: Text.ElideRight
                                text: Search.snippetMarkup(resRow.modelData.snippet, root.accentColor.toString())
                                color: root.bodyText
                                font.family: root.fontFamily
                                font.pixelSize: root.fontNote
                                lineHeight: 1.35
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.openHit(resRow.modelData)
                        }
                    }
                }

                // ---- Tab 0: Home Page (default landing page)
                Flickable {
                    id: homeView
                    objectName: "homeView"
                    anchors.fill: parent
                    visible: root.ready && root.inHome
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    contentWidth: width
                    contentHeight: homeCol.implicitHeight + Style.space(6)

                    Column {
                        id: homeCol
                        width: homeView.width
                        spacing: Style.space(3)

                        // Header (28 px bold + 1-line subtitle)
                        Column {
                            width: parent.width
                            spacing: Style.space(2)

                            Text {
                                objectName: "homeTitle"
                                width: parent.width
                                textFormat: Text.PlainText
                                wrapMode: Text.WordWrap
                                text: "Constitution of India"
                                color: root.accentColor
                                font.family: root.fontFamily
                                font.pixelSize: root.fontTitle
                                font.bold: true
                                lineHeight: 1.2
                            }

                            Text {
                                width: parent.width
                                textFormat: Text.PlainText
                                wrapMode: Text.WordWrap
                                text: "Offline bare-text reader \u00b7 Present Constitution only \u00b7 Up to 106th Amendment Act, 2023"
                                color: root.secondaryText
                                font.family: root.fontFamily
                                font.pixelSize: root.fontBody
                            }
                        }

                        // Quick-entry 3x2 responsive tile grid
                        Grid {
                            id: homeGrid
                            objectName: "homeGrid"
                            width: parent.width
                            columns: width < Style.space(640) ? 2 : 3
                            spacing: Style.space(4)

                            Repeater {
                                model: [
                                    { tab: "articles", title: "Articles", sub: "25 Parts \u00b7 471 Articles" },
                                    { tab: "landmark", title: "Landmark", sub: "Famous & notable provisions" },
                                    { tab: "schedules", title: "Schedules", sub: "12 Schedules" },
                                    { tab: "amendments", title: "Amendments", sub: "181 Acts \u00b7 781 notes" },
                                    { tab: "glossary", title: "Glossary", sub: "108 defined terms" },
                                    { tab: "appendices", title: "Appendices", sub: "3 Appendices" }
                                ]
                                delegate: Rectangle {
                                    id: tile
                                    required property var modelData
                                    required property int index
                                    readonly property bool keyFocused: root.inHome && root.browseIndex === tile.index
                                    width: Math.floor((homeGrid.width - homeGrid.spacing * (homeGrid.columns - 1)) / homeGrid.columns)
                                    height: tileCol.implicitHeight + Style.space(6)
                                    color: (tileMouse.containsMouse || tile.keyFocused)
                                        ? Style.selectionFillFor(root.textColor, root.accentColor)
                                        : Style.normalFill
                                    border.width: tile.keyFocused ? 2 : 1
                                    border.color: (tileMouse.containsMouse || tile.keyFocused) ? root.accentColor : Style.normalBorderColor

                                    Column {
                                        id: tileCol
                                        x: Style.space(14)
                                        y: Style.space(3)
                                        width: parent.width - Style.space(28)
                                        spacing: Style.space(2)

                                        Row {
                                            width: parent.width
                                            spacing: Style.space(6)

                                            Text {
                                                width: parent.width - Style.space(20)
                                                textFormat: Text.PlainText
                                                text: tile.modelData.title
                                                color: tileMouse.containsMouse ? root.accentColor : root.textColor
                                                font.family: root.fontFamily
                                                font.pixelSize: root.fontHeading
                                                font.bold: true
                                            }

                                            Text {
                                                width: Style.space(14)
                                                horizontalAlignment: Text.AlignRight
                                                textFormat: Text.PlainText
                                                text: "\u203a"
                                                color: tileMouse.containsMouse ? root.accentColor : root.secondaryText
                                                font.family: root.fontFamily
                                                font.pixelSize: root.fontHeading
                                            }
                                        }

                                        Text {
                                            width: parent.width
                                            textFormat: Text.PlainText
                                            wrapMode: Text.WordWrap
                                            text: tile.modelData.sub
                                            color: root.secondaryText
                                            font.family: root.fontFamily
                                            font.pixelSize: root.fontNote
                                        }
                                    }

                                    MouseArea {
                                        id: tileMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.selectTab(tile.modelData.tab)
                                    }
                                }
                            }
                        }

                        // About this plugin
                        Column {
                            width: parent.width
                            spacing: Style.space(3)

                            Text {
                                width: parent.width
                                textFormat: Text.PlainText
                                text: "ABOUT THIS PLUGIN"
                                color: root.secondaryText
                                font.family: root.fontFamily
                                font.pixelSize: root.fontNote
                                font.bold: true
                            }

                            Text {
                                width: parent.width
                                textFormat: Text.PlainText
                                wrapMode: Text.WordWrap
                                text: "A clean bare-text offline reader for the present Constitution of India as in force today. Footnotes, omission asterisks, editorial brackets, and repealed or omitted provisions are kept out of the reading body, while the full official amendment trail lives in its own Amendments tab."
                                color: root.bodyText
                                font.family: root.fontFamily
                                font.pixelSize: root.fontBody
                                lineHeight: 1.26
                            }
                        }

                        // How to use
                        Column {
                            width: parent.width
                            spacing: Style.space(2)

                            Text {
                                width: parent.width
                                textFormat: Text.PlainText
                                text: "HOW TO USE"
                                color: root.secondaryText
                                font.family: root.fontFamily
                                font.pixelSize: root.fontNote
                                font.bold: true
                            }

                            Repeater {
                                model: [
                                    { k: "Jump & Search:", v: "Type 21A, 19(1)(a), Sch 7 List II, Part IVA, or any phrase in the top search bar." },
                                    { k: "Browse by Part:", v: "Open any Part for its own dedicated page with Chapter/Section jump chips, then open any Article." },
                                    { k: "Links & History:", v: "Click inline Article references inside text; use Amendment history \u2192 at the bottom of a provision for its verbatim amendment trail." },
                                    { k: "Keyboard:", v: "/ search, \u2191/\u2193 + Enter open, \u2190/Esc back, [/] prev/next Part or Act, Ctrl+\u2190/Ctrl+\u2192 switch tabs." }
                                ]
                                delegate: Row {
                                    id: guideRow
                                    required property var modelData
                                    width: homeCol.width
                                    spacing: Style.space(8)

                                    Text {
                                        width: Style.space(160)
                                        textFormat: Text.PlainText
                                        text: guideRow.modelData.k
                                        color: root.textColor
                                        font.family: root.fontFamily
                                        font.pixelSize: root.fontBody
                                        font.bold: true
                                        lineHeight: 1.22
                                    }

                                    Text {
                                        width: parent.width - Style.space(168)
                                        textFormat: Text.PlainText
                                        wrapMode: Text.WordWrap
                                        text: guideRow.modelData.v
                                        color: root.bodyText
                                        font.family: root.fontFamily
                                        font.pixelSize: root.fontBody
                                        lineHeight: 1.22
                                    }
                                }
                            }
                        }

                        // Official Source & Edition (plain text, zero italics)
                        Column {
                            width: parent.width
                            spacing: Style.space(2)

                            Text {
                                width: parent.width
                                textFormat: Text.PlainText
                                text: "OFFICIAL SOURCE & EDITION"
                                color: root.secondaryText
                                font.family: root.fontFamily
                                font.pixelSize: root.fontNote
                                font.bold: true
                            }

                            Text {
                                width: parent.width
                                textFormat: Text.PlainText
                                wrapMode: Text.WordWrap
                                text: "Official English edition: The Constitution of India [As on 10th September, 2026], Legislative Department, Ministry of Law and Justice, Government of India (up to the Constitution (One Hundred and Sixth Amendment) Act, 2023)."
                                color: root.bodyText
                                font.family: root.fontFamily
                                font.pixelSize: root.fontNote
                                lineHeight: 1.26
                            }

                            Text {
                                width: parent.width
                                textFormat: Text.PlainText
                                wrapMode: Text.WordWrap
                                text: "Note: The Constitution (One Hundred and Seventh Amendment) Act, 2026 (assent 12 Dec 2026) is not yet incorporated in the official edition. 100% offline \u2014 zero network requests, verbatim official text only."
                                color: root.secondaryText
                                font.family: root.fontFamily
                                font.pixelSize: root.fontNote
                                lineHeight: 1.26
                            }
                        }

                        // Bottom credit on Home page
                        Rectangle {
                            width: parent.width
                            height: 1
                            color: Qt.rgba(root.textColor.r, root.textColor.g, root.textColor.b, 0.14)
                        }

                        Text {
                            objectName: "homeCredit"
                            width: parent.width
                            textFormat: Text.PlainText
                            text: "Made by Suyash Verma \u00b7 MIT License"
                            color: root.secondaryText
                            font.family: root.fontFamily
                            font.pixelSize: root.fontNote
                        }
                    }
                }

                // ---- Tab 2: Landmark & Notable Provisions
                Item {
                    id: landmarkPage
                    objectName: "landmarkPage"
                    anchors.fill: parent
                    visible: root.ready && root.inLandmark

                    Column {
                        id: landmarkTop
                        width: parent.width
                        spacing: Style.space(8)

                        Column {
                            width: parent.width
                            spacing: Style.space(3)

                            Text {
                                objectName: "landmarkTitle"
                                width: parent.width
                                textFormat: Text.PlainText
                                wrapMode: Text.WordWrap
                                text: "Landmark & Notable Provisions"
                                color: root.accentColor
                                font.family: root.fontFamily
                                font.pixelSize: root.fontPageTitle
                                font.bold: true
                                lineHeight: 1.2
                            }

                            Text {
                                width: parent.width
                                textFormat: Text.PlainText
                                wrapMode: Text.WordWrap
                                text: "Frequently referenced provisions of the Constitution, tagged by topic."
                                color: root.secondaryText
                                font.family: root.fontFamily
                                font.pixelSize: root.fontBody
                            }
                        }

                        Flow {
                            id: landmarkTopicBar
                            objectName: "landmarkTopicBar"
                            width: parent.width
                            spacing: Style.space(6)

                            Repeater {
                                model: root.landmarkTopics
                                delegate: Button {
                                    id: topicChip
                                    required property string modelData
                                    readonly property bool active: root.landmarkTopic === topicChip.modelData
                                    text: topicChip.modelData
                                    bordered: true
                                    foreground: topicChip.active ? root.accentColor : root.textColor
                                    fontFamily: root.fontFamily
                                    fontSize: root.fontNote
                                    onClicked: {
                                        root.landmarkTopic = topicChip.modelData
                                        root.landmarkIndex = -1
                                        if (landmarkView) landmarkView.contentY = 0
                                    }
                                }
                            }
                        }
                    }

                    ListView {
                        id: landmarkView
                        objectName: "landmarkView"
                        anchors.top: landmarkTop.bottom
                        anchors.topMargin: Style.space(10)
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        spacing: Style.space(4)
                        model: root.landmarkModel
                        keyNavigationEnabled: false
                        highlightFollowsCurrentItem: false

                        delegate: Rectangle {
                            id: lmRow
                            required property var modelData
                            required property int index
                            width: landmarkView.width
                            height: lmInner.implicitHeight + Style.space(18)
                            readonly property bool selected: root.landmarkIndex === lmRow.index
                            color: selected
                                ? Style.selectionFillFor(root.textColor, root.accentColor)
                                : "transparent"

                            Row {
                                id: lmInner
                                x: Style.space(10)
                                y: Style.space(9)
                                width: parent.width - Style.space(20)
                                spacing: Style.space(10)

                                Text {
                                    width: Style.space(160)
                                    textFormat: Text.PlainText
                                    wrapMode: Text.WordWrap
                                    text: lmRow.modelData.label || ""
                                    color: lmRow.selected ? root.accentColor : root.accentColor
                                    font.family: root.fontFamily
                                    font.pixelSize: root.fontBody
                                    font.bold: true
                                }

                                Text {
                                    width: Math.max(Style.space(120), parent.width - Style.space(160) - tagPill.width - Style.space(46))
                                    textFormat: Text.PlainText
                                    wrapMode: Text.WordWrap
                                    text: lmRow.modelData.heading || ""
                                    color: lmRow.selected ? root.accentColor : root.bodyText
                                    font.family: root.fontFamily
                                    font.pixelSize: root.fontBody
                                }

                                Rectangle {
                                    id: tagPill
                                    width: tagTxt.implicitWidth + Style.space(14)
                                    height: tagTxt.implicitHeight + Style.space(6)
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: Style.normalFill
                                    border.width: 1
                                    border.color: Style.normalBorderColor

                                    Text {
                                        id: tagTxt
                                        anchors.centerIn: parent
                                        textFormat: Text.PlainText
                                        text: lmRow.modelData.topic || ""
                                        color: root.secondaryText
                                        font.family: root.fontFamily
                                        font.pixelSize: root.fontFine
                                    }
                                }

                                Text {
                                    width: Style.space(16)
                                    anchors.verticalCenter: parent.verticalCenter
                                    horizontalAlignment: Text.AlignRight
                                    textFormat: Text.PlainText
                                    text: "\u203a"
                                    color: lmRow.selected ? root.accentColor : root.secondaryText
                                    font.family: root.fontFamily
                                    font.pixelSize: root.fontBody
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.landmarkIndex = lmRow.index
                                    root.landmarkScrollY = landmarkView.contentY
                                    if (lmRow.modelData.item)
                                        root.openItem(lmRow.modelData.item, "", "", true)
                                }
                            }
                        }
                    }
                }

                // ---- Tab 1 Level 1: Parts Directory (Preamble card + 25 active Parts, no inline expansion)
                ListView {
                    id: articlesListView
                    objectName: "articlesListView"
                    anchors.fill: parent
                    visible: root.ready && root.inDirectory
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    spacing: Style.space(6)
                    model: root.articlesBrowseModel
                    keyNavigationEnabled: false
                    highlightFollowsCurrentItem: false

                    delegate: Item {
                        id: browseRow
                        required property var modelData
                        required property int index
                        width: articlesListView.width
                        readonly property string rk: browseRow.modelData.rowKind
                        readonly property bool selected: root.directoryIndex === browseRow.index && browseRow.modelData.selectable

                        height: rk === "preamble" ? preBox.height : partBox.height

                        // Preamble card
                        Rectangle {
                            id: preBox
                            visible: browseRow.rk === "preamble"
                            width: parent.width
                            height: preCol.implicitHeight + Style.space(18)
                            color: browseRow.selected
                                ? Style.selectionFillFor(root.textColor, root.accentColor)
                                : Style.normalFill
                            border.width: 1
                            border.color: browseRow.selected ? root.accentColor : Style.normalBorderColor

                            Column {
                                id: preCol
                                x: Style.space(14)
                                y: Style.space(9)
                                width: parent.width - Style.space(28)
                                spacing: Style.space(4)

                                Text {
                                    width: parent.width
                                    textFormat: Text.PlainText
                                    text: "PREAMBLE"
                                    color: root.accentColor
                                    font.family: root.fontFamily
                                    font.pixelSize: root.fontHeading
                                    font.bold: true
                                }

                                Text {
                                    width: parent.width
                                    textFormat: Text.PlainText
                                    elide: Text.ElideRight
                                    text: (root.ready && root.store.index.byId["preamble"])
                                        ? root.store.index.byId["preamble"].text.slice(0, 140) : ""
                                    color: root.bodyText
                                    font.family: root.fontFamily
                                    font.pixelSize: root.fontNote
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.directoryIndex = browseRow.index
                                    root.directoryScrollY = articlesListView.contentY
                                    if (root.store.index.byId["preamble"])
                                        root.openItem(root.store.index.byId["preamble"], "", "", true)
                                }
                            }
                        }

                        // Part directory row (verbatim heading + data-driven metadata + › chevron)
                        Rectangle {
                            id: partBox
                            visible: browseRow.rk === "part"
                            width: parent.width
                            height: partRowContent.implicitHeight + Style.space(18)
                            color: browseRow.selected
                                ? Style.selectionFillFor(root.textColor, root.accentColor)
                                : "transparent"

                            Row {
                                id: partRowContent
                                x: Style.space(10)
                                y: Style.space(9)
                                width: parent.width - Style.space(20)
                                spacing: Style.space(10)

                                Column {
                                    width: parent.width - Style.space(26)
                                    spacing: Style.space(3)

                                    Text {
                                        width: parent.width
                                        textFormat: Text.PlainText
                                        wrapMode: Text.WordWrap
                                        text: "Part " + (browseRow.modelData.part ? browseRow.modelData.part.number : "")
                                            + " \u2014 " + (browseRow.modelData.part ? browseRow.modelData.part.heading : "")
                                        color: browseRow.selected ? root.accentColor : root.textColor
                                        font.family: root.fontFamily
                                        font.pixelSize: root.fontHeading
                                        font.bold: true
                                    }

                                    Text {
                                        width: parent.width
                                        textFormat: Text.PlainText
                                        wrapMode: Text.WordWrap
                                        text: browseRow.modelData.subtitle || ""
                                        color: root.secondaryText
                                        font.family: root.fontFamily
                                        font.pixelSize: root.fontNote
                                    }
                                }

                                Text {
                                    width: Style.space(16)
                                    anchors.verticalCenter: parent.verticalCenter
                                    horizontalAlignment: Text.AlignRight
                                    textFormat: Text.PlainText
                                    text: "\u203a"
                                    color: browseRow.selected ? root.accentColor : root.secondaryText
                                    font.family: root.fontFamily
                                    font.pixelSize: root.fontHeading
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.directoryIndex = browseRow.index
                                    if (browseRow.modelData.part)
                                        root.openPartPage(browseRow.modelData.part.number, true, "", "", null)
                                }
                            }
                        }
                    }
                }

                // ---- Tab 1 Level 2: Dedicated Part Page
                Item {
                    id: partPage
                    objectName: "partPage"
                    anchors.fill: parent
                    visible: root.ready && root.inPartPage

                    Column {
                        id: partTop
                        width: parent.width
                        spacing: Style.space(8)

                        // Sticky top navigation bar: Back, Prev Part, Next Part, clickable breadcrumb
                        Flow {
                            width: parent.width
                            spacing: Style.space(8)

                            Button {
                                id: partBackBtn
                                objectName: "partBackBtn"
                                text: "\u2039 Back"
                                bordered: true
                                foreground: root.textColor
                                fontFamily: root.fontFamily
                                fontSize: root.fontControl
                                onClicked: root.goBack()
                            }

                            Button {
                                id: partPrevBtn
                                objectName: "partPrevBtn"
                                visible: !!(root.activePartNeighbors().prev)
                                text: "\u2039 Prev Part"
                                bordered: true
                                foreground: root.textColor
                                fontFamily: root.fontFamily
                                fontSize: root.fontControl
                                onClicked: root.stepPart(-1)
                            }

                            Button {
                                id: partNextBtn
                                objectName: "partNextBtn"
                                visible: !!(root.activePartNeighbors().next)
                                text: "Next Part \u203a"
                                bordered: true
                                foreground: root.textColor
                                fontFamily: root.fontFamily
                                fontSize: root.fontControl
                                onClicked: root.stepPart(1)
                            }

                            Row {
                                spacing: Style.space(6)
                                height: partBackBtn.implicitHeight

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    textFormat: Text.PlainText
                                    text: "Articles"
                                    color: root.accentColor
                                    font.family: root.fontFamily
                                    font.pixelSize: root.fontNote
                                    font.underline: partCrumbArea.containsMouse
                                    MouseArea {
                                        id: partCrumbArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.goBack()
                                    }
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    textFormat: Text.PlainText
                                    text: "\u203a Part " + root.activePartNumber
                                        + (root.activePartObj() ? (" \u2014 " + root.activePartObj().heading) : "")
                                    color: root.secondaryText
                                    font.family: root.fontFamily
                                    font.pixelSize: root.fontNote
                                }
                            }
                        }

                        // Part title (24 px bold accent) & metadata subtitle
                        Column {
                            width: parent.width
                            spacing: Style.space(3)

                            Text {
                                objectName: "partPageTitle"
                                width: parent.width
                                textFormat: Text.PlainText
                                wrapMode: Text.WordWrap
                                text: root.activePartObj()
                                    ? ("Part " + root.activePartObj().number + " \u2014 " + root.activePartObj().heading)
                                    : ""
                                color: root.accentColor
                                font.family: root.fontFamily
                                font.pixelSize: root.fontPageTitle
                                font.bold: true
                                lineHeight: 1.2
                            }

                            Text {
                                objectName: "partPageSubtitle"
                                width: parent.width
                                textFormat: Text.PlainText
                                text: root.partPageSubtitle(root.activePartObj())
                                color: root.secondaryText
                                font.family: root.fontFamily
                                font.pixelSize: root.fontBody
                            }
                        }

                        // Chapter / Sub-heading jump bar (Parts III, V, VI, XI, XII, XIV, XVII)
                        Flow {
                            id: partJumpBar
                            objectName: "partJumpBar"
                            width: parent.width
                            spacing: Style.space(6)
                            visible: root.partJumpChips.length > 0

                            Repeater {
                                model: root.partJumpChips
                                delegate: Button {
                                    id: secChip
                                    required property var modelData
                                    readonly property bool active: root.activeSectionId === secChip.modelData.id
                                    text: secChip.modelData.label
                                    bordered: true
                                    foreground: secChip.active ? root.accentColor : root.textColor
                                    fontFamily: root.fontFamily
                                    fontSize: root.fontNote
                                    onClicked: root.jumpToPartSection(secChip.modelData.id)
                                }
                            }
                        }
                    }

                    ListView {
                        id: partArticlesView
                        objectName: "partArticlesView"
                        anchors.top: partTop.bottom
                        anchors.topMargin: Style.space(10)
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        spacing: Style.space(4)
                        model: root.partPageModel
                        keyNavigationEnabled: false
                        highlightFollowsCurrentItem: false
                        onContentYChanged: root.syncActiveSectionFromScroll()

                        delegate: Item {
                            id: pRow
                            required property var modelData
                            required property int index
                            width: partArticlesView.width
                            readonly property string rk: pRow.modelData.rowKind
                            readonly property bool selected: root.partPageIndex === pRow.index && pRow.modelData.selectable

                            height: rk === "chapter" ? chWrap.height
                                : rk === "subheading" ? subTxt.implicitHeight + Style.space(14)
                                : artRowBox.height

                            // Chapter divider (verbatim official heading, non-selectable, thin separator line above)
                            Item {
                                id: chWrap
                                visible: pRow.rk === "chapter"
                                width: parent.width
                                height: chTxt.implicitHeight + Style.space(26)

                                Rectangle {
                                    visible: pRow.index > 0
                                    x: Style.space(6)
                                    y: Style.space(8)
                                    width: parent.width - Style.space(12)
                                    height: 1
                                    color: Qt.rgba(root.textColor.r, root.textColor.g, root.textColor.b, 0.14)
                                }

                                Text {
                                    id: chTxt
                                    x: Style.space(6)
                                    y: Style.space(18)
                                    width: parent.width - Style.space(12)
                                    textFormat: Text.PlainText
                                    wrapMode: Text.WordWrap
                                    text: pRow.modelData.text || ""
                                    color: root.textColor
                                    font.family: root.fontFamily
                                    font.pixelSize: root.fontHeading
                                    font.bold: true
                                }
                            }

                            // Sub-heading divider (verbatim official heading, non-selectable, zero italics)
                            Text {
                                id: subTxt
                                visible: pRow.rk === "subheading"
                                x: Style.space(10)
                                y: Style.space(8)
                                width: parent.width - Style.space(20)
                                textFormat: Text.PlainText
                                wrapMode: Text.WordWrap
                                text: pRow.modelData.text || ""
                                color: root.secondaryText
                                font.family: root.fontFamily
                                font.pixelSize: root.fontHeading
                                font.bold: true
                            }

                            // Article row
                            Rectangle {
                                id: artRowBox
                                visible: pRow.rk === "article"
                                width: parent.width
                                height: artRowInner.implicitHeight + Style.space(20)
                                color: pRow.selected
                                    ? Style.selectionFillFor(root.textColor, root.accentColor)
                                    : "transparent"

                                Row {
                                    id: artRowInner
                                    x: Style.space(14)
                                    y: Style.space(10)
                                    width: parent.width - Style.space(24)
                                    spacing: Style.space(10)

                                    Text {
                                        width: parent.width - Style.space(26)
                                        textFormat: Text.PlainText
                                        wrapMode: Text.WordWrap
                                        text: pRow.modelData.item
                                            ? (pRow.modelData.item.number + ". " + pRow.modelData.item.heading) : ""
                                        color: pRow.selected ? root.accentColor : root.bodyText
                                        font.family: root.fontFamily
                                        font.pixelSize: root.fontBody
                                    }

                                    Text {
                                        width: Style.space(16)
                                        anchors.verticalCenter: parent.verticalCenter
                                        horizontalAlignment: Text.AlignRight
                                        textFormat: Text.PlainText
                                        text: "\u203a"
                                        color: pRow.selected ? root.accentColor : root.secondaryText
                                        font.family: root.fontFamily
                                        font.pixelSize: root.fontBody
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.partPageIndex = pRow.index
                                        root.openItem(pRow.modelData.item, "", "", true)
                                    }
                                }
                            }
                        }
                    }
                }

                // ---- Tab 2: Schedules
                ListView {
                    id: schedulesView
                    objectName: "schedulesView"
                    anchors.fill: parent
                    visible: root.ready && !root.inDetail && !root.searching && root.tab === "schedules"
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    spacing: Style.space(6)
                    model: root.ready ? root.itemsOfKind("schedule") : []
                    keyNavigationEnabled: false
                    highlightFollowsCurrentItem: false

                    delegate: Item {
                        id: schRow
                        required property var modelData
                        required property int index
                        width: schedulesView.width
                        height: schCol.implicitHeight + Style.space(14)
                        readonly property bool selected: root.browseIndex === schRow.index

                        Rectangle {
                            anchors.fill: parent
                            color: schRow.selected ? Style.selectionFillFor(root.textColor, root.accentColor) : "transparent"
                        }

                        Column {
                            id: schCol
                            x: Style.space(10)
                            y: Style.space(7)
                            width: parent.width - Style.space(20)
                            spacing: Style.space(2)

                            Text {
                                width: parent.width
                                textFormat: Text.PlainText
                                wrapMode: Text.WordWrap
                                text: schRow.modelData.heading
                                color: schRow.selected ? root.accentColor : root.textColor
                                font.family: root.fontFamily
                                font.pixelSize: root.fontHeading
                                font.bold: true
                            }
                            QuietLabel {
                                visible: !!schRow.modelData.partHeading
                                text: schRow.modelData.partHeading || ""
                                font.pixelSize: root.fontNote
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.browseIndex = schRow.index
                                root.openItem(schRow.modelData, "", "", true)
                            }
                        }
                    }
                }

                // ---- Tab 3: Appendices
                ListView {
                    id: appendicesView
                    objectName: "appendicesView"
                    anchors.fill: parent
                    visible: root.ready && !root.inDetail && !root.searching && root.tab === "appendices"
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    spacing: Style.space(8)
                    model: root.ready ? root.itemsOfKind("appendix") : []
                    keyNavigationEnabled: false
                    highlightFollowsCurrentItem: false

                    delegate: Item {
                        id: appRow
                        required property var modelData
                        required property int index
                        width: appendicesView.width
                        height: appCol.implicitHeight + Style.space(14)
                        readonly property bool selected: root.browseIndex === appRow.index

                        Rectangle {
                            anchors.fill: parent
                            color: appRow.selected ? Style.selectionFillFor(root.textColor, root.accentColor) : "transparent"
                        }

                        Column {
                            id: appCol
                            x: Style.space(10)
                            y: Style.space(7)
                            width: parent.width - Style.space(20)
                            spacing: Style.space(2)

                            Text {
                                width: parent.width
                                textFormat: Text.PlainText
                                wrapMode: Text.WordWrap
                                text: appRow.modelData.heading
                                color: appRow.selected ? root.accentColor : root.textColor
                                font.family: root.fontFamily
                                font.pixelSize: root.fontHeading
                                font.bold: true
                            }
                            QuietLabel {
                                visible: !!appRow.modelData.partHeading
                                text: appRow.modelData.partHeading || ""
                                font.pixelSize: root.fontNote
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.browseIndex = appRow.index
                                root.openItem(appRow.modelData, "", "", true)
                            }
                        }
                    }
                }

                // ---- Tab 4: Glossary
                ListView {
                    id: glossaryView
                    objectName: "glossaryView"
                    anchors.fill: parent
                    visible: root.ready && !root.inDetail && !root.searching && root.tab === "glossary"
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    spacing: Style.space(6)
                    model: root.ready ? root.itemsOfKind("glossary") : []
                    keyNavigationEnabled: false
                    highlightFollowsCurrentItem: false

                    delegate: Item {
                        id: glRow
                        required property var modelData
                        required property int index
                        width: glossaryView.width
                        height: glCol.implicitHeight + Style.space(14)
                        readonly property bool selected: root.browseIndex === glRow.index

                        Rectangle {
                            anchors.fill: parent
                            color: glRow.selected ? Style.selectionFillFor(root.textColor, root.accentColor) : "transparent"
                        }

                        Column {
                            id: glCol
                            x: Style.space(10)
                            y: Style.space(7)
                            width: parent.width - Style.space(20)
                            spacing: Style.space(3)

                            Row {
                                width: parent.width
                                spacing: Style.space(10)
                                Text {
                                    textFormat: Text.PlainText
                                    text: glRow.modelData.heading
                                    color: root.accentColor
                                    font.family: root.fontFamily
                                    font.pixelSize: root.fontHeading
                                    font.bold: true
                                }
                                Text {
                                    textFormat: Text.PlainText
                                    text: glRow.modelData.partHeading || ""
                                    color: root.secondaryText
                                    font.family: root.fontFamily
                                    font.pixelSize: root.fontNote
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }
                            Text {
                                width: parent.width
                                textFormat: Text.PlainText
                                wrapMode: Text.NoWrap
                                elide: Text.ElideRight
                                text: glRow.modelData.text || ""
                                color: root.bodyText
                                font.family: root.fontFamily
                                font.pixelSize: root.fontNote
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.browseIndex = glRow.index
                                root.openItem(glRow.modelData, "", "", true)
                            }
                        }
                    }
                }

                // ---- Tab 5 Level 1: Amendments Directory (3 sections, 181 Act rows, no inline expansion)
                Item {
                    id: amendmentsPage
                    objectName: "amendmentsPage"
                    anchors.fill: parent
                    visible: root.ready && root.inAmendDirectory

                    Column {
                        id: amendTop
                        width: parent.width
                        spacing: Style.space(8)

                        TextField {
                            id: amendFilterField
                            objectName: "amendFilterField"
                            width: parent.width
                            placeholderText: "Filter amendments by Act (42nd), year, Article (21A), or words\u2026"
                            foreground: root.textColor
                            font.family: root.fontFamily
                            font.pixelSize: root.fontControl
                            text: root.amendFilter
                            onTextChanged: {
                                if (root.amendFilter !== text) root.amendFilter = text
                            }
                            Keys.onPressed: function(event) {
                                if (root.handleCtrlTab(event)) return
                                if (event.key === Qt.Key_Escape) {
                                    if (text.length > 0) { text = ""; root.amendFilter = "" }
                                    else root.clearOrClose()
                                    event.accepted = true
                                } else if (event.key === Qt.Key_Down || event.key === Qt.Key_Up) {
                                    root.moveBrowse(event.key === Qt.Key_Down ? 1 : -1)
                                    event.accepted = true
                                }
                            }
                        }

                        QuietLabel {
                            visible: root.amendmentsFailed || (!!root.amendmentsData && root.amendmentsModel.length === 0)
                            color: root.amendmentsFailed ? root.warnColor : root.secondaryText
                            text: root.amendmentsFailed
                                ? "The Amendments data shard (data/amendments.js) is missing or malformed."
                                : "No amendments match \u201c" + root.amendFilter.trim() + "\u201d."
                        }
                    }

                    ListView {
                        id: amendmentsView
                        objectName: "amendmentsView"
                        anchors.top: amendTop.bottom
                        anchors.topMargin: Style.space(8)
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        spacing: Style.space(4)
                        model: root.amendmentsModel
                        keyNavigationEnabled: false
                        highlightFollowsCurrentItem: false

                        delegate: Item {
                            id: amRow
                            required property var modelData
                            required property int index
                            width: amendmentsView.width
                            readonly property string rk: amRow.modelData.rowKind
                            readonly property bool selected: root.amendDirIndex === amRow.index && amRow.modelData.selectable

                            height: rk === "section" ? amSecTxt.implicitHeight + Style.space(18)
                                : rk === "group" ? amGrpBox.height
                                : rk === "act_divider" ? amDivBox.height
                                : amNoteBox.height

                            // Section header (non-selectable)
                            Text {
                                id: amSecTxt
                                visible: amRow.rk === "section"
                                x: Style.space(6)
                                y: Style.space(10)
                                width: parent.width - Style.space(12)
                                textFormat: Text.PlainText
                                wrapMode: Text.WordWrap
                                text: amRow.modelData.text || ""
                                color: root.secondaryText
                                font.family: root.fontFamily
                                font.pixelSize: root.fontNote
                                font.bold: true
                            }

                            // Act row (verbatim Act name + note-count badge + › chevron, no triangles)
                            Rectangle {
                                id: amGrpBox
                                visible: amRow.rk === "group"
                                width: parent.width
                                height: amGrpRow.implicitHeight + Style.space(16)
                                color: amRow.selected
                                    ? Style.selectionFillFor(root.textColor, root.accentColor)
                                    : "transparent"

                                Row {
                                    id: amGrpRow
                                    x: Style.space(8)
                                    y: Style.space(8)
                                    width: parent.width - Style.space(16)
                                    spacing: Style.space(10)

                                    Text {
                                        width: parent.width - Style.space(126)
                                        textFormat: Text.PlainText
                                        wrapMode: Text.WordWrap
                                        text: amRow.modelData.group ? (amRow.modelData.group.name || "") : ""
                                        color: amRow.selected ? root.accentColor : root.textColor
                                        font.family: root.fontFamily
                                        font.pixelSize: root.fontHeading
                                        font.bold: true
                                    }

                                    Text {
                                        width: Style.space(90)
                                        anchors.verticalCenter: parent.verticalCenter
                                        horizontalAlignment: Text.AlignRight
                                        textFormat: Text.PlainText
                                        text: amRow.modelData.noteCount
                                            + (amRow.modelData.noteCount === 1 ? " note" : " notes")
                                        color: root.secondaryText
                                        font.family: root.fontFamily
                                        font.pixelSize: root.fontNote
                                    }

                                    Text {
                                        width: Style.space(16)
                                        anchors.verticalCenter: parent.verticalCenter
                                        horizontalAlignment: Text.AlignRight
                                        textFormat: Text.PlainText
                                        text: "\u203a"
                                        color: amRow.selected ? root.accentColor : root.secondaryText
                                        font.family: root.fontFamily
                                        font.pixelSize: root.fontHeading
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.amendDirIndex = amRow.index
                                        root.openAmendActPage(amRow.modelData.groupId, true, 0, 0)
                                    }
                                }
                            }

                            // Non-selectable Act divider inside filtered MATCHING NOTES (clickable to open Act Page)
                            Rectangle {
                                id: amDivBox
                                visible: amRow.rk === "act_divider"
                                width: parent.width
                                height: amDivTxt.implicitHeight + Style.space(14)
                                color: "transparent"

                                Text {
                                    id: amDivTxt
                                    x: Style.space(10)
                                    y: Style.space(8)
                                    width: parent.width - Style.space(20)
                                    textFormat: Text.PlainText
                                    wrapMode: Text.WordWrap
                                    text: amRow.modelData.text || ""
                                    color: root.secondaryText
                                    font.family: root.fontFamily
                                    font.pixelSize: root.fontNote
                                    font.bold: true
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (amRow.modelData.groupId)
                                            root.openAmendActPage(amRow.modelData.groupId, true, 0, 0)
                                    }
                                }
                            }

                            // Matching note row (inside filtered MATCHING NOTES)
                            Rectangle {
                                id: amNoteBox
                                visible: amRow.rk === "note"
                                width: parent.width
                                height: amNoteRow.implicitHeight + Style.space(14)
                                color: amRow.selected
                                    ? Style.selectionFillFor(root.textColor, root.accentColor)
                                    : "transparent"

                                Row {
                                    id: amNoteRow
                                    x: Style.space(18)
                                    y: Style.space(7)
                                    width: parent.width - Style.space(26)
                                    spacing: Style.space(12)

                                    Text {
                                        width: Style.space(180)
                                        textFormat: Text.PlainText
                                        wrapMode: Text.WordWrap
                                        text: (amRow.modelData.note && amRow.modelData.note.targetLabels)
                                            ? amRow.modelData.note.targetLabels.join(", ") : ""
                                        color: root.amendmentTargetShipped(amRow.modelData.note ? amRow.modelData.note.primaryTarget : "")
                                            ? root.accentColor : root.secondaryText
                                        font.family: root.fontFamily
                                        font.pixelSize: root.fontBody
                                        font.bold: true
                                    }

                                    Text {
                                        width: parent.width - Style.space(220)
                                        textFormat: Text.PlainText
                                        wrapMode: Text.WordWrap
                                        text: amRow.modelData.note ? (amRow.modelData.note.text || "") : ""
                                        color: root.bodyText
                                        font.family: root.fontFamily
                                        font.pixelSize: root.fontBody
                                        lineHeight: 1.45
                                    }

                                    Text {
                                        width: Style.space(20)
                                        horizontalAlignment: Text.AlignRight
                                        textFormat: Text.PlainText
                                        text: "\u2192"
                                        visible: root.amendmentTargetShipped(amRow.modelData.note ? amRow.modelData.note.primaryTarget : "")
                                        color: amRow.selected ? root.accentColor : root.secondaryText
                                        font.family: root.fontFamily
                                        font.pixelSize: root.fontBody
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: root.amendmentTargetShipped(amRow.modelData.note ? amRow.modelData.note.primaryTarget : "")
                                        ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onClicked: {
                                        root.amendDirIndex = amRow.index
                                        if (amRow.modelData.note && amRow.modelData.note.primaryTarget)
                                            root.openAmendmentTarget(amRow.modelData.note.primaryTarget)
                                    }
                                }
                            }
                        }
                    }
                }

                // ---- Tab 5 Level 2: Dedicated Amendment Act Page & Provision-Filtered View
                Item {
                    id: amendmentsDetailPage
                    objectName: "amendmentsDetailPage"
                    anchors.fill: parent
                    visible: root.ready && (root.inAmendActPage || root.inAmendProvisionView)

                    Column {
                        id: amendDetailTop
                        width: parent.width
                        spacing: Style.space(8)

                        // Sticky top bar: Back, Prev Act, Next Act, breadcrumb
                        Flow {
                            width: parent.width
                            spacing: Style.space(8)

                            Button {
                                id: amendBackBtn
                                objectName: "amendBackBtn"
                                text: "\u2039 Back"
                                bordered: true
                                foreground: root.textColor
                                fontFamily: root.fontFamily
                                fontSize: root.fontControl
                                onClicked: root.goBack()
                            }

                            Button {
                                id: amendPrevBtn
                                objectName: "amendPrevBtn"
                                visible: root.inAmendActPage && !!(root.amendActNeighbors().prev)
                                text: "\u2039 Prev Act"
                                bordered: true
                                foreground: root.textColor
                                fontFamily: root.fontFamily
                                fontSize: root.fontControl
                                onClicked: root.stepAmendGroup(-1)
                            }

                            Button {
                                id: amendNextBtn
                                objectName: "amendNextBtn"
                                visible: root.inAmendActPage && !!(root.amendActNeighbors().next)
                                text: "Next Act \u203a"
                                bordered: true
                                foreground: root.textColor
                                fontFamily: root.fontFamily
                                fontSize: root.fontControl
                                onClicked: root.stepAmendGroup(1)
                            }

                            Row {
                                spacing: Style.space(6)
                                height: amendBackBtn.implicitHeight

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    textFormat: Text.PlainText
                                    text: root.inAmendActPage ? "Amendments"
                                        : ((root.amendmentsData && root.amendmentsData.provisions && root.amendmentsData.provisions[root.amendProvisionFilter])
                                            ? root.amendmentsData.provisions[root.amendProvisionFilter]
                                            : root.amendProvisionFilter)
                                    color: root.accentColor
                                    font.family: root.fontFamily
                                    font.pixelSize: root.fontNote
                                    font.underline: amendCrumbArea.containsMouse
                                    MouseArea {
                                        id: amendCrumbArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.goBack()
                                    }
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    textFormat: Text.PlainText
                                    text: root.inAmendActPage
                                        ? ("\u203a " + (root.activeAmendGroupObj() ? (root.activeAmendGroupObj().name || "") : ""))
                                        : "\u203a Amendment history"
                                    color: root.secondaryText
                                    font.family: root.fontFamily
                                    font.pixelSize: root.fontNote
                                }
                            }
                        }

                        // Act or Provision Title (24 px bold accent) + note count subtitle
                        Column {
                            width: parent.width
                            spacing: Style.space(3)

                            Text {
                                objectName: "amendPageTitle"
                                width: parent.width
                                textFormat: Text.PlainText
                                wrapMode: Text.WordWrap
                                text: root.inAmendActPage
                                    ? (root.activeAmendGroupObj() ? (root.activeAmendGroupObj().name || "") : "")
                                    : ("Amendments affecting " + ((root.amendmentsData && root.amendmentsData.provisions && root.amendmentsData.provisions[root.amendProvisionFilter])
                                        ? root.amendmentsData.provisions[root.amendProvisionFilter]
                                        : root.amendProvisionFilter))
                                color: root.accentColor
                                font.family: root.fontFamily
                                font.pixelSize: root.fontPageTitle
                                font.bold: true
                                lineHeight: 1.2
                            }

                            Text {
                                objectName: "amendPageSubtitle"
                                width: parent.width
                                textFormat: Text.PlainText
                                text: {
                                    var c = root.activeAmendNoteCount()
                                    return c + (c === 1 ? " note" : " notes")
                                }
                                color: root.secondaryText
                                font.family: root.fontFamily
                                font.pixelSize: root.fontBody
                            }
                        }

                        // Provision-view filter + clear chip (§8.4)
                        Row {
                            width: parent.width
                            spacing: Style.space(8)
                            visible: root.inAmendProvisionView

                            TextField {
                                id: amendProvFilterField
                                objectName: "amendProvFilterField"
                                width: parent.width - clearProvBtn.implicitWidth - Style.space(8)
                                placeholderText: "Filter within these notes\u2026"
                                foreground: root.textColor
                                font.family: root.fontFamily
                                font.pixelSize: root.fontControl
                                text: root.amendFilter
                                onTextChanged: {
                                    if (root.amendFilter !== text) root.amendFilter = text
                                }
                                Keys.onPressed: function(event) {
                                    if (root.handleCtrlTab(event)) return
                                    if (event.key === Qt.Key_Escape) {
                                        if (text.length > 0) { text = ""; root.amendFilter = "" }
                                        else root.goBack()
                                        event.accepted = true
                                    } else if (event.key === Qt.Key_Down || event.key === Qt.Key_Up) {
                                        root.moveBrowse(event.key === Qt.Key_Down ? 1 : -1)
                                        event.accepted = true
                                    }
                                }
                            }

                            Button {
                                id: clearProvBtn
                                objectName: "clearProvBtn"
                                text: ((root.amendmentsData && root.amendmentsData.provisions && root.amendmentsData.provisions[root.amendProvisionFilter])
                                    ? root.amendmentsData.provisions[root.amendProvisionFilter]
                                    : root.amendProvisionFilter) + "  \u00d7"
                                bordered: true
                                foreground: root.accentColor
                                fontFamily: root.fontFamily
                                fontSize: root.fontNote
                                onClicked: {
                                    root.amendProvisionFilter = ""
                                    root.amendFilter = ""
                                    root.rebuildAmendmentsModel()
                                }
                            }
                        }
                    }

                    ListView {
                        id: amendPageView
                        objectName: "amendPageView"
                        anchors.top: amendDetailTop.bottom
                        anchors.topMargin: Style.space(10)
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        spacing: Style.space(6)
                        model: root.amendPageModel
                        keyNavigationEnabled: false
                        highlightFollowsCurrentItem: false

                        delegate: Item {
                            id: apRow
                            required property var modelData
                            required property int index
                            width: amendPageView.width
                            readonly property string rk: apRow.modelData.rowKind
                            readonly property bool selected: root.amendPageIndex === apRow.index && apRow.modelData.selectable

                            height: rk === "act_divider" ? apDivBox.height : apNoteBox.height

                            // Act divider (Provision view) — clickable to open that Act Page
                            Rectangle {
                                id: apDivBox
                                visible: apRow.rk === "act_divider"
                                width: parent.width
                                height: apDivTxt.implicitHeight + Style.space(14)
                                color: "transparent"

                                Text {
                                    id: apDivTxt
                                    x: Style.space(6)
                                    y: Style.space(8)
                                    width: parent.width - Style.space(12)
                                    textFormat: Text.PlainText
                                    wrapMode: Text.WordWrap
                                    text: apRow.modelData.text || ""
                                    color: root.secondaryText
                                    font.family: root.fontFamily
                                    font.pixelSize: root.fontNote
                                    font.bold: true
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (apRow.modelData.groupId)
                                            root.openAmendActPage(apRow.modelData.groupId, true, 0, 0)
                                    }
                                }
                            }

                            // Verbatim amendment note row
                            Rectangle {
                                id: apNoteBox
                                visible: apRow.rk === "note"
                                width: parent.width
                                height: apNoteRow.implicitHeight + Style.space(14)
                                color: apRow.selected
                                    ? Style.selectionFillFor(root.textColor, root.accentColor)
                                    : "transparent"

                                Row {
                                    id: apNoteRow
                                    x: Style.space(10)
                                    y: Style.space(7)
                                    width: parent.width - Style.space(18)
                                    spacing: Style.space(12)

                                    Text {
                                        width: Style.space(180)
                                        textFormat: Text.PlainText
                                        wrapMode: Text.WordWrap
                                        text: (apRow.modelData.note && apRow.modelData.note.targetLabels)
                                            ? apRow.modelData.note.targetLabels.join(", ") : ""
                                        color: root.amendmentTargetShipped(apRow.modelData.note ? apRow.modelData.note.primaryTarget : "")
                                            ? root.accentColor : root.secondaryText
                                        font.family: root.fontFamily
                                        font.pixelSize: root.fontBody
                                        font.bold: true
                                    }

                                    Text {
                                        width: parent.width - Style.space(220)
                                        textFormat: Text.PlainText
                                        wrapMode: Text.WordWrap
                                        text: apRow.modelData.note ? (apRow.modelData.note.text || "") : ""
                                        color: root.bodyText
                                        font.family: root.fontFamily
                                        font.pixelSize: root.fontBody
                                        lineHeight: 1.45
                                    }

                                    Text {
                                        width: Style.space(20)
                                        horizontalAlignment: Text.AlignRight
                                        textFormat: Text.PlainText
                                        text: "\u2192"
                                        visible: root.amendmentTargetShipped(apRow.modelData.note ? apRow.modelData.note.primaryTarget : "")
                                        color: apRow.selected ? root.accentColor : root.secondaryText
                                        font.family: root.fontFamily
                                        font.pixelSize: root.fontBody
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: root.amendmentTargetShipped(apRow.modelData.note ? apRow.modelData.note.primaryTarget : "")
                                        ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onClicked: {
                                        root.amendPageIndex = apRow.index
                                        if (apRow.modelData.note && apRow.modelData.note.primaryTarget)
                                            root.openAmendmentTarget(apRow.modelData.note.primaryTarget)
                                    }
                                }
                            }
                        }
                    }
                }

                // ---- Reader / Detail View (Clean bare text, 18 px body, 1.45 lineHeight, zero italics, zero Notes drawer)
                Item {
                    id: detailPage
                    objectName: "detailPage"
                    anchors.fill: parent
                    visible: root.inDetail

                    Column {
                        id: detailTop
                        width: parent.width
                        spacing: Style.space(6)

                        // Clickable breadcrumb for Articles (§4.1)
                        Flow {
                            id: detailBreadcrumbFlow
                            objectName: "detailBreadcrumbFlow"
                            width: parent.width
                            spacing: Style.space(6)
                            visible: !!(root.detailItem && root.detailItem.kind === "article")

                            Repeater {
                                model: (root.ready && root.detailItem && root.detailItem.kind === "article")
                                    ? Nav.breadcrumbSegments(root.detailItem, root.store.index.outline) : []
                                delegate: Row {
                                    id: crumbItem
                                    required property var modelData
                                    required property int index
                                    spacing: Style.space(6)
                                    readonly property bool clickable: crumbItem.modelData.kind !== "article"

                                    Text {
                                        visible: crumbItem.index > 0
                                        textFormat: Text.PlainText
                                        text: "›"
                                        color: root.secondaryText
                                        font.family: root.fontFamily
                                        font.pixelSize: root.fontNote
                                    }

                                    Text {
                                        textFormat: Text.PlainText
                                        text: crumbItem.modelData.label || ""
                                        color: crumbItem.clickable ? root.accentColor : root.secondaryText
                                        font.family: root.fontFamily
                                        font.pixelSize: root.fontNote
                                        font.underline: crumbItem.clickable && crumbMouse.containsMouse

                                        MouseArea {
                                            id: crumbMouse
                                            anchors.fill: parent
                                            enabled: crumbItem.clickable
                                            hoverEnabled: true
                                            cursorShape: crumbItem.clickable ? Qt.PointingHandCursor : Qt.ArrowCursor
                                            onClicked: root.handleBreadcrumbClick(crumbItem.modelData)
                                        }
                                    }
                                }
                            }
                        }

                        // Plain breadcrumb for Preamble, Schedules, Appendices, Glossary
                        QuietLabel {
                            objectName: "detailBreadcrumb"
                            visible: !(root.detailItem && root.detailItem.kind === "article")
                            text: root.detailBreadcrumb()
                            font.pixelSize: root.fontNote
                        }

                        Row {
                            id: detailChrome
                            width: parent.width
                            spacing: Style.space(8)

                            Button {
                                text: "Back"
                                bordered: true
                                foreground: root.textColor
                                fontFamily: root.fontFamily
                                fontSize: root.fontControl
                                onClicked: root.goBack()
                            }

                            Button {
                                visible: !!(root.detailItem && root.detailItem.kind !== "glossary")
                                text: "Prev"
                                bordered: true
                                foreground: root.textColor
                                fontFamily: root.fontFamily
                                fontSize: root.fontControl
                                onClicked: root.stepProvision(-1)
                            }

                            Button {
                                visible: !!(root.detailItem && root.detailItem.kind !== "glossary")
                                text: "Next"
                                bordered: true
                                foreground: root.textColor
                                fontFamily: root.fontFamily
                                fontSize: root.fontControl
                                onClicked: root.stepProvision(1)
                            }

                            Button {
                                visible: !!(root.detailItem && root.detailItem.kind === "glossary" && root.detailShardEntry)
                                text: root.detailShardEntry && root.detailShardEntry.citation
                                    ? "Jump to " + root.detailShardEntry.citation : "Jump to Article"
                                bordered: true
                                foreground: root.accentColor
                                fontFamily: root.fontFamily
                                fontSize: root.fontControl
                                onClicked: root.jumpToGlossaryCitation()
                            }

                            Button {
                                text: root.copyFlash !== "" ? root.copyFlash : "Copy"
                                bordered: true
                                foreground: root.textColor
                                fontFamily: root.fontFamily
                                fontSize: root.fontControl
                                onClicked: root.copyDetail()
                            }
                        }

                        // Seventh Schedule list switcher
                        Row {
                            width: parent.width
                            spacing: Style.space(8)
                            visible: !!(root.detailShardEntry && root.detailShardEntry.lists && root.detailShardEntry.lists.length > 0)

                            Repeater {
                                model: (root.detailShardEntry && root.detailShardEntry.lists) ? root.detailShardEntry.lists : []
                                delegate: Button {
                                    id: listBtn
                                    required property var modelData
                                    text: listBtn.modelData.title || ("List " + listBtn.modelData.number)
                                    bordered: root.activeListNumber === listBtn.modelData.number
                                    foreground: root.activeListNumber === listBtn.modelData.number ? root.accentColor : root.textColor
                                    fontFamily: root.fontFamily
                                    fontSize: root.fontControl
                                    onClicked: {
                                        root.activeListNumber = listBtn.modelData.number
                                        detailFlick.contentY = 0
                                    }
                                }
                            }
                        }

                        // In-schedule filter box (Seventh & Ninth Schedules)
                        TextField {
                            id: schedFilterField
                            objectName: "schedFilterField"
                            width: parent.width
                            visible: !!(root.detailItem && root.detailItem.kind === "schedule"
                                && ((root.detailShardEntry && root.detailShardEntry.lists && root.detailShardEntry.lists.length > 0)
                                    || root.detailItem.number === "9"))
                            placeholderText: "Filter entries by number or words\u2026"
                            foreground: root.textColor
                            font.family: root.fontFamily
                            font.pixelSize: root.fontControl
                            text: root.scheduleFilter
                            onTextChanged: root.scheduleFilter = text
                            Keys.onPressed: function(event) {
                                if (event.key === Qt.Key_Escape) {
                                    if (text.length > 0) text = ""
                                    else keyCatcher.forceActiveFocus()
                                    event.accepted = true
                                }
                            }
                        }
                    }

                    Flickable {
                        id: detailFlick
                        objectName: "detailFlick"
                        anchors.top: detailTop.bottom
                        anchors.topMargin: root.gapBlock
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        contentWidth: width
                        contentHeight: detailColumn.implicitHeight + Style.space(28)
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds

                        Column {
                            id: detailColumn
                            objectName: "detailColumn"
                            width: detailFlick.width
                            spacing: root.gapPara

                            // Heading
                            Flow {
                                width: parent.width
                                spacing: Style.space(12)

                                Text {
                                    width: parent.width
                                    textFormat: Text.PlainText
                                    wrapMode: Text.WordWrap
                                    text: root.detailItem ? Search.itemDisplayTitle(root.detailItem) : ""
                                    color: root.accentColor
                                    font.family: root.fontFamily
                                    font.pixelSize: root.fontTitle
                                    font.bold: true
                                    lineHeight: 1.25
                                }

                            }

                            // Subtitle (Schedules / Appendices) with clickable cross-references
                            Text {
                                width: parent.width
                                visible: !!(root.detailShardEntry && root.detailShardEntry.subtitle)
                                textFormat: Text.StyledText
                                wrapMode: Text.WordWrap
                                color: root.secondaryText
                                linkColor: root.accentColor
                                font.family: root.fontFamily
                                font.pixelSize: root.fontControl
                                lineHeight: 1.35
                                text: root.detailShardEntry ? root.subtitleMarkup(root.detailShardEntry.subtitle || "") : ""
                                onLinkActivated: function(link) { root.handleReaderLink(link) }
                            }

                            // Glossary verbatim entry (regular muted scope, zero italics)
                            QuietLabel {
                                visible: !!(root.detailItem && root.detailItem.kind === "glossary" && root.detailShardEntry && root.detailShardEntry.scope)
                                text: root.detailShardEntry ? (root.detailShardEntry.scope || "") : ""
                            }

                            BodyText {
                                visible: !!(root.detailItem && root.detailItem.kind === "glossary" && root.detailShardEntry)
                                text: root.detailShardEntry ? (root.detailShardEntry.definition || "") : ""
                            }

                            QuietLabel {
                                visible: !!(root.detailItem && root.detailItem.kind === "glossary" && root.detailShardEntry && root.detailShardEntry.citation)
                                text: root.detailShardEntry ? ("Citation: " + (root.detailShardEntry.citation || "") + " (Press Enter to jump)") : ""
                            }

                            // Aligned Schedule table when structured
                            Column {
                                width: detailColumn.width
                                spacing: Style.space(6)
                                visible: root.scheduleTableRows().length > 0

                                Row {
                                    width: parent.width
                                    spacing: Style.space(12)
                                    visible: root.scheduleTableHeaders().length >= 2

                                    Text {
                                        width: root.detailItem && root.detailItem.number === "4"
                                            ? Math.round(parent.width * 0.78) : Math.round(parent.width * 0.26)
                                        textFormat: Text.PlainText
                                        text: root.scheduleTableHeaders()[0] || ""
                                        color: root.accentColor
                                        font.family: root.fontFamily
                                        font.pixelSize: root.fontControl
                                        font.bold: true
                                    }
                                    Text {
                                        width: root.detailItem && root.detailItem.number === "4"
                                            ? Math.round(parent.width * 0.18) : Math.round(parent.width * 0.70)
                                        horizontalAlignment: root.detailItem && root.detailItem.number === "4" ? Text.AlignRight : Text.AlignLeft
                                        textFormat: Text.PlainText
                                        text: root.scheduleTableHeaders()[1] || ""
                                        color: root.accentColor
                                        font.family: root.fontFamily
                                        font.pixelSize: root.fontControl
                                        font.bold: true
                                    }
                                }

                                Rectangle {
                                    width: parent.width
                                    height: 1
                                    visible: root.scheduleTableHeaders().length >= 2
                                    color: Style.normalBorderColor
                                }

                                Repeater {
                                    model: root.scheduleTableRows()
                                    delegate: Row {
                                        id: tblRow
                                        required property var modelData
                                        width: detailColumn.width
                                        spacing: Style.space(12)

                                        Text {
                                            width: root.detailItem && root.detailItem.number === "4"
                                                ? Math.round(parent.width * 0.78)
                                                : (root.detailItem && root.detailItem.number === "1" ? Math.round(parent.width * 0.26) : Style.space(54))
                                            textFormat: Text.StyledText
                                            wrapMode: Text.WordWrap
                                            linkColor: root.accentColor
                                            text: root.ready ? Search.linkifyBlock(tblRow.modelData.col1, root.store.index) : Search.escapeHtml(tblRow.modelData.col1)
                                            color: tblRow.modelData.header ? root.accentColor : root.textColor
                                            font.family: root.fontFamily
                                            font.pixelSize: root.fontReader
                                            font.bold: tblRow.modelData.header || (root.detailItem && (root.detailItem.number === "1" || root.detailItem.number === "8"))
                                            lineHeight: 1.4
                                            onLinkActivated: function(link) { root.handleReaderLink(link) }
                                        }

                                        Text {
                                            width: root.detailItem && root.detailItem.number === "4"
                                                ? Math.round(parent.width * 0.18)
                                                : (root.detailItem && root.detailItem.number === "1" ? Math.round(parent.width * 0.70) : (parent.width - Style.space(66)))
                                            horizontalAlignment: root.detailItem && root.detailItem.number === "4" ? Text.AlignRight : Text.AlignLeft
                                            textFormat: Text.StyledText
                                            wrapMode: Text.WordWrap
                                            linkColor: root.accentColor
                                            text: root.ready ? Search.linkifyBlock(tblRow.modelData.col2, root.store.index) : Search.escapeHtml(tblRow.modelData.col2)
                                            color: root.bodyText
                                            font.family: root.fontFamily
                                            font.pixelSize: root.fontReader
                                            lineHeight: 1.4
                                            onLinkActivated: function(link) { root.handleReaderLink(link) }
                                        }
                                    }
                                }
                            }

                            // Seventh Schedule active-List filter count line (§5.2)
                            QuietLabel {
                                objectName: "schListFilterCount"
                                visible: root.usesListEntries && root.scheduleFilter.trim() !== ""
                                font.pixelSize: root.fontNote
                                text: {
                                    var n = root.activeScheduleListEntries().length
                                    if (n === 0) return "No entries in List " + root.activeListNumber + " match “" + root.scheduleFilter.trim() + "”."
                                    return n + (n === 1 ? " matching entry in List " : " matching entries in List ") + root.activeListNumber
                                }
                            }

                            // Provision blocks (18 px, 1.45 lineHeight, ZERO italics; suppressed when Seventh Schedule list entries render)
                            Repeater {
                                id: blockRepeater
                                model: (root.scheduleTableRows().length > 0 || root.usesListEntries) ? [] : root.filteredScheduleBlocks()
                                delegate: Rectangle {
                                    id: blkWrap
                                    required property var modelData
                                    required property int index
                                    width: detailColumn.width
                                    readonly property var splitCols: root.blockSplitCols(blkWrap.modelData)
                                    readonly property bool hasCells: !!splitCols
                                    height: (hasCells ? blkCellsRow.implicitHeight : blkText.implicitHeight) + Style.space(8)
                                    color: root.detailTargetBlock === blkWrap.index
                                        ? Style.selectionFillFor(root.textColor, root.accentColor) : "transparent"

                                    Row {
                                        id: blkCellsRow
                                        visible: blkWrap.hasCells
                                        y: Style.space(4)
                                        width: parent.width
                                        spacing: Style.space(12)

                                        Text {
                                            width: (blkWrap.splitCols && blkWrap.splitCols.alignRight)
                                                ? Math.round(parent.width * 0.78) : Math.round(parent.width * 0.26)
                                            textFormat: Text.StyledText
                                            wrapMode: Text.WordWrap
                                            linkColor: root.accentColor
                                            text: blkWrap.hasCells && root.ready ? Search.linkifyBlock(blkWrap.splitCols.c1, root.store.index) : ""
                                            color: blkWrap.modelData.kind === "table_header" ? root.accentColor : root.textColor
                                            font.family: root.fontFamily
                                            font.pixelSize: root.fontReader
                                            font.bold: blkWrap.modelData.kind === "table_header" || !!(blkWrap.splitCols && blkWrap.splitCols.boldFirst)
                                            lineHeight: 1.4
                                            onLinkActivated: function(link) { root.handleReaderLink(link) }
                                        }
                                        Text {
                                            width: (blkWrap.splitCols && blkWrap.splitCols.alignRight)
                                                ? Math.round(parent.width * 0.18) : Math.round(parent.width * 0.70)
                                            horizontalAlignment: (blkWrap.splitCols && blkWrap.splitCols.alignRight) ? Text.AlignRight : Text.AlignLeft
                                            textFormat: Text.StyledText
                                            wrapMode: Text.WordWrap
                                            linkColor: root.accentColor
                                            text: blkWrap.hasCells && root.ready ? Search.linkifyBlock(blkWrap.splitCols.c2, root.store.index) : ""
                                            color: blkWrap.modelData.kind === "table_header" ? root.accentColor : root.bodyText
                                            font.family: root.fontFamily
                                            font.pixelSize: root.fontReader
                                            font.bold: blkWrap.modelData.kind === "table_header"
                                            lineHeight: 1.4
                                            onLinkActivated: function(link) { root.handleReaderLink(link) }
                                        }
                                    }


                                    // Clean bare-text provision block (regular weight, ZERO italics)
                                    Text {
                                        id: blkText
                                        visible: !blkWrap.hasCells
                                        x: root.blockIndent(blkWrap.modelData.kind)
                                        y: Style.space(4)
                                        width: parent.width - x
                                        textFormat: Text.StyledText
                                        wrapMode: Text.WordWrap
                                        linkColor: root.accentColor
                                        text: root.blockMarkup(blkWrap.modelData)
                                        color: root.bodyText
                                        font.family: root.fontFamily
                                        font.pixelSize: root.fontReader
                                        lineHeight: 1.45
                                        onLinkActivated: function(link) { root.handleReaderLink(link) }
                                    }
                                }
                            }

                            // Seventh Schedule List entries (single-render, no double entry numbers per §5.2)
                            Repeater {
                                id: listEntryRepeater
                                objectName: "listEntryRepeater"
                                model: root.activeScheduleListEntries()
                                delegate: Row {
                                    id: listEntryRow
                                    required property var modelData
                                    readonly property bool showNum: !!(listEntryRow.modelData.number && !Nav.labelInText(listEntryRow.modelData.number + ".", listEntryRow.modelData.text || ""))
                                    width: detailColumn.width
                                    spacing: listEntryRow.showNum ? Style.space(12) : 0

                                    Text {
                                        visible: listEntryRow.showNum
                                        width: listEntryRow.showNum ? Style.space(54) : 0
                                        textFormat: Text.PlainText
                                        text: listEntryRow.showNum ? (listEntryRow.modelData.number + ".") : ""
                                        color: root.accentColor
                                        font.family: root.fontFamily
                                        font.pixelSize: root.fontReader
                                        font.bold: true
                                        lineHeight: 1.4
                                    }

                                    Text {
                                        width: listEntryRow.showNum ? (parent.width - Style.space(66)) : parent.width
                                        textFormat: Text.StyledText
                                        wrapMode: Text.WordWrap
                                        linkColor: root.accentColor
                                        text: root.ready ? Search.linkifyBlock(listEntryRow.modelData.text || "", root.store.index) : Search.escapeHtml(listEntryRow.modelData.text || "")
                                        color: root.bodyText
                                        font.family: root.fontFamily
                                        font.pixelSize: root.fontReader
                                        lineHeight: 1.45
                                        onLinkActivated: function(link) { root.handleReaderLink(link) }
                                    }
                                }
                            }

                            // Missing shard warning
                            QuietLabel {
                                visible: !!(root.detailItem && !root.detailShardEntry)
                                color: root.warnColor
                                text: "This provision's text shard is missing or malformed in this install."
                            }

                            // Subtle Amendment history footer link (only when provision has entries in amendments.js)
                            Item {
                                width: detailColumn.width
                                height: amendLinkBtn.implicitHeight + Style.space(14)
                                visible: !!(root.detailItem && root.provisionAmendmentCount(root.detailItem.id) > 0)

                                Button {
                                    id: amendLinkBtn
                                    objectName: "amendLinkBtn"
                                    anchors.right: parent.right
                                    anchors.bottom: parent.bottom
                                    text: "Amendment history \u2192"
                                    bordered: false
                                    foreground: root.secondaryText
                                    fontFamily: root.fontFamily
                                    fontSize: root.fontNote
                                    onClicked: root.openProvisionAmendments(root.detailItem.id)
                                }
                            }
                        }
                    }
                }
            }

        }
    }
}
