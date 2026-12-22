.pragma library

// Offline search, smart-jump, outline-jump, and verbatim reader linkifier
// for the Constitution of India bar widget.
// Pure JavaScript with no QML types, so the same file runs in QML and under node.

var MAX_RESULTS = 50

var INDEX_FIELDS = [
    "id", "kind", "number", "heading", "part", "partHeading",
    "shard", "pos", "omitted", "foldedHeading", "foldedText", "text"
]

var SHARD_NAME = /^(text-(preamble|part-[A-Za-z0-9-]+|sch-[A-Za-z0-9-]+|app-[A-Za-z0-9-]+)|glossary)(-\d+)?$/
var INDEX_PART_NAME = /^index-\d+$/

var MARKS = /[\u0300-\u036f]/g
var HAS_NORMALIZE = typeof "".normalize === "function"
var NEEDS_FOLD = /[^a-z0-9 ]/

function fold(s) {
    if (s === undefined || s === null) return ""
    var t = String(s).toLowerCase()
    if (HAS_NORMALIZE) t = t.normalize("NFD").replace(MARKS, "")
    t = t.replace(/['\u2018\u2019"\u201c\u201d]/g, "")
    if (NEEDS_FOLD.test(t)) t = t.replace(/[^a-z0-9]+/g, " ")
    return t.replace(/^ +| +$/g, "")
}

// Roman numeral helpers (1..22, plus suffixes like IVA, IXA, IXB, XIVA)
var ROMAN_MAP = {
    "I": 1, "II": 2, "III": 3, "IV": 4, "V": 5, "VI": 6, "VII": 7, "VIII": 8,
    "IX": 9, "X": 10, "XI": 11, "XII": 12, "XIII": 13, "XIV": 14, "XV": 15,
    "XVI": 16, "XVII": 17, "XVIII": 18, "XIX": 19, "XX": 20, "XXI": 21, "XXII": 22
}

var ARABIC_TO_ROMAN = [
    "", "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X",
    "XI", "XII", "XIII", "XIV", "XV", "XVI", "XVII", "XVIII", "XIX", "XX", "XXI", "XXII"
]

var ORDINAL_TO_NUM = {
    "first": 1, "1st": 1, "one": 1,
    "second": 2, "2nd": 2, "two": 2,
    "third": 3, "3rd": 3, "three": 3,
    "fourth": 4, "4th": 4, "four": 4,
    "fifth": 5, "5th": 5, "five": 5,
    "sixth": 6, "6th": 6, "six": 6,
    "seventh": 7, "7th": 7, "seven": 7,
    "eighth": 8, "8th": 8, "eight": 8,
    "ninth": 9, "9th": 9, "nine": 9,
    "tenth": 10, "10th": 10, "ten": 10,
    "eleventh": 11, "11th": 11, "eleven": 11,
    "twelfth": 12, "12th": 12, "twelve": 12
}

function normalizePartNumber(raw) {
    if (!raw) return ""
    var s = String(raw).trim().toUpperCase().replace(/[^A-Z0-9]/g, "")
    if (!s) return ""
    var m = s.match(/^(\d+)([A-Z]*)$/)
    if (m) {
        var n = parseInt(m[1], 10)
        if (n >= 1 && n <= 22) return ARABIC_TO_ROMAN[n] + m[2]
        return ""
    }
    if (ROMAN_MAP[s]) return s
    var m2 = s.match(/^([IVX]+)([A-Z])$/)
    if (m2 && ROMAN_MAP[m2[1]]) return m2[1] + m2[2]
    return ""
}

function normalizeScheduleNumber(raw) {
    if (!raw) return 0
    var s = String(raw).trim().toLowerCase().replace(/[^a-z0-9]/g, "")
    if (!s) return 0
    if (ORDINAL_TO_NUM[s]) return ORDINAL_TO_NUM[s]
    var n = parseInt(s, 10)
    if (!isNaN(n) && String(n) === s && n >= 1 && n <= 12) return n
    var u = s.toUpperCase()
    if (ROMAN_MAP[u] && ROMAN_MAP[u] <= 12) return ROMAN_MAP[u]
    return 0
}

function normalizeAppendixNumber(raw) {
    if (!raw) return ""
    var s = String(raw).trim().toLowerCase().replace(/[^a-z0-9]/g, "")
    if (!s) return ""
    if (s === "1" || s === "i" || s === "first" || s === "1st") return "I"
    if (s === "2" || s === "ii" || s === "second" || s === "2nd") return "II"
    if (s === "3" || s === "iii" || s === "third" || s === "3rd") return "III"
    return ""
}

function normalizeListNumber(raw) {
    if (!raw) return ""
    var s = String(raw).trim().toLowerCase().replace(/[^a-z0-9]/g, "")
    if (s === "1" || s === "i" || s === "union") return "I"
    if (s === "2" || s === "ii" || s === "state") return "II"
    if (s === "3" || s === "iii" || s === "concurrent") return "III"
    return ""
}

// ---- Validation & shard import helpers

function validMetaData(data) {
    if (!data || data.schemaVersion !== 1 || data.kind !== "index-meta") return false
    if (!data.indexParts || !data.indexParts.length) return false
    for (var i = 0; i < data.indexParts.length; i++) {
        if (!INDEX_PART_NAME.test(String(data.indexParts[i]))) return false
    }
    if (!data.parts || !data.schedules || !data.appendices) return false
    return true
}

function validIndexData(data) {
    if (!data || data.schemaVersion !== 1 || data.kind !== "index") return false
    if (!data.rows || !data.rows.length) return false
    var f = data.fields
    if (!f || f.length !== INDEX_FIELDS.length) return false
    for (var i = 0; i < f.length; i++) if (f[i] !== INDEX_FIELDS[i]) return false
    return true
}

function indexImportSource(partNames) {
    var imports = ["import QtQuick"]
    var props = []
    for (var i = 0; i < partNames.length; i++) {
        var name = String(partNames[i])
        if (!INDEX_PART_NAME.test(name)) return ""
        imports.push('import "data/' + name + '.js" as P' + i)
        props.push("readonly property var p" + i + ": P" + i + ".DATA")
    }
    return imports.join("; ") + "; QtObject { " + props.join("; ") + " }"
}

function shardFile(name) {
    if (!name || !SHARD_NAME.test(String(name))) return ""
    return "data/" + String(name) + ".js"
}

function shardImportSource(file) {
    return 'import QtQuick; import "' + file + '" as S; QtObject { readonly property var data: S.DATA }'
}

function validShardData(data, expectedShard) {
    if (!data || data.schemaVersion !== 1) return false
    if (data.kind !== "text-shard" && data.kind !== "glossary-shard") return false
    if (expectedShard && data.shard !== expectedShard) return false
    if (!data.entries || !Array.isArray(data.entries)) return false
    return true
}

// ---- Index builder

function buildIndex(meta, joinedData) {
    var rows = joinedData.rows
    var items = new Array(rows.length)
    var byId = {}
    var articleByNum = {}
    var scheduleByNum = {}
    var appendixByNum = {}
    var glossaryByFolded = {}
    var partByNum = {}

    var parts = meta.parts || []
    for (var p = 0; p < parts.length; p++) {
        partByNum[String(parts[p].number).toUpperCase()] = parts[p]
    }

    for (var i = 0; i < rows.length; i++) {
        var r = rows[i]
        var item = {
            id: r[0],
            kind: r[1],
            number: r[2],
            heading: r[3],
            part: r[4],
            partHeading: r[5],
            shard: r[6],
            pos: r[7],
            omitted: !!r[8],
            foldedHeading: r[9],
            foldedText: r[10],
            text: r[11] || "",
            orderPos: i
        }
        items[i] = item
        byId[item.id] = item
        if (item.kind === "article") {
            articleByNum[String(item.number).toUpperCase()] = item
        } else if (item.kind === "schedule") {
            scheduleByNum[String(item.number)] = item
        } else if (item.kind === "appendix") {
            appendixByNum[String(item.number).toUpperCase()] = item
        } else if (item.kind === "glossary") {
            var fh = item.foldedHeading
            if (!glossaryByFolded[fh]) glossaryByFolded[fh] = []
            glossaryByFolded[fh].push(item)
        }
    }

    var outline = meta.outline || {}
    var outlineHeadings = meta.outlineHeadings || []
    // Pre-attach orderPos to each outlineHeading using its firstArticle so search ties sort in reading order
    for (var o = 0; o < outlineHeadings.length; o++) {
        var oh = outlineHeadings[o]
        var firstArt = articleByNum[String(oh.firstArticle || "").toUpperCase()]
        oh.orderPos = firstArt ? firstArt.orderPos : (10000 + o)
    }

    return {
        meta: meta,
        items: items,
        byId: byId,
        articleByNum: articleByNum,
        scheduleByNum: scheduleByNum,
        appendixByNum: appendixByNum,
        glossaryByFolded: glossaryByFolded,
        partByNum: partByNum,
        outline: outline,
        outlineHeadings: outlineHeadings
    }
}

// ---- Smart Jump Parser (blueprint §4)
// Returns null or { kind: "item"|"part"|"schedule_list", item?, part?, listNumber?, clause?, label }

function parseSmartJump(index, rawQuery) {
    if (!index || !rawQuery) return null
    var q = String(rawQuery).trim()
    if (!q) return null
    var ql = q.toLowerCase().replace(/\s+/g, " ")
    if (ql === "amendments" || ql === "amendment history") return { kind: "amendments", label: "Amendments History (1st\u2013106th Acts)" }

    // 1. Preamble
    if (ql === "preamble" || ql === "the preamble") {
        var pre = index.byId["preamble"]
        if (pre) return { kind: "item", item: pre, clause: "", label: "Preamble" }
    }

    // 2. Named Seventh Schedule lists directly
    if (ql === "union list" || ql === "list i" || ql === "list 1") {
        var sch7a = index.scheduleByNum["7"]
        if (sch7a) return { kind: "schedule_list", item: sch7a, listNumber: "I", label: "Seventh Schedule — List I (Union List)" }
    }
    if (ql === "state list" || ql === "list ii" || ql === "list 2") {
        var sch7b = index.scheduleByNum["7"]
        if (sch7b) return { kind: "schedule_list", item: sch7b, listNumber: "II", label: "Seventh Schedule — List II (State List)" }
    }
    if (ql === "concurrent list" || ql === "list iii" || ql === "list 3") {
        var sch7c = index.scheduleByNum["7"]
        if (sch7c) return { kind: "schedule_list", item: sch7c, listNumber: "III", label: "Seventh Schedule — List III (Concurrent List)" }
    }

    // 3. Schedule (+ optional list): "sch 7", "schedule 7", "Seventh Schedule", "7th sch", "sch VII", "sch 7 list II"
    var mSchList = ql.match(/^(?:sch(?:edule)?\.?\s+([a-z0-9]+)|([a-z0-9]+)\s+sch(?:edule)?\.?)\s+list\s+([a-z0-9]+)$/)
    if (mSchList) {
        var sn1 = normalizeScheduleNumber(mSchList[1] || mSchList[2])
        var ln1 = normalizeListNumber(mSchList[3])
        if (sn1 && index.scheduleByNum[String(sn1)]) {
            var schItem1 = index.scheduleByNum[String(sn1)]
            if (sn1 === 7 && ln1) {
                return { kind: "schedule_list", item: schItem1, listNumber: ln1, label: "Seventh Schedule — List " + ln1 }
            }
            return { kind: "item", item: schItem1, clause: "", label: schItem1.heading }
        }
    }
    var mSch = ql.match(/^(?:sch(?:edule)?\.?\s+([a-z0-9]+)|([a-z0-9]+)\s+sch(?:edule)?\.?)$/)
    if (mSch) {
        var sn2 = normalizeScheduleNumber(mSch[1] || mSch[2])
        if (sn2 && index.scheduleByNum[String(sn2)]) {
            var schItem2 = index.scheduleByNum[String(sn2)]
            return { kind: "item", item: schItem2, clause: "", label: schItem2.heading }
        }
    }

    // 4. Appendix: "app II", "appendix 2", "appendix ii"
    var mApp = ql.match(/^app(?:endix)?\.?\s+([a-z0-9]+)$/)
    if (mApp) {
        var an = normalizeAppendixNumber(mApp[1])
        if (an && index.appendixByNum[an]) {
            var appItem = index.appendixByNum[an]
            return { kind: "item", item: appItem, clause: "", label: appItem.heading }
        }
    }

    // 5. Part: "part IVA", "part 9a", "part iii"
    var mPart = ql.match(/^part\s+([a-z0-9]+)$/)
    if (mPart) {
        var pn = normalizePartNumber(mPart[1])
        if (pn && index.partByNum[pn]) {
            var partObj = index.partByNum[pn]
            return { kind: "part", part: partObj, label: "Part " + partObj.number + " — " + partObj.heading }
        }
    }

    // 6. Glossary: "glossary <term>"
    var mGloss = ql.match(/^glossary\s+(.+)$/)
    if (mGloss) {
        var gt = fold(mGloss[1])
        if (gt && index.glossaryByFolded[gt] && index.glossaryByFolded[gt].length > 0) {
            var gItem = index.glossaryByFolded[gt][0]
            return { kind: "item", item: gItem, clause: "", label: "Glossary: " + gItem.heading }
        }
    }

    // 7. Article (with optional clause/subclause):
    //    "21", "art 21", "Art. 21A", "article 21a", "a.21", "21(1)", "19(1)(a)", "366(26B)"
    var mArt = q.match(/^(?:(?:art(?:icle)?\.?|a\.)\s*)?(\d+[A-Za-z]*)(\([0-9A-Za-z()]+\))?$/i)
    if (mArt) {
        var artNum = mArt[1].toUpperCase()
        var clause = mArt[2] || ""
        var artItem = index.articleByNum[artNum]
        if (artItem) {
            return {
                kind: "item",
                item: artItem,
                clause: clause,
                label: "Article " + artItem.number + (clause ? clause : "") + (artItem.heading ? " — " + artItem.heading : "")
            }
        }
    }

    // 8. Exact glossary term typed alone
    var fq = fold(q)
    if (fq && index.glossaryByFolded[fq] && index.glossaryByFolded[fq].length > 0) {
        var exactG = index.glossaryByFolded[fq][0]
        return { kind: "item", item: exactG, clause: "", label: "Glossary: " + exactG.heading }
    }

    return null
}

// ---- Snippet extraction & HTML escaping

function escapeHtml(s) {
    return String(s)
        .replace(/&/g, "&amp;")
        .replace(/</g, "&lt;")
        .replace(/>/g, "&gt;")
}

function unescapeHtml(s) {
    return String(s)
        .replace(/&gt;/g, ">")
        .replace(/&lt;/g, "<")
        .replace(/&amp;/g, "&")
}

function stripTags(html) {
    return unescapeHtml(String(html || "").replace(/<[^>]+>/g, ""))
}

function makeSnippet(rawText, query) {
    if (!rawText) return { plain: "", before: "", match: "", after: "" }
    var clean = String(rawText).replace(/\s+/g, " ").trim()
    if (!query) {
        var shortPlain = clean.length > 130 ? clean.slice(0, 127) + "\u2026" : clean
        return { plain: shortPlain, before: shortPlain, match: "", after: "" }
    }
    var low = clean.toLowerCase()
    var qLow = String(query).toLowerCase().trim()
    var idx = low.indexOf(qLow)
    var matchLen = qLow.length
    if (idx < 0) {
        var words = fold(query).split(" ")
        for (var w = 0; w < words.length; w++) {
            if (!words[w]) continue
            idx = low.indexOf(words[w])
            if (idx >= 0) {
                matchLen = words[w].length
                break
            }
        }
    }
    if (idx < 0) {
        var fallback = clean.length > 130 ? clean.slice(0, 127) + "\u2026" : clean
        return { plain: fallback, before: fallback, match: "", after: "" }
    }
    var start = Math.max(0, idx - 42)
    var end = Math.min(clean.length, idx + matchLen + 78)
    var prefix = start > 0 ? "\u2026" : ""
    var suffix = end < clean.length ? "\u2026" : ""
    var before = prefix + clean.slice(start, idx)
    var match = clean.slice(idx, idx + matchLen)
    var after = clean.slice(idx + matchLen, end) + suffix
    return {
        plain: before + match + after,
        before: before,
        match: match,
        after: after
    }
}

function snippetMarkup(snip, accentHex) {
    if (!snip) return ""
    if (!snip.match) return escapeHtml(snip.plain)
    return escapeHtml(snip.before) + '<font color="' + accentHex + '"><b>' + escapeHtml(snip.match) + "</b></font>" + escapeHtml(snip.after)
}

function wordPrefix(hay, q) {
    return hay.indexOf(q) === 0 || hay.indexOf(" " + q) >= 0
}

// v0.5.0: query tokens of 1-2 characters match only at the start of a word,
// so "st" finds "State" but not "against". Longer tokens keep substring matching.
// folded text has punctuation turned into spaces, so a word start is the string
// start or the position right after a space.
function tokenMatches(hay, tok) {
    if (!tok) return true
    if (tok.length <= 2) return wordPrefix(hay, tok)
    return hay.indexOf(tok) >= 0
}

function phraseMatches(hay, fq) {
    if (!fq) return false
    if (fq.length <= 2) return wordPrefix(hay, fq)
    return hay.indexOf(fq) >= 0
}

function allTokensMatch(hay, tokens) {
    for (var i = 0; i < tokens.length; i++) {
        if (!tokenMatches(hay, tokens[i])) return false
    }
    return true
}

// ---- Ranked Search (blueprint §4 + PM/UX Upgrades 2 & 4)
// Ranking:
//   0: smart jump target
//   1: exact heading / title / official outline heading
//   2: exact glossary term / outline heading phrase or all-tokens match
//   3: title word prefix / outline heading prefix
//   4: glossary term prefix / contains
//   5: full-text match (all query tokens)
// Ties within the same rank sort by constitutional reading order (orderPos).

function search(index, rawQuery) {
    if (!index || !rawQuery) return []
    var q = String(rawQuery).trim()
    if (!q) return []

    var fq = fold(q)
    var tokens = fq ? fq.split(" ") : []
    var hits = []
    var seenIds = {}

    var jump = parseSmartJump(index, q)
    if (jump) {
        if (jump.kind === "item" || jump.kind === "schedule_list") {
            seenIds[jump.item.id] = true
            hits.push({
                rank: 0,
                orderPos: jump.item.orderPos,
                jump: jump,
                entry: jump.item,
                title: jump.label,
                subtitle: itemBadge(jump.item),
                snippet: makeSnippet(jump.item.text, q)
            })
        } else if (jump.kind === "part") {
            var partKey = "part:" + jump.part.number
            seenIds[partKey] = true
            hits.push({
                rank: 0,
                orderPos: -1,
                jump: jump,
                entry: null,
                title: jump.label,
                subtitle: "Part " + jump.part.number + (jump.part.articleRange ? " · Articles " + jump.part.articleRange : ""),
                snippet: { plain: "Open Part " + jump.part.number + " article list", before: "Open Part " + jump.part.number + " article list", match: "", after: "" }
            })
        }
    }

    if (!fq) return hits

    // Upgrade 2: Search official Chapters and sub-headings from index-meta.js
    var ohs = index.outlineHeadings || []
    for (var o = 0; o < ohs.length; o++) {
        var oh = ohs[o]
        var ofh = oh.folded || ""
        if (!ofh) continue
        var oRank = -1
        if (ofh === fq) {
            oRank = 1
        } else if (phraseMatches(ofh, fq)) {
            oRank = 2
        } else if (wordPrefix(ofh, fq) || (tokens.length > 1 && allTokensMatch(ofh, tokens))) {
            oRank = 2
        }
        if (oRank >= 0) {
            hits.push({
                rank: oRank,
                orderPos: oh.orderPos,
                jump: {
                    kind: "outline",
                    outlineId: oh.id,
                    outlineKind: oh.kind,
                    part: oh.part,
                    text: oh.text,
                    firstArticle: oh.firstArticle,
                    label: oh.text
                },
                entry: null,
                title: oh.text,
                subtitle: "Part " + oh.part + " · Articles " + oh.articleRange,
                snippet: {
                    plain: (oh.kind === "chapter" ? "Official Chapter" : "Official Sub-heading") + " in Part " + oh.part + " (Articles " + oh.articleRange + ")",
                    before: (oh.kind === "chapter" ? "Official Chapter" : "Official Sub-heading") + " in Part " + oh.part + " (Articles " + oh.articleRange + ")",
                    match: "",
                    after: ""
                }
            })
        }
    }

    var items = index.items
    for (var i = 0; i < items.length; i++) {
        var it = items[i]
        if (seenIds[it.id]) continue
        var fh = it.foldedHeading
        var ft = it.foldedText
        var rank = -1

        if (fh === fq) {
            rank = it.kind === "glossary" ? 2 : 1
        } else if (wordPrefix(fh, fq) || (tokens.length > 1 && allTokensMatch(fh, tokens))) {
            rank = it.kind === "glossary" ? 4 : 3
        } else if (it.kind === "glossary" && phraseMatches(fh, fq)) {
            rank = 4
        } else if (phraseMatches(ft, fq) || (tokens.length > 1 && allTokensMatch(ft, tokens))) {
            rank = 5
        }

        if (rank >= 0) {
            hits.push({
                rank: rank,
                orderPos: it.orderPos,
                jump: null,
                entry: it,
                title: itemDisplayTitle(it),
                subtitle: itemBadge(it),
                snippet: makeSnippet(it.text || it.heading, q)
            })
        }
    }

    // Upgrade 4: Reading-order tie-breaking within the same rank
    hits.sort(function(a, b) {
        if (a.rank !== b.rank) return a.rank - b.rank
        if (a.orderPos !== b.orderPos) return a.orderPos - b.orderPos
        var ka = a.entry ? a.entry.id : (a.jump && a.jump.outlineId ? a.jump.outlineId : "")
        var kb = b.entry ? b.entry.id : (b.jump && b.jump.outlineId ? b.jump.outlineId : "")
        return ka < kb ? -1 : (ka > kb ? 1 : 0)
    })

    // v0.5.0: return every ranked hit. The panel shows the first MAX_RESULTS
    // with a "N of M results" count and a "Show all" row, so nothing is unreachable.
    return hits
}

function itemDisplayTitle(it) {
    if (!it) return ""
    if (it.kind === "preamble") return "Preamble"
    if (it.kind === "article") return "Article " + it.number + (it.heading ? " — " + it.heading : "")
    if (it.kind === "schedule") return it.heading
    if (it.kind === "appendix") return it.heading
    if (it.kind === "glossary") return it.heading
    return it.heading || it.id
}

function itemBadge(it) {
    if (!it) return ""
    if (it.kind === "preamble") return "Preamble"
    if (it.kind === "article") return "Part " + it.part + (it.partHeading ? " · " + it.partHeading : "")
    if (it.kind === "schedule") return "Schedule " + it.number
    if (it.kind === "appendix") return "Appendix " + it.number
    if (it.kind === "glossary") return "Glossary · " + (it.partHeading || "")
    return it.kind
}

// ---- Verbatim Reader Linkifier (v0.2.0 clean bare text)
// Links:
//   - "article N[clause]" / "articles N, M and K" (including all 22 two-letter Articles)
//   - "<Ordinal> Schedule"
// Zero superscript footnote links in v0.2.0 (footnotes live exclusively in Amendments tab).
// Guaranteed: stripTags(linkifyBlock(raw, index)) === raw verbatim.

var LINK_TOKEN_RE = /(\barticles?\s+\d+[A-Za-z]*(?:\([0-9A-Za-z()]+\))?(?:(?:\s*,\s*|\s+(?:and|or)\s+)\d+[A-Za-z]*(?:\([0-9A-Za-z()]+\))?)*)|(\b(?:First|Second|Third|Fourth|Fifth|Sixth|Seventh|Eighth|Ninth|Tenth|Eleventh|Twelfth)\s+Schedule\b)/gi

function linkifyArticlePhrase(phrase, index) {
    var re = /(\d+[A-Za-z]*)(\([0-9A-Za-z()]+\))?/g
    var out = ""
    var last = 0
    var m
    while ((m = re.exec(phrase)) !== null) {
        var artNum = m[1].toUpperCase()
        var clause = m[2] || ""
        var resolved = index && index.articleByNum && index.articleByNum[artNum]
        if (resolved) {
            out += escapeHtml(phrase.slice(last, m.index))
            out += '<a href="art:' + escapeHtml(resolved.number) + ':' + escapeHtml(clause) + '">' + escapeHtml(m[0]) + "</a>"
            last = re.lastIndex
        }
    }
    out += escapeHtml(phrase.slice(last))
    return out
}

function linkifyBlock(rawText, indexOrUnused, _unusedFns, maybeIndex) {
    if (!rawText) return ""
    var index = maybeIndex !== undefined ? maybeIndex : indexOrUnused
    var s = String(rawText)
    var out = ""
    var last = 0
    LINK_TOKEN_RE.lastIndex = 0
    var m
    while ((m = LINK_TOKEN_RE.exec(s)) !== null) {
        if (m.index > last) out += escapeHtml(s.slice(last, m.index))
        var artPhrase = m[1]
        var schPhrase = m[2]
        if (artPhrase) {
            out += linkifyArticlePhrase(artPhrase, index)
        } else if (schPhrase) {
            var word = schPhrase.split(/\s+/)[0]
            var snum = normalizeScheduleNumber(word)
            if (snum && index && index.scheduleByNum && index.scheduleByNum[String(snum)]) {
                out += '<a href="sch:' + snum + '">' + escapeHtml(schPhrase) + "</a>"
            } else {
                out += escapeHtml(schPhrase)
            }
        } else {
            out += escapeHtml(m[0])
        }
        last = LINK_TOKEN_RE.lastIndex
    }
    if (last < s.length) out += escapeHtml(s.slice(last))
    return out
}

// ---- Amendments shard validation, loading & filtering (5th tab)
var AMEND_NAME = /^amendments(-\d+)?$/

function validAmendmentsData(d) {
    return !!(d && d.kind === "amendments" && d.provisions && d.footnotes && Array.isArray(d.groups))
}

function amendmentsImportSource(name) {
    var s = String(name || "")
    if (!AMEND_NAME.test(s)) return ""
    return 'import QtQuick; import "data/' + s + '.js" as A; QtObject { readonly property var data: A.DATA }'
}

function amendSectionKey(gType) {
    if (gType === "caa") return "caa"
    if (gType === "schedule_amendment_act") return "sched"
    return "other"
}

function amendSectionTitle(secKey) {
    if (secKey === "caa") return "CONSTITUTION AMENDMENT ACTS (1ST\u2013106TH)"
    if (secKey === "sched") return "SCHEDULE-SPECIFIC CONSTITUTION (AMENDMENT) ACTS"
    return "OTHER ACTS, ORDERS & NOTIFICATIONS"
}

// ---- Ordinal helpers (1..106) for Amendments smart filter (§8.3)
var ORD_ONES = [
    "", "first", "second", "third", "fourth", "fifth", "sixth", "seventh", "eighth", "ninth",
    "tenth", "eleventh", "twelfth", "thirteenth", "fourteenth", "fifteenth", "sixteenth",
    "seventeenth", "eighteenth", "nineteenth"
]
var ORD_TENS = ["", "", "twenty", "thirty", "forty", "fifty", "sixty", "seventy", "eighty", "ninety"]
var ORD_TENS_ORD = ["", "", "twentieth", "thirtieth", "fortieth", "fiftieth", "sixtieth", "seventieth", "eightieth", "ninetieth"]

function ordinalSuffix(n) {
    var v = Number(n)
    if (!v || v < 1) return ""
    var mod100 = v % 100
    if (mod100 >= 11 && mod100 <= 13) return v + "th"
    var mod10 = v % 10
    if (mod10 === 1) return v + "st"
    if (mod10 === 2) return v + "nd"
    if (mod10 === 3) return v + "rd"
    return v + "th"
}

function ordinalWord(n) {
    var v = Number(n)
    if (!v || v < 1 || v > 199) return ""
    if (v >= 100) {
        var rem = v - 100
        if (rem === 0) return "one hundredth"
        return "one hundred " + ordinalWord(rem) + " hundred " + ordinalWord(rem)
    }
    if (v < 20) return ORD_ONES[v]
    var t = Math.floor(v / 10)
    var o = v % 10
    if (o === 0) return ORD_TENS_ORD[t]
    return ORD_TENS[t] + " " + ORD_ONES[o]
}

function matchesAllTokens(hay, tokens) {
    for (var i = 0; i < tokens.length; i++) {
        if (tokens[i] && hay.indexOf(tokens[i]) < 0) return false
    }
    return true
}

function findAmendmentGroup(amendData, groupId) {
    if (!validAmendmentsData(amendData) || !groupId) return null
    var target = String(groupId)
    var groups = amendData.groups || []
    for (var i = 0; i < groups.length; i++) {
        if (String(groups[i].id) === target) return groups[i]
    }
    return null
}

function formatAmendmentNote(fk, fn, provisions) {
    var targets = fn.targets || []
    var tLabels = []
    for (var t = 0; t < targets.length; t++) {
        tLabels.push(provisions[targets[t]] || targets[t])
    }
    return {
        key: fk,
        text: fn.text || "",
        targets: targets,
        targetLabels: tLabels,
        primaryTarget: targets.length > 0 ? targets[0] : "",
        primaryLabel: tLabels.length > 0 ? tLabels[0] : ""
    }
}

// Parse a provision query in the Amendments filter (e.g. "21A", "Article 21A", "art 19", "Sch 7", "Preamble", "Part IVA")
function parseAmendProvisionTarget(rawQuery) {
    var s = String(rawQuery || "").trim()
    if (!s) return ""
    var low = s.toLowerCase().replace(/\s+/g, " ")
    if (low === "preamble") return "preamble"
    var am = low.match(/^(?:(?:article|art\.?)\s+)?(\d+[a-z]*)$/)
    if (am) return "art-" + am[1].toUpperCase()
    var sm = low.match(/^(?:schedule|sch\.?)\s+(\d+|first|second|third|fourth|fifth|sixth|seventh|eighth|ninth|tenth|eleventh|twelfth)$/)
    if (sm) {
        var sn = normalizeScheduleNumber(sm[1])
        if (sn) return "sch-" + sn
    }
    var sm2 = low.match(/^(first|second|third|fourth|fifth|sixth|seventh|eighth|ninth|tenth|eleventh|twelfth)\s+schedule$/)
    if (sm2) {
        var sn2 = normalizeScheduleNumber(sm2[1])
        if (sn2) return "sch-" + sn2
    }
    var pm = low.match(/^part\s+([ivx]+[a-z]?)$/)
    if (pm) return "part-" + pm[1].toUpperCase()
    return ""
}

// Level 1: Amendments Directory rows (unfiltered: 3 sections + 181 Act rows, nothing expanded;
// filtered: MATCHING ACTS and/or MATCHING NOTES per §8.3).
function buildAmendmentsDirectoryRows(amendData, filterQuery) {
    if (!validAmendmentsData(amendData)) return []
    var q = fold(filterQuery || "")
    var provisions = amendData.provisions || {}
    var footnotes = amendData.footnotes || {}
    var groups = amendData.groups || []

    if (!q) {
        var buckets = { caa: [], sched: [], other: [] }
        for (var i = 0; i < groups.length; i++) {
            var g = groups[i]
            var sk = amendSectionKey(g.type)
            buckets[sk].push(g)
        }
        var order = ["caa", "sched", "other"]
        var out = []
        for (var s = 0; s < order.length; s++) {
            var sec = order[s]
            var list = buckets[sec]
            if (!list.length) continue
            out.push({
                rowKind: "section",
                sectionKey: sec,
                text: amendSectionTitle(sec),
                selectable: false
            })
            for (var k = 0; k < list.length; k++) {
                var grp = list[k]
                out.push({
                    rowKind: "group",
                    group: grp,
                    groupId: grp.id,
                    noteCount: (grp.entries || []).length,
                    selectable: true
                })
            }
        }
        return out
    }

    var qTokens = q.split(" ")
    var targetId = parseAmendProvisionTarget(filterQuery)
    var actMatches = []
    var matchedActSet = {}

    for (var gi = 0; gi < groups.length; gi++) {
        var gr = groups[gi]
        var numStr = gr.number ? (gr.number + " " + ordinalSuffix(gr.number) + " " + ordinalWord(gr.number)) : ""
        var gHay = fold(gr.name + " " + (gr.year || "") + " " + numStr)
        if (matchesAllTokens(gHay, qTokens)) {
            actMatches.push(gr)
            matchedActSet[gr.id] = true
        }
    }

    var noteGroups = []
    var totalNoteMatches = 0
    for (var ni = 0; ni < groups.length; ni++) {
        var ng = groups[ni]
        var inActMatch = !!matchedActSet[ng.id]
        var entries = ng.entries || []
        var hits = []
        for (var ei = 0; ei < entries.length; ei++) {
            var fk = entries[ei]
            var fn = footnotes[fk]
            if (!fn) continue
            var targets = fn.targets || []
            var hitTarget = !!(targetId && targets.indexOf(targetId) >= 0)
            if (inActMatch && !hitTarget) continue
            var note = formatAmendmentNote(fk, fn, provisions)
            if (!hitTarget) {
                var nHay = fold(note.text + " " + note.targetLabels.join(" "))
                if (!matchesAllTokens(nHay, qTokens)) continue
            }
            hits.push(note)
        }
        if (hits.length > 0) {
            noteGroups.push({ group: ng, notes: hits })
            totalNoteMatches += hits.length
        }
    }

    var rows = []
    if (actMatches.length > 0) {
        rows.push({
            rowKind: "section",
            sectionKey: "match_acts",
            text: "MATCHING ACTS",
            selectable: false
        })
        for (var ai = 0; ai < actMatches.length; ai++) {
            var ag = actMatches[ai]
            rows.push({
                rowKind: "group",
                group: ag,
                groupId: ag.id,
                noteCount: (ag.entries || []).length,
                selectable: true
            })
        }
    }
    if (totalNoteMatches > 0) {
        rows.push({
            rowKind: "section",
            sectionKey: "match_notes",
            text: "MATCHING NOTES (" + totalNoteMatches + ")",
            selectable: false
        })
        for (var mi = 0; mi < noteGroups.length; mi++) {
            var mg = noteGroups[mi]
            rows.push({
                rowKind: "act_divider",
                group: mg.group,
                groupId: mg.group.id,
                text: mg.group.name || "",
                selectable: false
            })
            for (var mj = 0; mj < mg.notes.length; mj++) {
                rows.push({
                    rowKind: "note",
                    groupId: mg.group.id,
                    note: mg.notes[mj],
                    selectable: true
                })
            }
        }
    }
    return rows
}

// Level 2: Verbatim note rows for one Amendment Act Page, in official order.
function buildAmendmentGroupNotes(amendData, groupId) {
    var grp = findAmendmentGroup(amendData, groupId)
    if (!grp) return []
    var provisions = amendData.provisions || {}
    var footnotes = amendData.footnotes || {}
    var entries = grp.entries || []
    var out = []
    for (var i = 0; i < entries.length; i++) {
        var fk = entries[i]
        var fn = footnotes[fk]
        if (!fn) continue
        out.push({
            rowKind: "note",
            groupId: grp.id,
            note: formatAmendmentNote(fk, fn, provisions),
            selectable: true
        })
    }
    return out
}

// Provision-filtered view: notes affecting one provision, grouped under non-selectable Act dividers.
function buildProvisionAmendmentRows(amendData, provisionId, filterQuery) {
    if (!validAmendmentsData(amendData) || !provisionId) return []
    var provId = String(provisionId).trim()
    var q = fold(filterQuery || "")
    var qTokens = q ? q.split(" ") : []
    var provisions = amendData.provisions || {}
    var footnotes = amendData.footnotes || {}
    var groups = amendData.groups || []
    var out = []

    for (var i = 0; i < groups.length; i++) {
        var g = groups[i]
        if (!g.targets || g.targets.indexOf(provId) < 0) continue
        var numStr = g.number ? (g.number + " " + ordinalSuffix(g.number) + " " + ordinalWord(g.number)) : ""
        var gHay = fold(g.name + " " + (g.year || "") + " " + numStr)
        var gMatch = !q || matchesAllTokens(gHay, qTokens)
        var entries = g.entries || []
        var hits = []
        for (var j = 0; j < entries.length; j++) {
            var fk = entries[j]
            var fn = footnotes[fk]
            if (!fn) continue
            var targets = fn.targets || []
            if (targets.indexOf(provId) < 0) continue
            var note = formatAmendmentNote(fk, fn, provisions)
            if (q && !gMatch) {
                var nHay = fold(note.text + " " + note.targetLabels.join(" "))
                if (!matchesAllTokens(nHay, qTokens)) continue
            }
            hits.push(note)
        }
        if (hits.length === 0) continue
        out.push({
            rowKind: "act_divider",
            group: g,
            groupId: g.id,
            text: g.name || "",
            selectable: false
        })
        for (var k = 0; k < hits.length; k++) {
            out.push({
                rowKind: "note",
                groupId: g.id,
                note: hits[k],
                selectable: true
            })
        }
    }
    return out
}
