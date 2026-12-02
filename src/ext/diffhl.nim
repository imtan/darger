## Diff-hl: HEAD against live buffers; the renderer only asks for a line mark.
import std/[tables, times, strutils]
import ../[core, buffer, buffers, lisp, render, remote]
import diffhlstate
from langserver import wrapCells

type Entry = object
  path: string
  version, generation: int
  marks: DiffMarks

var
  heads: Table[string, HeadCache]
  entries: Table[Buffer, Entry]
  popup: seq[string]
  popupBuf: Buffer
  popupPoint: Point
  popupVersion, popupTop: int
  wasEnabled = true

proc enabled(): bool =
  "diff-hl-mode" notin interp.env.values or interp.env.values["diff-hl-mode"].kind != vNil

proc refresh(buf: Buffer) =
  if not enabled() or buf.path.len == 0 or isRemote(buf.path): return
  if buf.path notin heads: heads[buf.path] = HeadCache()
  let head = heads[buf.path]
  if buf in entries and entries[buf].path == buf.path and
      entries[buf].version == buf.version and entries[buf].generation == head.generation: return
  var entry = Entry(path: buf.path, version: buf.version, generation: head.generation)
  if head.available and buf.lines.len <= 20000: entry.marks = lineMarks(head.text, buf.text)
  entries[buf] = entry

gutterMarkers.add proc(buf: Buffer, line: int): int8 =
  if enabled() and buf in entries and entries[buf].path == buf.path:
    let marks = entries[buf].marks.marks
    if line >= 0 and line < marks.len: return marks[line]
  0

tickHooks.add proc(): bool =
  let active = enabled()
  result = active != wasEnabled
  wasEnabled = active
  if not active:
    for head in heads.mvalues: head.close()
    heads.clear()
    entries.clear()
    return
  let now = epochTime()
  for slot in reg.slots:
    let buf = slot.buf
    if buf.path.len == 0 or isRemote(buf.path): continue
    if buf.path notin heads: heads[buf.path] = HeadCache()
    if heads[buf.path].update(buf.path, now): result = true
    if buf notin entries or entries[buf].version != buf.version: result = true
    refresh(buf)

killHooks.add proc(buf: Buffer) =
  entries.del buf
  # Other visitors to the same path can keep the shared HEAD cache.
  for slot in reg.slots:
    if slot.buf != buf and slot.buf.path == buf.path: return
  if buf.path in heads:
    heads[buf.path].close()
    heads.del buf.path

exitHooks.add proc() =
  for head in heads.mvalues: head.close()

proc moveHunk(forward: bool) =
  refresh(b)
  if enabled() and b in entries:
    let starts = entries[b].marks.starts
    if forward:
      for line in starts:
        if line > b.cursor.line:
          b.cursor = (line, 0)
          b.goal = -1
          return
    else:
      for i in countdown(starts.high, 0):
        if starts[i] < b.cursor.line:
          b.cursor = (starts[i], 0)
          b.goal = -1
          return
  echoLine = if forward: "No next diff-hl hunk" else: "No previous diff-hl hunk"

proc closePopup() =
  popup = @[]
  popupBuf = nil

let previousBox = boxHook
boxHook = proc(): CursorBox =
  if popup.len > 0 and (not enabled() or mode.len > 0 or b != popupBuf or
      b.version != popupVersion or b.cursor != popupPoint): closePopup()
  if popup.len > 0:
    return CursorBox(lines: popup, selected: -1, top: popupTop, maxRows: 12,
      line: popupPoint.line, cell: b.cellCol(popupPoint))
  if previousBox != nil: return previousBox()

keyFilters.add proc(key: string): bool =
  if popup.len == 0: return false
  if mode.len > 0 or b != popupBuf or b.version != popupVersion:
    closePopup()
    return false
  let shown = max(1, renderer.boxRows(popup.len, 12, popupPoint.line - renderer.top))
  let bottom = max(0, popup.len - shown)
  case key
  of "q", "C-g", "escape", "enter", "C-m", "C-j": closePopup()
  of "C-n", "down": popupTop = min(popupTop + 1, bottom)
  of "C-p", "up": popupTop = max(popupTop - 1, 0)
  of "C-v", "pagedown": popupTop = min(popupTop + max(1, shown - 1), bottom)
  of "M-v", "pageup": popupTop = max(0, popupTop - max(1, shown - 1))
  else:
    closePopup()
    return false
  true

interp.defPrimitive("diff-hl-next-hunk", proc(args: seq[Value]): Value =
  args.arity(0, 0)
  moveHunk(true)
  nilValue())
interp.defPrimitive("diff-hl-previous-hunk", proc(args: seq[Value]): Value =
  args.arity(0, 0)
  moveHunk(false)
  nilValue())
interp.defPrimitive("diff-hl-show-hunk", proc(args: seq[Value]): Value =
  args.arity(0, 0)
  refresh(b)
  if enabled() and b in entries:
    let marks = entries[b].marks
    for i, first in marks.starts:
      if b.cursor.line in first..marks.ends[i]:
        popup = @[]
        for line in marks.unifiedHunk(i).splitLines:
          popup.add wrapCells(line, clamp(renderer.cols - 2, 10, 60))
        popupBuf = b
        popupPoint = b.cursor
        popupVersion = b.version
        popupTop = 0
        echoLine = "HEAD diff  q:close  C-n/C-p:scroll"
        return nilValue()
  echoLine = "No diff-hl hunk at point"
  nilValue())
# Lisp has one namespace: the mode variable would overwrite a primitive of the
# same name. Extend M-x's existing prompt, keeping setq and the core unchanged.
let previousExecute = prompts["execute"].onAccept
let previousCommands = prompts["execute"].candidates
prompts["execute"].candidates = proc(): seq[string] =
  result = previousCommands()
  result.add "diff-hl-mode"
prompts["execute"].onAccept = proc(value: string): bool =
  if value != "diff-hl-mode": return previousExecute(value)
  let active = not enabled()
  interp.env.values["diff-hl-mode"] = if active: Value(kind: vTrue) else: nilValue()
  echoLine = if active: "Diff-hl on" else: "Diff-hl off"
  true

defaults.add """
(setq diff-hl-mode t)
(global-set-key "C-x v ]" 'diff-hl-next-hunk)
(global-set-key "C-x v [" 'diff-hl-previous-hunk)
(global-set-key "C-x v =" 'diff-hl-show-hunk)
"""
