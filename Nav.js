.pragma library

// Reading order, prev/next navigation, drill-down, and back-stack helpers for Constitution of India.
// Pure JavaScript with no QML types.

function buildReadingOrder(index) {
    if (!index || !index.items) return { list: [], posById: {} }
    var preambles = []
    var articles = []
    var schedules = []
    var appendices = []

    var items = index.items
    for (var i = 0; i < items.length; i++) {
        var it = items[i]
        if (it.kind === "preamble") preambles.push(it)
        else if (it.kind === "article") articles.push(it)
        else if (it.kind === "schedule") schedules.push(it)
        else if (it.kind === "appendix") appendices.push(it)
    }

    var list = preambles.concat(articles, schedules, appendices)
    var posById = {}
    for (var j = 0; j < list.length; j++) {
        posById[list[j].id] = j
    }
    return { list: list, posById: posById }
}

function neighbor(order, currentId, delta) {
    if (!order || !order.list || !currentId) return null
    var pos = order.posById[currentId]
    if (pos === undefined) return null
    var nextPos = pos + delta
    if (nextPos < 0 || nextPos >= order.list.length) return null
    return order.list[nextPos]
}

function partNeighbors(parts, partNumber) {
    if (!parts || !parts.length || !partNumber) return { prev: null, next: null }
    var target = String(partNumber)
    for (var i = 0; i < parts.length; i++) {
        if (String(parts[i].number) === target) {
            return {
                prev: i > 0 ? parts[i - 1] : null,
                next: i + 1 < parts.length ? parts[i + 1] : null
            }
        }
    }
    return { prev: null, next: null }
}

function partForArticle(index, articleId) {
    if (!index || !articleId) return ""
    var it = index.byId ? index.byId[String(articleId)] : null
    if (!it && index.articleByNum) it = index.articleByNum[String(articleId).toUpperCase()]
    return (it && it.part) ? String(it.part) : ""
}

function amendSectionKey(gType) {
    if (gType === "caa") return "caa"
    if (gType === "schedule_amendment_act") return "sched"
    return "other"
}

function amendGroupNeighbors(groups, groupId) {
    if (!groups || !groups.length || !groupId) return { prev: null, next: null }
    var target = String(groupId)
    var idx = -1
    var sec = ""
    for (var i = 0; i < groups.length; i++) {
        if (String(groups[i].id) === target) {
            idx = i
            sec = amendSectionKey(groups[i].type)
            break
        }
    }
    if (idx < 0) return { prev: null, next: null }
    var prev = null
    for (var p = idx - 1; p >= 0; p--) {
        if (amendSectionKey(groups[p].type) === sec) { prev = groups[p]; break }
    }
    var next = null
    for (var n = idx + 1; n < groups.length; n++) {
        if (amendSectionKey(groups[n].type) === sec) { next = groups[n]; break }
    }
    return { prev: prev, next: next }
}

function breadcrumbSegments(item, outline) {
    if (!item || item.kind !== "article") return []
    var segs = [
        { label: "Articles", kind: "articles", target: "" },
        { label: "Part " + item.part, kind: "part", target: String(item.part || "") }
    ]
    var pair = (outline && item.number) ? outline[item.number] : null
    if (pair && pair[0]) {
        segs.push({ label: String(pair[0]), kind: "chapter", target: String(pair[0]), part: String(item.part || "") })
    }
    if (pair && pair[1]) {
        segs.push({ label: String(pair[1]), kind: "subheading", target: String(pair[1]), part: String(item.part || "") })
    }
    segs.push({ label: "Article " + item.number, kind: "article", target: String(item.id || "") })
    return segs
}

function shortOutlineLabel(heading) {
    var s = String(heading || "").trim()
    if (!s) return ""
    var m = s.match(/^CHAPTER\s+([IVXLC]+)\.\s*[\u2014\u2013-]\s*(.+)$/i)
    if (m) return "Ch. " + m[1].toUpperCase() + " · " + m[2].trim()
    return s
}

function pushBack(stack, state) {
    var next = stack ? stack.slice() : []
    next.push(state)
    if (next.length > 32) next.shift()
    return next
}

function popBack(stack) {
    if (!stack || stack.length === 0) return { state: null, stack: [] }
    var next = stack.slice()
    var state = next.pop()
    return { state: state, stack: next }
}

// Match a clause string like "(1)", "(1)(a)", "(26B)" against blocks in an article.
function findClauseBlockIndex(blocks, clauseQuery) {
    if (!blocks || !blocks.length || !clauseQuery) return -1
    var q = String(clauseQuery).trim().toLowerCase()
    if (!q) return -1
    for (var i = 0; i < blocks.length; i++) {
        var lbl = String(blocks[i].label || "").trim().toLowerCase()
        if (lbl === q) return i
    }
    var parts = q.match(/\([^)]+\)/g)
    if (parts && parts.length > 1) {
        var firstIdx = -1
        for (var j = 0; j < blocks.length; j++) {
            var l1 = String(blocks[j].label || "").trim().toLowerCase()
            if (l1 === parts[0]) {
                firstIdx = j
                break
            }
        }
        if (firstIdx >= 0) {
            var target = parts[parts.length - 1]
            for (var k = firstIdx; k < blocks.length; k++) {
                var l2 = String(blocks[k].label || "").trim().toLowerCase()
                if (k > firstIdx && l2 === parts[0]) break
                if (l2 === target) return k
            }
            return firstIdx
        }
    }
    for (var m = 0; m < blocks.length; m++) {
        var txt = String(blocks[m].text || "").trim().toLowerCase()
        if (txt.indexOf(q) === 0) return m
    }
    return -1
}

function labelInText(label, text) {
    var core = String(label || "").trim().replace(/^\[|\]$/g, "")
    if (!core) return false
    var t = String(text || "").replace(/^[ \u00b9\u00b2\u00b3\u2070\u2074\u2075\u2076\u2077\u2078\u2079*\[]+/, "")
    if (t.indexOf(core) !== 0) return false
    var last = core.charAt(core.length - 1)
    var next = t.charAt(core.length)
    if (/[0-9A-Za-z]/.test(last) && /[0-9A-Za-z]/.test(next)) return false
    return true
}

function formatCopyText(entry, shardEntry, activeListNumber) {
    if (!entry) return ""
    var lines = []
    if (entry.kind === "preamble") {
        lines.push("THE CONSTITUTION OF INDIA — PREAMBLE")
    } else if (entry.kind === "article") {
        lines.push("Article " + entry.number + (entry.heading ? ". " + entry.heading : ""))
        if (entry.part) lines.push("Part " + entry.part + (entry.partHeading ? " — " + entry.partHeading : ""))
    } else if (entry.kind === "schedule") {
        lines.push(entry.heading)
        if (shardEntry && shardEntry.subtitle) lines.push(shardEntry.subtitle)
    } else if (entry.kind === "appendix") {
        lines.push(entry.heading)
        if (shardEntry && shardEntry.subtitle) lines.push(shardEntry.subtitle)
    } else if (entry.kind === "glossary") {
        lines.push(entry.heading)
        if (shardEntry && shardEntry.citation) lines.push(shardEntry.citation)
        if (shardEntry && shardEntry.scope) lines.push(shardEntry.scope)
        if (shardEntry && shardEntry.definition) lines.push(shardEntry.definition)
        return lines.join("\n\n")
    }

    var hasListEntries = !!(shardEntry && shardEntry.lists && shardEntry.lists.length && shardEntry.lists[0].entries && shardEntry.lists[0].entries.length)
    if (hasListEntries) {
        var lists = shardEntry.lists
        for (var l = 0; l < lists.length; l++) {
            var lst = lists[l]
            if (activeListNumber && lst.number !== activeListNumber) continue
            lines.push("")
            lines.push(lst.title || ("List " + lst.number))
            var entries = lst.entries || []
            for (var e = 0; e < entries.length; e++) {
                var en = entries[e]
                lines.push((en.number && !labelInText(en.number + ".", en.text) ? en.number + ". " : "") + (en.text || ""))
            }
        }
        return lines.join("\n")
    }

    if (shardEntry && shardEntry.blocks && shardEntry.blocks.length) {
        lines.push("")
        for (var i = 0; i < shardEntry.blocks.length; i++) {
            var b = shardEntry.blocks[i]
            var indent = b.kind === "subclause" ? "  " : (b.kind === "item" ? "    " : "")
            var prefix = b.label && !labelInText(b.label, b.text) ? b.label + " " : ""
            lines.push(indent + prefix + (b.text || ""))
        }
    }
    return lines.join("\n")
}
