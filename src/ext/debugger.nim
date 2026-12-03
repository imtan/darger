## DAP's UI: one session, persistent file/line breakpoints and an ordinary list buffer.
import std/[os, tables, strutils, unicode, json, algorithm]
import ../[core, buffer, buffers, render, lisp, dap, remote]
from ../lsp import rootOf

var
  dapClient*: DapClient
  dapBuffer*: Buffer
  breakpoints*: Table[string, seq[int]]
  adapters = {"GDScript": "tcp://127.0.0.1:6006", "Ruby": "tcp://127.0.0.1:12345"}.toTable
  followed = (path: "", line: -1)
  reportedError = ""
  stopVersion = -1

proc status(): string =
  if dapClient == nil: return "idle"
  case dapClient.state
  of dsIdle: "idle"
  of dsStarting: "starting"
  of dsRunning: "running"
  of dsStopped: "stopped"
  of dsFailed: "failed"
  of dsClosed: "closed"

proc sourcePath(path: string): string =
  if path.startsWith("res://") and dapClient != nil: dapClient.root / path[6..^1]
  else: path

proc goTo(path: string, line: int) =
  let path = sourcePath(path)
  if not fileExists(path):
    echoLine = "DAP source not found: " & path
    return
  if b == dapBuffer and layout.leaves.len > 1: selectPane(otherPaneFor())
  try:
    visit(path)
    b.cursor = (clamp(line, 0, b.lines.high), 0)
    b.goal = -1
    renderer.top = max(0, b.cursor.line - max(1, renderer.rows) div 2)
  except CatchableError as e: echoLine = e.msg

proc refresh() =
  if dapClient == nil: return
  var text = "DAP:" & status() & "  Enter: frame  n/p: move  q: source\n"
  for i, frame in dapClient.frames:
    text.add "#" & $i & " " & frame.name & "  " & frame.path & ":" & $(frame.line + 1) & "\n"
  for scope in dapClient.scopes:
    text.add "\n" & scope.name & "\n"
    for v in scope.vars:
      # One row per variable: long values (arrays, inspected objects) are cut.
      var value = v.value.replace("\n", " ")
      if value.runeLen > 200: value = value.runeSubStr(0, 200) & "…"
      text.add v.name & " = " & value & "  (" & v.typ & ")\n"
  if dapClient.lastError.len > 0: text.add "\n" & dapClient.lastError & "\n"
  if dapClient.output.len > 0: text.add "\nOutput\n" & dapClient.output.join("\n") & "\n"
  if dapBuffer == nil:
    dapBuffer = newBuffer("")
    reg.add(dapBuffer, "*dap*")
    dapBuffer.setReadOnly(true)
    for key in ["enter", "C-m", "C-j", "n", "p", "q"]:
      dapBuffer.setLocalKey(key, interp.evalString("(lambda () (dap-list-key \"" & key & "\"))", "<dap>"))
  if dapBuffer.text != text:
    let point = dapBuffer.cursor
    dapBuffer.splice(0, dapBuffer.text.runeLen, text)
    dapBuffer.cursor = (min(point.line, dapBuffer.lines.high), 0)
    dapBuffer.modified = false

proc showList() =
  for p in layout.leaves:
    if p.buf == dapBuffer: return
  let keep = pane
  splitPane(true)
  let other = layout.next(pane, 1)
  if other != keep:
    selectPane(other)
    switchTo(dapBuffer)
    selectPane(keep)

proc dapSync*() =
  ## Reflect the current protocol snapshot in buffers and panes.
  if dapClient == nil: return
  refresh()
  if dapClient.state == dsStopped and dapClient.where.path.len > 0:
    if followed != dapClient.where or stopVersion != dapClient.stopVersion:
      stopVersion = dapClient.stopVersion
      followed = dapClient.where
      goTo(followed.path, followed.line)
      showList()
  else: followed = ("", -1)
  if dapClient.lastError.len > 0 and reportedError != dapClient.lastError:
    reportedError = dapClient.lastError
    echoLine = "DAP: " & reportedError & " (M-x dap-log)"

proc dapPoll*(): bool =
  if dapClient == nil: return false
  result = dapClient.poll()
  if result: dapSync()

gutterMarkers.add proc(buf: Buffer, line: int): int8 =
  if line in breakpoints.getOrDefault(buf.path): 4'i8 else: 0'i8
bandProviders.add proc(buf: Buffer): seq[int8] =
  if dapClient != nil and dapClient.state == dsStopped and
      buf.path == sourcePath(dapClient.where.path) and dapClient.where.line in 0..<buf.lines.len:
    result = newSeq[int8](buf.lines.len)
    result[dapClient.where.line] = 5
let previousModeLine = modeLineHook
modeLineHook = proc(): string =
  if previousModeLine != nil: result = previousModeLine()
  if dapClient != nil: result.add " DAP:" & status()
tickHooks.add dapPoll
exitHooks.add proc() = shutdown(dapClient)
killHooks.add proc(buf: Buffer) =
  if buf == dapBuffer: dapBuffer = nil

interp.defPrimitive("dap-adapter", proc(args: seq[Value]): Value =
  args.arity(2, 2)
  adapters[args[0].asString] = args[1].asString
  args[1])
argCommands.add "dap-adapter"

interp.defPrimitive("dap-list-key", proc(args: seq[Value]): Value =
  args.arity(1, 1)
  if b != dapBuffer: return nilValue()
  case args[0].asString
  of "n", "p":
    b.cursor = (clamp(b.cursor.line + (if args[0].asString == "n": 1 else: -1), 0, b.lines.high), 0)
  of "q":
    if layout.leaves.len > 1: selectPane(otherPaneFor())
    else: discard interp.evalString("(previous-buffer)", "<dap>")
  else:
    let i = b.cursor.line - 1
    if dapClient != nil and i in 0..<dapClient.frames.len:
      let frame = dapClient.frames[i]
      goTo(frame.path, frame.line)
  nilValue())

interp.defPrimitive("dap-attach", proc(args: seq[Value]): Value =
  args.arity(0, 0)
  let name = lang.name
  if isRemote(b.path) or name notin adapters:
    echoLine = "No DAP adapter for " & name
    return nilValue()
  if dapClient != nil and dapClient.state notin {dsClosed, dsFailed}:
    echoLine = "DAP already connected (M-x dap-disconnect)"
    return nilValue()
  shutdown(dapClient)
  followed = ("", -1)
  reportedError = ""
  var root = rootOf(b.path)
  if name == "GDScript":
    var dir = parentDir(b.path)
    while dir.len > 0:
      if fileExists(dir / "project.godot"):
        root = dir
        break
      let up = parentDir(dir)
      if up == dir: break
      dir = up
  dapClient = newDapClient(adapters[name], root, name)
  dapClient.start(breakpoints, launchArgs = (if name == "GDScript": newJObject() else: nil),
    attachArgs = (if name == "Ruby": %*{"localfs": true} else: nil))
  refresh()
  showList()
  echoLine = if dapClient.state == dsFailed: "DAP: " & dapClient.lastError else: "DAP connecting"
  nilValue())

interp.defPrimitive("dap-toggle-breakpoint", proc(args: seq[Value]): Value =
  args.arity(0, 0)
  if b.path.len == 0 or isRemote(b.path):
    echoLine = "DAP breakpoints require a local file"
    return nilValue()
  var lines = breakpoints.getOrDefault(b.path)
  let i = lines.find(b.cursor.line)
  if i >= 0: lines.delete(i)
  else: lines.add b.cursor.line
  lines.sort()
  breakpoints[b.path] = lines
  if dapClient != nil: dapClient.setBreakpoints(b.path, lines)
  nilValue())

for command in ["continue", "next", "step-in", "step-out", "disconnect", "log"]:
  closureScope:
    let command = command
    interp.defPrimitive("dap-" & command, proc(args: seq[Value]): Value =
      args.arity(0, 0)
      if dapClient == nil:
        echoLine = "No DAP session"
      elif command == "disconnect":
        dapClient.shutdown()
        followed = ("", -1)
        refresh()
      elif command == "log":
        dapClient.flushLog()
        if fileExists(dapClient.logPath):
          visit(dapClient.logPath)
          b.cursor = (b.lines.high, 0)
      elif dapClient.state != dsStopped: echoLine = "DAP is not stopped"
      else:
        case command
        of "continue": dapClient.continueRun()
        of "next": dapClient.next()
        of "step-in": dapClient.stepIn()
        of "step-out": dapClient.stepOut()
        else: discard
      nilValue())

defaults.add """
(global-set-key "C-c d a" 'dap-attach)
(global-set-key "C-c d b" 'dap-toggle-breakpoint)
(global-set-key "C-c d c" 'dap-continue)
(global-set-key "C-c d n" 'dap-next)
(global-set-key "C-c d i" 'dap-step-in)
(global-set-key "C-c d o" 'dap-step-out)
(global-set-key "C-c d q" 'dap-disconnect)
"""
