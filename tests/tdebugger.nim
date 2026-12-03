{.define: headless.}
import std/[os, osproc, tempfiles, strutils, tables, times, json]
import ../src/[core, buffer, render, lisp, dap]
import ../src/ext/debugger

proc eval(s: string) = discard interp.evalString(s, "<debugger-test>")
template waitFor(cond: untyped) =
  block:
    let deadline = epochTime() + 20
    while not cond and epochTime() < deadline:
      discard dapPoll()
      sleep(10)
    doAssert cond, astToStr(cond) & " " & dapClient.lastError

renderer = Renderer(frameCols: 100, frameRows: 40)
layoutPanes()
eval(defaultBindings)
let oldKeys = keymap
for source in defaults: eval(source)
for key, value in oldKeys: doAssert keymap[key] == value
for suffix in ["a", "b", "c", "n", "i", "o", "q"]: doAssert "C-c d " & suffix in keymap
let real = getEnv("DARGER_TEST_GODOT_PROJECT")
let tree = if real.len > 0: real else: createTempDir("darger-debugger-", "")
let path = tree / "main.gd"
if real.len == 0: writeFile(path, "extends Node\n\nfunc _ready():\n    var speed = 200\n    speed += 1\n    print(speed)\n")
when defined(dapUiOnly):
  visit(path)
  let source = b
  b.cursor = (4, 0)
  eval("(dap-toggle-breakpoint)")
  gutterMarkers.insert(proc(buf: Buffer, line: int): int8 = 2, 0)
  doAssert gutterMark(source, 4) == 4 and gutterMark(source, 3) == 2
  switchTo(newBuffer("unrelated"))
  dapClient = DapClient(state: dsStopped, root: tree, where: (path, 4),
    frames: @[Frame(name: "_ready", path: path, line: 4)],
    scopes: @[Scope(name: "Locals", vars: @[Variable(name: "speed", value: "200", typ: "int")])])
  dapSync()
  doAssert b == source and b.cursor.line == 4
  doAssert dapBuffer.isReadOnly and "speed = 200  (int)" in dapBuffer.text
  doAssert bandProviders[^1](source)[4] == 5
  doAssert layout.leaves.len == 2
  switchTo(dapBuffer)
  let before = b.text
  discard runCommand("newline")
  doAssert b.text == before and echoLine == "Buffer is read-only"
  b.cursor = (1, 0)
  discard interp.call(localKeys[b]["enter"], @[])
  doAssert b == source and b.cursor.line == 4
  dapClient.state = dsRunning
  dapClient.where = ("", -1)
  dapSync()
  doAssert bandProviders[^1](source).len == 0
  dapClient.state = dsStopped
  dapClient.where = (path, 5)
  dapSync()
  doAssert b.cursor.line == 5 and bandProviders[^1](source)[5] == 5
  dapClient.where = (tree / "missing.gd", 1)
  dapSync()
  doAssert "DAP source not found" in echoLine
  dapClient.state = dsClosed
  dapSync()
  doAssert "DAP:closed" in modeLineHook()
  doAssert bandProviders[^1](source).len == 0
  echo "Offline debugger UI checks passed (no protocol round trip)"
  quit(0)

var server: Process
try:
  let port = if real.len > 0: 6006 else: 22000 + getCurrentProcessId() mod 20000
  if real.len == 0:
    server = startProcess(findExe("python3"), args = @[currentSourcePath().parentDir / "fake_dap.py", "--tcp", $port, "--reject-attach"])
    sleep(200)
  eval("(dap-adapter \"GDScript\" \"tcp://127.0.0.1:" & $port & "\")")
  visit(path)
  let source = b
  b.cursor = (4, 0)
  eval("(dap-toggle-breakpoint)")
  gutterMarkers.add proc(buf: Buffer, line: int): int8 = 2
  doAssert gutterMark(source, 4) == 4 and gutterMark(source, 3) == 2
  eval("(dap-attach)")
  doAssert dapClient.state != dsFailed, dapClient.lastError
  waitFor(dapClient.state == dsStopped and dapClient.scopes.len > 0 and dapClient.scopes[0].vars.len > 0)
  doAssert b == source and b.cursor.line == 4
  doAssert dapBuffer.isReadOnly and "#0 " in dapBuffer.text
  doAssert "speed = " in dapBuffer.text, dapBuffer.text
  doAssert bandProviders[^1](source)[4] == 5
  doAssert "DAP:stopped" in modeLineHook()
  echo "Stopped at ", b.path, ":", b.cursor.line + 1, "\n", dapBuffer.text
  if real.len == 0:
    var commands: JsonNode
    dapClient.request("fake/commands", newJObject(), proc(body: JsonNode, error: string) =
      doAssert error.len == 0
      commands = body{"commands"})
    waitFor(commands != nil)
    doAssert commands[1]{"command"}.getStr == "attach"
    doAssert commands[2]{"command"}.getStr == "launch"
    doAssert commands[3]{"command"}.getStr == "setBreakpoints"
    doAssert commands[3]{"arguments", "breakpoints"}[0]{"line"}.getInt == 5
    doAssert commands[3]{"arguments", "source", "name"}.getStr == "main.gd"
    doAssert commands[3]{"arguments", "source", "checksums"}.kind == JArray
    eval("(dap-toggle-breakpoint)")
    commands = nil
    dapClient.request("fake/commands", newJObject(), proc(body: JsonNode, error: string) =
      commands = body{"commands"})
    waitFor(commands != nil)
    doAssert commands[^2]{"command"}.getStr == "setBreakpoints"
    doAssert commands[^2]{"arguments", "breakpoints"}.len == 0
    doAssert gutterMark(source, 4) == 2
    dapClient.request("fake/output", newJObject())
    waitFor("hello" in dapBuffer.text)
    switchTo(dapBuffer)
    let before = b.text
    discard runCommand("newline")
    doAssert b.text == before and echoLine == "Buffer is read-only"
    b.cursor = (1, 0)
    discard interp.call(localKeys[b]["enter"], @[])
    doAssert b == source and b.cursor.line == 4
  eval("(dap-next)")
  waitFor(dapClient.where.line == 5 and "speed = " in dapBuffer.text)
  doAssert b == source and b.cursor.line == 5
  doAssert bandProviders[^1](source)[5] == 5
  echo "Next at ", b.cursor.line + 1, "\n", dapBuffer.text
  eval("(dap-disconnect)")
  doAssert dapClient.state == dsClosed and bandProviders[^1](source).len == 0
  doAssert "DAP:closed" in dapBuffer.text
  echo "Debugger UI checks passed"
finally:
  shutdown(dapClient)
  if server != nil:
    if server.running: server.terminate()
    discard server.waitForExit(1000)
    server.close()
