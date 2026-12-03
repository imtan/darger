import std/[os, osproc, json, strutils, times, tables]
import ../src/dap

let started = epochTime()
let deadline = started + 5
let fake = currentSourcePath().parentDir / "fake_dap.py"
var port = 20001 + getCurrentProcessId() mod 20000

template waitUntil(c: DapClient, cond: untyped) =
  while not cond and epochTime() < deadline:
    let changed = c.poll()
    if cond: doAssert changed
    else: sleep(5)
  doAssert cond, astToStr(cond) & ": " & c.lastError

proc connect(options: seq[string] = @[]): (DapClient, Process) =
  inc port
  let server = startProcess(findExe("python3"), args = @[fake, "--tcp", $port] & options)
  var c: DapClient
  while epochTime() < deadline:
    c = newDapClient("tcp://127.0.0.1:" & $port, getTempDir(), "test-" & $port)
    if c.state == dsIdle: break
    if not server.running: break
    c.shutdown()
    sleep(10)
  if c == nil or c.state != dsIdle:
    let error = if c == nil: "Adapter did not start" else: c.lastError
    if c != nil: c.shutdown()
    if server.running: server.terminate()
    discard server.waitForExit(500)
    server.close()
    doAssert false, "Fake adapter connection failed: " & error
  (c, server)

proc finish(c: DapClient, server: Process) =
  c.shutdown()
  doAssert c.state == dsClosed
  if server.running: server.terminate()
  discard server.waitForExit(500)
  server.close()

proc ask(c: DapClient, command: string): JsonNode =
  var answered = false
  var response: JsonNode
  c.request(command, newJObject(), proc(body: JsonNode, error: string) =
    doAssert error == "", error
    response = body
    answered = true)
  c.waitUntil(answered)
  response

proc ready(c: DapClient): bool =
  c.state == dsStopped and c.scopes.len == 2 and
    c.scopes[0].vars.len == 2 and c.scopes[1].vars.len == 1

let path = getTempDir() / "player.gd"
let other = getTempDir() / "other.gd"
let points = {path: @[9, 19], other: @[4]}.toTable

if findExe("python3").len == 0:
  echo "note: python3 not found; live DAP round trips skipped"
else:
  for options in [newSeq[string](), @["--late-initialized"], @["--reject-attach"],
                  @["--reject-attach", "--late-initialized"]]:
    let (c, server) = connect(options)
    try:
      doAssert c.where.line == -1 and c.threadId == 1
      doAssert fileExists(c.logPath) and c.logPath.endsWith("-" & $getCurrentProcessId() & ".log")
      let launchArgs = %*{"project": getTempDir()}
      c.start({path: @[0]}.toTable, launchArgs = launchArgs)
      # Changes during startup must be included in the initial batch.
      c.setBreakpoints(path, points[path])
      c.setBreakpoints(other, points[other])
      c.waitUntil(c.ready)
      doAssert c.capabilities{"supportsConfigurationDoneRequest"}.getBool
      let commands = c.ask("fake/commands"){"commands"}.getElems
      doAssert commands[0]{"command"}.getStr == "initialize"
      let init = commands[0]{"arguments"}
      doAssert init{"linesStartAt1"}.getBool and init{"columnsStartAt1"}.getBool
      doAssert init{"supportsVariableType"}.getBool and init{"pathFormat"}.getStr == "path"
      doAssert init{"clientID"}.getStr == "darger" and init{"adapterID"}.getStr == "darger"
      doAssert commands[1]{"command"}.getStr == "attach" and commands[1]{"arguments"}.len == 0
      let first = if "--reject-attach" in options: 3 else: 2
      if first == 3:
        doAssert commands[2]{"command"}.getStr == "launch"
        doAssert commands[2]{"arguments"} == launchArgs
      var seen: Table[string, int]
      for i in first..first+1:
        let cmd = commands[i]
        doAssert cmd{"command"}.getStr == "setBreakpoints"
        let args = cmd{"arguments"}
        let file = args{"source", "path"}.getStr
        seen[file] = seen.getOrDefault(file) + 1
        var lines: seq[int]
        for p in args{"breakpoints"}.getElems: lines.add p{"line"}.getInt
        doAssert lines == (if file == path: @[10, 20] else: @[5])
      doAssert seen[path] == 1 and seen[other] == 1
      var names: seq[string]
      for i in first+2..<commands.len: names.add commands[i]{"command"}.getStr
      doAssert names == @["configurationDone", "stackTrace", "scopes", "variables", "variables", "fake/commands"]
      let stoppedPath = commands[first]{"arguments", "source", "path"}.getStr
      doAssert c.where == (stoppedPath, points[stoppedPath][0])
      doAssert c.frames.len == 2 and c.frames[0].name == "_process" and c.frames[1].line == 0
      doAssert c.stopReason == "breakpoint" and c.threadId == 1
      doAssert c.scopes[0].name == "Locals" and c.scopes[1].name == "Members"
      doAssert c.scopes[0].vars == @[Variable(name: "speed", value: "200", typ: "float"),
        Variable(name: "dir", value: "(1, 0)", typ: "Vector2")]
      doAssert c.scopes[1].vars == @[Variable(name: "hp", value: "3", typ: "int")]
      let line = c.where.line
      c.next()
      c.waitUntil(c.ready and c.where.line == line + 1)
      doAssert c.stopReason == "step"
      c.setBreakpoints(path, @[29])
      let updated = c.ask("fake/commands"){"commands"}.getElems
      doAssert updated[^2]{"command"}.getStr == "setBreakpoints"
      doAssert updated[^2]{"arguments", "breakpoints"}[0]{"line"}.getInt == 30
      for (command, expected) in [("unknown", "Unrecognized request: unknown"),
          ("fake/error-format", "Format error"), ("fake/error-empty", "fake/error-empty failed")]:
        var error = ""
        c.request(command, newJObject(), proc(body: JsonNode, why: string) = error = why)
        c.waitUntil(error.len > 0)
        doAssert error == expected and c.lastError == expected
        doAssert c.state == dsStopped
      discard c.ask("fake/output")
      doAssert c.output == @["[stdout] hello"]
      c.flushLog()
      doAssert "hello" in readFile(c.logPath)
      c.continueRun()
      c.waitUntil(c.state == dsClosed)
      doAssert c.frames.len == 0 and c.scopes.len == 0 and c.where.line == -1
    finally: finish(c, server)

  block:
    let (c, server) = connect(@["--reject-attach"])
    try:
      c.start(points)
      c.waitUntil(c.state == dsFailed)
      doAssert c.lastError == "Not running"
    finally: finish(c, server)

  block:
    let (c, server) = connect()
    try:
      c.start(initTable[string, seq[int]](), attach = false)
      c.waitUntil(c.state == dsRunning)
      let commands = c.ask("fake/commands"){"commands"}
      doAssert commands[1]{"command"}.getStr == "launch"
      c.shutdown()
      doAssert c.state == dsClosed
      c.flushLog()
      doAssert "disconnect" in readFile(c.logPath)
    finally: finish(c, server)

  block:
    let (c, server) = connect()
    try:
      c.start(points)
      c.waitUntil(c.ready)
      var errors: seq[string]
      for i in 0..<2:
        c.request("fake/hang", newJObject(), proc(body: JsonNode, error: string) = errors.add error)
      server.terminate()
      c.waitUntil(c.state == dsFailed)
      doAssert c.lastError == "Connection closed"
      doAssert errors == @["Connection closed", "Connection closed"]
    finally: finish(c, server)

for command in ["tcp://127.0.0.1:1", "stdio", "tcp://127.0.0.1:70000"]:
  let c = newDapClient(command, getTempDir(), "test-refused")
  doAssert c.state == dsFailed
  c.shutdown()
  doAssert c.state == dsClosed

doAssert epochTime() - started < 5
echo "All dap checks passed"
