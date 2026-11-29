import std/[unicode, strutils, times, os, sequtils]
import ../src/[orgmode, roam]

proc rs(s: string): seq[Rune] = s.toRunes
proc lines(s: string): seq[seq[Rune]] =
  for l in s.split('\n'): result.add l.toRunes

# headlines
let h = headline(rs"** TODO Write tests  :work:now:")
doAssert h.level == 2 and h.todo == "TODO" and h.title == "Write tests" and h.tags == ":work:now:"
doAssert headline(rs"*not a headline").level == 0
doAssert headline(rs"* ").level == 1 and headline(rs"* ").title == ""  # an empty headline, as in Org
doAssert headline(rs"* DONE").todo == "DONE" and headline(rs"* DONE").title == ""
doAssert headline(rs"* 日本語の見出し").title == "日本語の見出し"
doAssert headline(rs"* :tagsonly:").tags == ":tagsonly:" and headline(rs"* :tagsonly:").title == ""

# TODO cycling keeps the rest of the line
doAssert $cycleTodo(rs"* Task") == "* TODO Task"
doAssert $cycleTodo(rs"* TODO Task") == "* DONE Task"
doAssert $cycleTodo(rs"* DONE Task  :t:") == "* Task  :t:"
doAssert $cycleTodo(rs"* TODO") == "* DONE"
doAssert $cycleTodo(rs"* DONE") == "* "
doAssert $cycleTodo(rs"plain") == "plain"

doAssert clipboardImageName(dateTime(2026, mOct, 16, 15, 7, 9)) == "img/2026-10-16-15-07-09.png"
doAssert imageLink(rs"see [[file:img/a.png]] here") == "img/a.png"
doAssert imageLink(rs"[[file:~/Dropbox/L.library/images/X.info/山.JPG][photo]]") == "~/Dropbox/L.library/images/X.info/山.JPG"
doAssert imageLink(rs"[[file:notes.org]] then [[file:b.webp]]") == "b.webp"
doAssert imageLink(rs"[[file:notes.org]] [[https://x/y.png]]") == "" and imageLink(rs"plain") == ""

# the keyword sequence from org-todo-keywords
setTodoKeywords(@["TODO(t)", "NEXT(n)", "WAITING(w)", "|", "DONE(d)"])
doAssert todoKeywords == @["TODO", "NEXT", "WAITING", "DONE"] and doneKeywords == @["DONE"]
doAssert todoKeys == @[("TODO", 't'), ("NEXT", 'n'), ("WAITING", 'w'), ("DONE", 'd')]
doAssert isDone("DONE") and not isDone("WAITING")
doAssert headline(rs"* NEXT Call").todo == "NEXT" and headline(rs"* WAITING").todo == "WAITING"
doAssert $cycleTodo(rs"* TODO x") == "* NEXT x" and $cycleTodo(rs"* WAITING x") == "* DONE x" and $cycleTodo(rs"* DONE x") == "* x"
doAssert $withTodo(rs"* NEXT x :t:", "WAITING") == "* WAITING x :t:" and $withTodo(rs"* NEXT x", "") == "* x"
setTodoKeywords(@["TODO", "DONE"])  # no "|": the last word is the done one
doAssert doneKeywords == @["DONE"] and todoKeys.len == 0
setTodoKeywords(@[])                # an empty spec changes nothing
doAssert todoKeywords == @["TODO", "DONE"]

# levels
doAssert $shiftLevel(rs"** A", 1) == "*** A"
doAssert $shiftLevel(rs"** A", -1) == "* A"
doAssert $shiftLevel(rs"* A", -1) == "* A"
doAssert $shiftLevel(rs"text", 1) == "text"

# subtrees
let doc = lines("#+title: T\n* A\nbody\n** A1\n*** A1a\n** A2\n* B\n")
doAssert subtreeEnd(doc, 1) == 5
doAssert subtreeEnd(doc, 3) == 4
doAssert subtreeEnd(doc, 6) == 7
doAssert subtreeEnd(doc, 2) == 2
doAssert headlineAbove(doc, 2) == 1
doAssert headlineAbove(doc, 0) == -1
doAssert outline(doc).len == 5 and outline(doc)[1] == (3, "** A1")

# checkboxes and list items
doAssert $toggleCheckbox(rs"- [ ] milk") == "- [X] milk"
doAssert $toggleCheckbox(rs"  3. [X] eggs") == "  3. [ ] eggs"
doAssert $toggleCheckbox(rs"- [-] partial") == "- [ ] partial"
doAssert $toggleCheckbox(rs"- no box") == "- no box"
doAssert $toggleCheckbox(rs"[ ] bare") == "[ ] bare"
doAssert newItemPrefix(rs"** Head") == "** "
doAssert newItemPrefix(rs"- item") == "- "
doAssert newItemPrefix(rs"  + item") == "  + "
doAssert newItemPrefix(rs"2. second") == "3. "
doAssert newItemPrefix(rs"9) ninth") == "10) "
doAssert newItemPrefix(rs"- [X] done") == "- [ ] "
doAssert newItemPrefix(rs"plain text") == ""
doAssert newItemPrefix(rs"-dash") == ""
doAssert newHeadingPrefix(@[rs"* A", rs"** B", rs"text"], 2) == "** "
doAssert newHeadingPrefix(@[rs"* A", rs"", rs"text"], 2) == "* "
doAssert newHeadingPrefix(@[rs"text"], 0) == "* "

# links
let l = rs"see [[id:abc][Note A]] and [[https://x.y]] here"
doAssert linkAt(l, 0) == ("", "")
doAssert linkAt(l, 4) == ("id:abc", "Note A")
doAssert linkAt(l, 21) == ("id:abc", "Note A")
doAssert linkAt(l, 22) == ("", "")
doAssert linkAt(l, 30) == ("https://x.y", "")
doAssert linkAt(rs"[[unclosed", 3) == ("", "")

# timestamps
let day = dateTime(2026, mOct, 7, 0, 0, 0)
doAssert timestamp(day) == "<2026-10-07 Wed>"
doAssert timestamp(day, active = false) == "[2026-10-07 Wed]"

# file keywords and properties
let note = lines(":PROPERTIES:\n:ID:       1234\n:END:\n#+TITLE: My Note\n\n* H\nlink [[id:5678][B]] and [[id:9]]\n")
doAssert keyword(note, "title") == "My Note"
doAssert keyword(note, "author") == ""
doAssert property(note, "id") == "1234"
doAssert property(lines("* H\n:PROPERTIES:\n:ID: x\n:END:"), "ID") == ""  # not file-level

# org-roam
let node = parseNode("/n/a.org", ":PROPERTIES:\n:ID:       1234\n:END:\n#+TITLE: My Note\n\n* H\nlink [[id:5678][B]] and [[id:9]]\n")
doAssert node.id == "1234" and node.title == "My Note"
doAssert node.refs.len == 2 and node.refs[0].id == "5678" and node.refs[1] == ("9", 6, "link [[id:5678][B]] and [[id:9]]")
doAssert parseNode("/n/untitled.org", ":PROPERTIES:\n:ID: z\n:END:\n").title == "untitled"
doAssert slug("Hello, World! 2026") == "hello_world_2026"
doAssert slug("日本語 ノート") == "日本語_ノート"
doAssert slug("  --  ") == ""
doAssert newId().len == 36 and newId() != newId()
doAssert newNoteText("i", "T") == ":PROPERTIES:\n:ID:       i\n:END:\n#+title: T\n\n"
doAssert newNotePath("/r", "A b", day).replace('\\', '/') == "/r/20261007000000-a_b.org"
doAssert dailyPath("/r", day).replace('\\', '/') == "/r/daily/2026-10-07.org"
doAssert linkText("i", "T") == "[[id:i][T]]"

# tags and capture templates
doAssert parseTags(":SF6:キャラ対:") == @["SF6", "キャラ対"] and parseTags("a b a") == @["a", "b"] and parseTags("") == @[]
doAssert parseNode("/n/t.org", ":PROPERTIES:\n:ID: 1\n:END:\n#+title: T\n#+filetags: :WIKI:\n").tags == @["WIKI"]
doAssert withTag(@[":PROPERTIES:", ":ID: 1", ":END:", "#+title: T", "#+filetags: :A:B:", ""], "C") == (4, "#+filetags: :A:B:C:", false)
doAssert withTag(@["#+title: T", "#+filetags:"], ":C:") == (1, "#+filetags: :C:", false)
doAssert withTag(@["#+title: T", "#+filetags: a b"], "c") == (1, "#+filetags: a b c", false)
doAssert withTag(@[":PROPERTIES:", ":ID: 1", ":END:", "#+title: T", "", "* H"], "C") == (4, "#+filetags: :C:", true)
doAssert withTag(@[":PROPERTIES:", ":ID: 1", ":END:", "text"], "C") == (3, "#+filetags: :C:", true)
doAssert withTag(@["plain"], "C") == (0, "#+filetags: :C:", true)
let capAt = dateTime(2026, mOct, 16, 16, 30, 5)
doAssert expandTemplate("%<%Y%m%d%H%M%S>.org", "My Note", "i", capAt) == "20261016163005.org"
doAssert expandTemplate("#+title:📝${title}\n#+filetags: :WIKI:\n%?", "Wiki", "i", capAt) == "#+title:📝Wiki\n#+filetags: :WIKI:\n"
doAssert expandTemplate("\n#+date: %T\n#+title:${title}\n#+filetags:\n", "Z", "i", capAt) == "\n#+date: <2026-10-16 Fri 16:30>\n#+title:Z\n#+filetags:\n"
let zettel = CaptureTemplate(key: "z", description: "Zettelkasten", file: "%<%Y%m%d%H%M%S>.org", head: "#+title:${title}\n")
doAssert captureNoteText(zettel, "Z", "ID1", capAt) == ":PROPERTIES:\n:ID:       ID1\n:END:\n#+title:Z\n"
doAssert captureNoteText(CaptureTemplate(head: ":PROPERTIES:\n:ID: ${id}\n:END:\n#+title: ${title}"), "T", "ID2", capAt) == ":PROPERTIES:\n:ID: ID2\n:END:\n#+title: T\n"
doAssert captureNotePath("/r", zettel, "Z", "i", capAt).replace('\\', '/') == "/r/20261016163005.org"
doAssert captureNotePath("/r", CaptureTemplate(), "A b", "i", capAt).replace('\\', '/') == "/r/20261016163005-a_b.org"

# a directory of notes
let dir = getTempDir() / "darger-roam-test"
removeDir(dir)
createDir(dir / "sub")
createDir(dir / ".hidden")
writeFile(dir / "a.org", newNoteText("ida", "Alpha") & "to [[id:idb][Beta]]\n")
writeFile(dir / "sub" / "b.org", newNoteText("idb", "Beta") & "back [[id:ida]] twice [[id:ida][A]]\n")
writeFile(dir / "plain.org", "* no id\n")
writeFile(dir / ".hidden" / "h.org", newNoteText("idh", "Hidden"))
let nodes = scanNodes(dir)
doAssert nodes.len == 2 and nodes[0].title == "Alpha" and nodes[1].title == "Beta"
doAssert allTags(@[RoamNode(tags: @["b", "A"]), RoamNode(tags: @["a", "b"])]) == @["A", "a", "b"]
doAssert nodes.byId("idb") == 1 and nodes.byId("nope") == -1
doAssert nodes.byTitle("Beta") == 1
let back = backlinks(nodes, "ida")
doAssert back.len == 2 and back[0].title == "Beta" and back[0].line == 5 and back[0].text.startsWith("back")
doAssert backlinks(nodes, "idb").len == 1
let data = graphData(nodes, "idb")
doAssert data == """{"nodes":[{"id":"ida","title":"Alpha","tags":"","current":false},{"id":"idb","title":"Beta","tags":"","current":true}],"edges":[[0,1],[1,0]]}""", data
let tricky = @[RoamNode(id: "1", title: "A \"q\" <b>", tags: @["x", "y"], refs: @[(id: "9", line: 1, text: ""), (id: "1", line: 2, text: "")])]
doAssert graphData(tricky) == """{"nodes":[{"id":"1","title":"A \"q\" \u003cb>","tags":"x y","current":false}],"edges":[]}""", graphData(tricky)
let page = graphHtml(nodes, "ida")
doAssert page.startsWith("<!doctype html>") and "const data = {\"nodes\"" in page and "DATA" notin page
doAssert scanNodes(dir / "missing").len == 0
removeDir(dir)
echo "org tests passed"

# folding
block:
  let doc = lines("""#+title: T
#+startup: folded
intro
* A
a body
** A1
a1 body
*** A1x
deep
** A2
* B
b body""")
  doAssert startupState(doc) == "OVERVIEW"
  doAssert startupState(lines("#+STARTUP: content indent")) == "CONTENTS"
  doAssert startupState(lines("* no keyword")) == "SHOW ALL"
  doAssert children(doc, 3) == @[5, 9] and children(doc, 5) == @[7] and children(doc, 10).len == 0
  doAssert bodyEnd(doc, 3) == 4 and bodyEnd(doc, 9) == 9

  # overview: only the top-level headlines and the text before them show
  let overview = globalFolds(doc, "OVERVIEW")
  var map = foldMap(doc, overview)
  doAssert map == @[0'i8, 0, 0, 2, 1, 1, 1, 1, 1, 1, 2, 1]
  # contents: every headline shows, every body hides
  map = foldMap(doc, globalFolds(doc, "CONTENTS"))
  doAssert map == @[0'i8, 0, 0, 2, 1, 2, 1, 2, 1, 0, 2, 1]
  doAssert foldMap(doc, globalFolds(doc, "SHOW ALL")) == newSeq[int8](doc.len)

  # TAB on A from overview: FOLDED -> CHILDREN (body and folded children) -> SUBTREE -> FOLDED
  doAssert foldState(doc, overview, 3) == "FOLDED"
  var (folds, state) = cycleFold(doc, overview, 3)
  doAssert state == "CHILDREN"
  doAssert foldMap(doc, folds) == @[0'i8, 0, 0, 0, 0, 2, 1, 1, 1, 0, 2, 1]
  (folds, state) = cycleFold(doc, folds, 3)
  doAssert state == "SUBTREE" and foldMap(doc, folds) == @[0'i8, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2, 1]
  (folds, state) = cycleFold(doc, folds, 3)
  doAssert state == "FOLDED" and foldMap(doc, folds) == @[0'i8, 0, 0, 2, 1, 1, 1, 1, 1, 1, 2, 1]
  # a headline without children: FOLDED <-> SUBTREE; one without a body: nothing to fold
  (folds, state) = cycleFold(doc, @[fold(doc, 10)], 10)
  doAssert state == "SUBTREE" and folds.len == 0
  doAssert cycleFold(doc, @[], 9).state == ""
  # a body-only fold (contents) opens with TAB
  doAssert cycleFold(doc, globalFolds(doc, "CONTENTS"), 10).state == "SUBTREE"

  # revealing a line deep in a folded subtree opens the path to it, siblings stay folded
  let shown = revealFolds(doc, overview, 8)
  map = foldMap(doc, shown)
  doAssert map == @[0'i8, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2, 1]
  doAssert revealFolds(doc, overview, 2) == overview  # already shown: unchanged

  # edits: inserting a line above moves the folds; editing a headline keeps its fold
  var edited = doc
  edited.insert(rs"new intro", 2)
  let moved = remapFolds(overview, edited, 1)
  doAssert moved.len == 2 and moved[0].line == 4 and moved[1].line == 11
  edited = doc
  edited[3] = rs"* A renamed"
  let renamed = remapFolds(overview, edited, 0)
  doAssert renamed.len == 2 and renamed[0].line == 3 and $renamed[0].text == "* A renamed"
  edited = doc
  edited.delete(3)  # the folded headline is gone: its fold is dropped, B's moves up
  let dropped = remapFolds(overview, edited, -1)
  doAssert dropped.len == 1 and dropped[0].line == 9

# journal: strftime, English and Japanese
let tue = dateTime(2026, mOct, 13, 9, 4, 0)
doAssert strftime("%Y%m%d.org", tue) == "20261013.org"
doAssert strftime("%A, %d %B %Y", tue) == "Tuesday, 13 October 2026"
doAssert strftime("%A, %d %B %Y", tue, japanese = true) == "火曜日, 13 10月 2026"
doAssert strftime("%a %b %e %j %y", tue, japanese = true) == "火 10月 13 286 26"
let sun = tue + 5.days  # Sunday: the last weekday, which once indexed past the Japanese names
doAssert strftime("%A %a", sun, japanese = true) == "日曜日 日"
doAssert strftime("%A", sun) == "Sunday"
doAssert strftime("%A %a", tue + 6.days, japanese = true) == "月曜日 月"
doAssert strftime("=%R=\n", tue) == "=09:04=\n"
doAssert strftime("%H:%M:%S 100%% %q", tue) == "09:04:00 100% %q"
doAssert strftime("#+title: %Y-%m-%d Journal\n#+startup: folded\n\n", tue) == "#+title: 2026-10-13 Journal\n#+startup: folded\n\n"
doAssert appendedText("", "* x\n") == "* x\n" and appendedText("a", "b") == "a\nb" and appendedText("a\n", "b") == "a\nb"

# journal file: header, date headline, template, optional ID drawer
block:
  let tmpl = "** 今日の一枚\n\n** 今日の出来事\n"
  let day = newJournalText("#+title: 2026-10-13 Journal\n#+startup: folded\n\n", "* 火曜日, 13 10月 2026", tmpl)
  doAssert day == "#+title: 2026-10-13 Journal\n#+startup: folded\n\n* 火曜日, 13 10月 2026\n** 今日の一枚\n\n** 今日の出来事\n", day
  doAssert appendedText(day, "*** =09:04=\n") == day & "*** =09:04=\n"  # the entry lands under the last headline
  doAssert newJournalText("", "* Day", "") == "* Day\n"
  let withId = newJournalText("#+title: T\n", "* Day", "", "ABC-123")
  doAssert withId == ":PROPERTIES:\n:ID:       ABC-123\n:END:\n#+title: T\n* Day\n"

# journal quick add: yuruorg's appendQuickEntry cases, plus darger's settings
block:
  let h = "** 今日の出来事"
  let e = quickEntry("*** =09:07=", "コーヒー休憩")
  doAssert e == "*** =09:07= コーヒー休憩"
  doAssert quickEntry("*** =09:07=", "  一行目\n二行目\r\n三行目\n ") == "*** =09:07= 一行目\n二行目\n三行目"
  doAssert quickEntry("*** =09:07=", "\n") == "*** =09:07="
  doAssert quickEntry("*** =09:07=", "　全角空白　") == "*** =09:07= 全角空白"
  # an existing section keeps one trailing newline
  doAssert appendQuickEntry("** 今日の出来事\n", h, e) == "** 今日の出来事\n*** =09:07= コーヒー休憩\n"
  # a missing headline is added after a blank line
  doAssert appendQuickEntry("* Journal\nBody\n", h, quickEntry("*** =09:07=", "仕事開始")) ==
    "* Journal\nBody\n\n** 今日の出来事\n*** =09:07= 仕事開始\n"
  doAssert appendQuickEntry("* Journal\nBody\n\n\n", h, "*** x") == "* Journal\nBody\n\n** 今日の出来事\n*** x\n"
  # before the next section, above the section's trailing blank lines
  doAssert appendQuickEntry("* Journal\n** 今日の出来事\n- old\n\n** 振り返り\nmemo\n", h, "*** =09:07= new") ==
    "* Journal\n** 今日の出来事\n- old\n*** =09:07= new\n\n** 振り返り\nmemo\n"
  # continuation lines become the entry's body; no final newline stays none
  doAssert appendQuickEntry("** 今日の出来事", h, quickEntry("*** =09:07=", "一行目\n二行目\n三行目")) ==
    "** 今日の出来事\n*** =09:07= 一行目\n二行目\n三行目"
  # after an earlier entry and its body
  doAssert appendQuickEntry("** 今日の出来事\n*** =08:30= 朝の記録\n本文\n", h, "*** =09:07= new") ==
    "** 今日の出来事\n*** =08:30= 朝の記録\n本文\n*** =09:07= new\n"
  # an empty file gets a minimal section
  doAssert appendQuickEntry("", h, "*** =09:07= hello") == "** 今日の出来事\n*** =09:07= hello\n"
  # CRLF input comes back with "\n"
  doAssert appendQuickEntry("* Day\r\n** 今日の出来事\r\n- old\r\n", h, "*** x") == "* Day\n** 今日の出来事\n- old\n*** x\n"
  # a deeper child stays in the section; a top-level headline also ends it
  doAssert appendQuickEntry("** 今日の出来事\n**** child\ntext\n* Next day\n", h, "*** x") ==
    "** 今日の出来事\n**** child\ntext\n*** x\n* Next day\n"
  # a headline with trailing spaces still matches
  doAssert appendQuickEntry("** 今日の出来事  \nold\n", h, "*** x") == "** 今日の出来事  \nold\n*** x\n"
  # "" (the default): the end of the file, as C-c j
  let day = "* 火曜日, 13 10月 2026\n** 今日の一枚\n\n** 今日の出来事\n"
  doAssert appendQuickEntry(day, "", "*** =09:07= x") == day & "*** =09:07= x\n"
  doAssert appendQuickEntry("* Day", "", "** 09:07 x") == "* Day\n** 09:07 x"
  doAssert appendQuickEntry("", "", "** 09:07 x") == "** 09:07 x\n"
  # the date headline, added when the day's file lacks it
  doAssert withDateLine("#+title: t\n", "* Day") == "#+title: t\n* Day\n"
  doAssert withDateLine("* Day\n** x\n", "* Day") == "* Day\n** x\n"
  # another tool's date headline is the day's: no second top-level headline
  doAssert withDateLine("* 2026年 11月 05 木曜日\n** 10:54 x\n", "* Thursday, 05 November 2026") ==
    "* 2026年 11月 05 木曜日\n** 10:54 x\n"
  # the file header, added when a file written elsewhere lacks it
  let header = "#+title: 2026-11-05 Journal\n#+startup: folded\n\n"
  doAssert withHeader("* Day\n", header) == header & "* Day\n"
  doAssert withHeader("#+TITLE: mine\n* Day\n", header) == "#+TITLE: mine\n* Day\n"
  doAssert withHeader("", header) == header
  doAssert withHeader("* Day\n", "") == "* Day\n"
  doAssert withHeader("x\n", "plain header") == "plain header\nx\n"
  doAssert withHeader("plain header\nx\n", "plain header") == "plain header\nx\n"
  # the ID drawer, first in the file, once
  let withDrawer = withId("#+title: t\n* Day\n", "abc")
  doAssert withDrawer == ":PROPERTIES:\n:ID:       abc\n:END:\n#+title: t\n* Day\n"
  doAssert withId(withDrawer, "other") == withDrawer
  doAssert withId(":properties:\n:id: x\n:end:\n", "y") == ":properties:\n:id: x\n:end:\n"
  doAssert withId("* Day\n", "") == "* Day\n"
  doAssert withId("", "abc") == ":PROPERTIES:\n:ID:       abc\n:END:\n"
  # a drawer under a headline is not the file's: the file gets its own
  doAssert withId("* Day\n:PROPERTIES:\n:ID: h\n:END:\n", "f").startsWith(":PROPERTIES:\n:ID:       f\n")
  # quick add with a time format that ends in a newline: the text goes under the headline
  doAssert quickEntry("*** =09:07=", "一行目\n二行目", true) == "*** =09:07=\n一行目\n二行目"
  doAssert quickEntry("*** =09:07=", "  \n", true) == "*** =09:07="
  doAssert quickEntry("*** =09:07=", "一行目", false) == "*** =09:07= 一行目"

doAssert conditionMark(3) == " ★★★ " and conditionMark(5).count("★") == 5 and conditionMark(0) == "" and conditionMark(6) == ""

# capture: under a headline's subtree, at the end, or under a headline created at the end
block:
  let tasks = "#+title: t\n* Inbox\n** TODO old\n* Tasks\n** TODO a\n   note\n* Later\ntext\n"
  var (text, at) = insertUnder(tasks, "Tasks", "** TODO new\n")
  doAssert text == "#+title: t\n* Inbox\n** TODO old\n* Tasks\n** TODO a\n   note\n** TODO new\n* Later\ntext\n"
  doAssert text[at..^1].startsWith("** TODO new")
  (text, at) = insertUnder(tasks, "", "* TODO end\n")
  doAssert text == tasks & "* TODO end\n" and at == tasks.len
  (text, at) = insertUnder("* A\nbody", "Missing", "** TODO x\n")
  doAssert text == "* A\nbody\n* Missing\n** TODO x\n"
  (text, at) = insertUnder("* Tasks\n** TODO a", "Tasks", "** TODO b\n")  # no final newline
  doAssert text == "* Tasks\n** TODO a\n** TODO b\n"
  doAssert insertUnder("", "Tasks", "** TODO x\n").text == "* Tasks\n** TODO x\n"
  doAssert fillTemplate("** TODO %? %t\n", "buy milk", tue) == "** TODO buy milk <2026-10-13 Tue>\n"
  doAssert fillTemplate("%u %U 50%%", "x", tue) == "[2026-10-13 Tue] [2026-10-13 Tue 09:04] 50%"

# agenda
block:
  let today = dateTime(2026, mOct, 16)
  doAssert parseDate("<2026-10-16 Fri 10:00 +1w>", 1).ok and activeDates("x <2026-10-16 Fri> y <2026-01-02 Sat>").len == 2
  doAssert not parseDate("<2026-13-40>", 1).ok and activeDates("[2026-10-16 Fri]").len == 0
  doAssert planning("DEADLINE: <2024-10-06 Sun> SCHEDULED: <2024-10-02 Wed>", "SCHEDULED").len == 1
  doAssert planning("DEADLINE: <2024-10-06 Sun> SCHEDULED: <2024-10-02 Wed>", "DEADLINE")[0].monthday == 6
  let doc = lines("""* Inbox
** TODO overdue task
SCHEDULED: <2026-10-13 Tue>
** TODO today task
SCHEDULED: <2026-10-16 Fri> DEADLINE: <2026-10-20 Tue>
** DONE finished
SCHEDULED: <2026-10-16 Fri>
** TODO later
SCHEDULED: <2026-10-30 Fri>
** TODO undated
** Meeting <2026-10-16 Fri 14:00>
** TODO far deadline
DEADLINE: <2026-12-01 Tue>
** TODO missed deadline
DEADLINE: <2026-10-10 Sat>""")
  setTodoKeywords(@["TODO", "NEXT", "WAITING", "|", "DONE"])
  let waiting = lines("* WAITING reply\nSCHEDULED: <2026-10-16 Fri>\n* DONE old\nSCHEDULED: <2026-10-16 Fri>")
  let w = agendaItems("/x/w.org", waiting, today)
  doAssert w.len == 1 and w[0].text == "WAITING reply"  # active keywords count, done ones do not
  setTodoKeywords(@["TODO", "DONE"])
  let items = agendaOrder(agendaItems("/x/tasks.org", doc, today))
  let rows = items.mapIt(agendaLabel(it) & " " & it.text)
  doAssert rows == @["6 d. ago: TODO missed deadline", "Sched. 3x: TODO overdue task", "Scheduled: TODO today task",
    " Meeting <2026-10-16 Fri 14:00>", "In 4 d.: TODO today task", "TODO: TODO undated"], $rows
  doAssert items[0].line == 13 and items[1].path == "/x/tasks.org"
  doAssert agendaRow(items[2]).startsWith("tasks:     Scheduled:   ")

block refile:
  let src = lines("* TODO 移動 :tag:\nbody\n*** Child\ntext\n* Keep\n")
  let dst = lines("* Parent\n** Child\n*** Deep\n**** Too deep\n* Other\n")
  let ts = refileTargets(dst)
  doAssert ts.mapIt(it.path) == @["Parent", "Parent/Child", "Parent/Child/Deep", "Other"]
  doAssert refileTargets(dst, 1).len == 2
  let moved = refileSubtree(src, dst, 0, 1)
  doAssert orgText(moved.source) == "* Keep\n"
  doAssert orgText(moved.target) == "* Parent\n** Child\n*** Deep\n**** Too deep\n*** TODO 移動 :tag:\nbody\n***** Child\ntext\n* Other\n"
  doAssert orgText(refileSubtree(src, src, 0, 4, true).source) == "* Keep\n** TODO 移動 :tag:\nbody\n**** Child\ntext\n"
  doAssert orgText(refileSubtree(src, src, 4, 0, true).source) == "* TODO 移動 :tag:\nbody\n*** Child\ntext\n** Keep\n"
  for parent in [0, 2]:
    var rejected = false
    try: discard refileSubtree(src, src, 0, parent, true)
    except ValueError: rejected = true
    doAssert rejected
  let made = ensureRefileParent(dst, "Parent/New/日本語")
  doAssert headline(made.lines[made.line]).level == 3
  doAssert orgText(made.lines).contains("** New\n*** 日本語\n* Other")
  doAssert ensureRefileParent(made.lines, "Parent/New/日本語").lines == made.lines
  doAssert orgText(refileSubtree(lines("* Last"), lines(""), 0, -1).source) == ""
  doAssert orgText(refileSubtree(lines("* Last"), lines(""), 0, -1).target) == "* Last\n"
  var ambiguous = false
  try: discard ensureRefileParent(lines("* A\n* A\n"), "A/B")
  except ValueError: ambiguous = true
  doAssert ambiguous

block priorities:
  let h = headline(rs"** TODO [#A] 日本語 :work:")
  doAssert h.priority == 'A' and h.title == "日本語" and h.tags == ":work:"
  doAssert headline(rs"* [#B] Bare").priority == 'B'
  doAssert headline(rs"* TODO [#D] Literal").priority == '\0'
  doAssert $withPriority(rs"** TODO タスク :tag:", 'C') == "** TODO [#C] タスク :tag:"
  doAssert $withPriority(rs"* TODO [#A] Task", '\0') == "* TODO Task"
  doAssert $withPriority(rs"* TODO", 'B') == "* TODO [#B]"
  doAssert $cyclePriority(rs"* Task", true) == "* [#B] Task"
  doAssert $cyclePriority(rs"* [#B] Task", true) == "* [#A] Task"
  doAssert $cyclePriority(rs"* [#A] Task", true) == "* Task"
  doAssert $cyclePriority(rs"* [#C] Task", false) == "* Task"
  doAssert $cyclePriority(rs"* Task", true, true) == "* [#C] Task"
  doAssert $cyclePriority(rs"* Task", false, true) == "* [#A] Task"
  doAssert $withTodo(rs"* TODO [#A] Task", "DONE") == "* DONE [#A] Task"
  doAssert refileTargets(lines("* TODO [#A] Parent\n** Child"))[1].path == "Parent/Child"

block superAgenda:
  setTodoKeywords(@["TODO", "NEXT", "WAITING", "|", "DONE"])
  let items = agendaItems("tasks.org", lines("* NEXT [#A] First :game:\n* NEXT Second\n* TODO Today\nSCHEDULED: <2026-10-07 Wed>\n* TODO Game :game:\n* TODO Not a game :games:\n* Plain <2026-10-07 Wed>"), day)
  let groups = @[
    AgendaGroup(name: "A", priority: 'A'), AgendaGroup(name: "Next", todo: "NEXT"),
    AgendaGroup(name: "Today", scheduledToday: true), AgendaGroup(name: "Game", tag: "game"),
    AgendaGroup(name: "Inbox", todo: "TODO")]
  let sections = groupAgenda(items, groups)
  doAssert sections.mapIt(it.name) == @["A", "Next", "Today", "Game", "Inbox", "その他"]
  doAssert sections.allIt(it.items.len == 1)
  doAssert sections[0].items[0].line == 0 and sections[4].items[0].line == 5
  doAssert groupAgenda(items, @[])[0].items == items
  doAssert groupAgenda(@[], groups).len == 0
  doAssert groupAgenda(items, @[AgendaGroup(name: "Default", priority: 'B')])[0].items.len == 5
  setTodoKeywords(@["TODO", "DONE"])

block modern:
  setTodoKeywords(@["TODO", "NEXT", "WAITING", "|", "DONE"])
  let text = lines("* NEXT 日本語\n- [ ] one\n  + [X] two\n1. [-] three\n#+BeGiN_sRc nim :results output\n- [X] literal\n* TODO literal\n#+EnD_sRc\n#+begin_example\n- [ ] literal\n#+end_example\n* DONE end")
  let before = orgText(text)
  let spans = modernDecorations(text)
  doAssert spans[0][0].kind == odTodo and spans[0][0].keyword == "NEXT"
  doAssert spans[1].len == 2 and $spans[1][0].text == "•" and $spans[1][1].text == "□  "
  doAssert spans[2][0].first == 2 and $spans[2][1].text == "✓  "
  doAssert spans[3].len == 1 and $spans[3][0].text == "■  "
  doAssert ($spans[4][0].text).startsWith("─ nim ─")
  doAssert spans[5].len == 0 and spans[6].len == 0 and spans[9].len == 0
  doAssert spans[7][0].kind == odBlock and not ($spans[7][0].text).contains("end_src")
  doAssert spans[11][0].keyword == "DONE"
  for row in spans:
    for span in row: doAssert span.text.len == span.last - span.first
  doAssert orgText(text) == before
  doAssert modernDecorations(lines("#+begin_srcfoo\n- [ ] literal\n#+end_srcfoo"))[1].len == 0
  doAssert modernDecorations(lines("- [q] not a box"))[0].len == 1
  setTodoKeywords(@["TODO", "DONE"])

block planningDates:
  let today = dateTime(2026, mNov, 5, 23, 30)
  doAssert readOrgDate("", today).format("yyyy-MM-dd HH:mm") == "2026-11-05 00:00"
  doAssert readOrgDate("+3", today).format("yyyy-MM-dd") == "2026-11-08"
  doAssert readOrgDate("fri", today).format("yyyy-MM-dd") == "2026-11-06"
  doAssert readOrgDate("thu", today).format("yyyy-MM-dd") == "2026-11-05"
  doAssert readOrgDate("2026-11-10", today).format("ddd") == "Tue"
  doAssert readOrgDate("+3", dateTime(2026, mDec, 30)).format("yyyy-MM-dd") == "2027-01-02"
  for bad in ["2026-02-29", "2026-04-31", "2026-13-01", "2026-00-00", "tomorrow", "+abc"]:
    var rejected = false
    try: discard readOrgDate(bad, today)
    except ValueError: rejected = true
    doAssert rejected, bad
  let src = lines("* TODO Task\n:PROPERTIES:\n:ID: abc\n:END:\nBody\n* Next\n")
  let scheduled = withPlanning(src, 0, "SCHEDULED", readOrgDate("2026-11-10", today))
  doAssert orgText(scheduled).startsWith("* TODO Task\nSCHEDULED: <2026-11-10 Tue>\n:PROPERTIES:")
  let both = withPlanning(scheduled, 0, "DEADLINE", readOrgDate("+3", today))
  doAssert $both[1] == "SCHEDULED: <2026-11-10 Tue> DEADLINE: <2026-11-08 Sun>"
  let updated = withPlanning(both, 0, "SCHEDULED", today)
  doAssert $updated[1] == "SCHEDULED: <2026-11-05 Thu> DEADLINE: <2026-11-08 Sun>"
  doAssert updated.len == both.len and updated[2..^1] == src[1..^1]
  doAssert $withPlanning(lines("* DONE Task\nCLOSED: [2026-11-04 Wed]"), 0, "DEADLINE", today)[1] ==
    "CLOSED: [2026-11-04 Wed] DEADLINE: <2026-11-05 Thu>"

block archival:
  let time = dateTime(2026, mNov, 5, 10, 20)
  let src = lines("* Parent\n** DONE [#A] 日本語 :tag:\nSCHEDULED: <2026-11-05 Thu>\n:PROPERTIES:\n:ID: keep\n:ARCHIVE_TIME: old\n:END:\nBody\n*** DONE Child\n** TODO Keep\n* DONE Last\n")
  let archived = archiveSubtree(src, 1, "/tmp/tasks.org", time)
  let text = orgText(archived)
  doAssert text.startsWith("* DONE [#A] 日本語 :tag:\nSCHEDULED: <2026-11-05 Thu>\n:PROPERTIES:")
  doAssert text.contains(":ID: keep\n") and text.count(":PROPERTIES:") == 1
  doAssert text.count(":ARCHIVE_TIME:") == 1 and text.contains(":ARCHIVE_TIME: 2026-11-05 Thu 10:20")
  doAssert text.contains(":ARCHIVE_OLPATH: Parent\n") and text.contains(":ARCHIVE_TODO: DONE\n")
  doAssert text.contains(":ARCHIVE_FILE: /tmp/tasks.org\n") and text.endsWith("** DONE Child")
  doAssert doneSubtrees(src) == @[1, 10]
  let all = archiveTrees(src, lines("#+title: Archive\n* Older\n"), doneSubtrees(src), "/tmp/tasks.org", time)
  doAssert all.count == 2 and orgText(all.source) == "* Parent\n** TODO Keep\n"
  doAssert orgText(all.archive).startsWith("#+title: Archive\n* Older\n* DONE [#A]")
  doAssert orgText(all.archive).count("** DONE Child") == 1
  doAssert orgText(all.archive).contains(":ARCHIVE_OLPATH: \n")
  doAssert archiveTrees(src, lines(""), @[1, 8, 10], "a.org", time).count == 2
  doAssert archiveTrees(src, lines(""), @[], "a.org", time).source == src
  doAssert orgText(archiveSubtree(lines("* No TODO"), 0, "a.org", time)).contains(":ARCHIVE_TODO: \n")
  var malformed = false
  try: discard archiveSubtree(lines("* DONE Task\n:PROPERTIES:\n:ID: broken"), 0, "a.org", time)
  except ValueError: malformed = true
  doAssert malformed
