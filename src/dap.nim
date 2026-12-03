## Debug Adapter Protocol over TCP, polled by the editor without a UI.
import std/[os, json, tables, strutils, net, nativesockets, times]
from lsp import frame, takeFrames, connectTcp, wouldBlock, drainSocket

type
  DapState* = enum dsIdle, dsStarting, dsRunning, dsStopped, dsFailed, dsClosed
  DapCallback* = proc(body: JsonNode, error: string) {.closure.}
  Frame* = object
    id*: int
    name*, path*: string
    line*: int
  Variable* = object
    name*, value*, typ*: string
  Scope* = object
    name*: string
    variablesReference*: int
    vars*: seq[Variable]
  DapClient* = ref object
    command*, root*: string
    state*: DapState
    lastError*: string
    capabilities*: JsonNode
    threadId*: int
    frames*: seq[Frame]
    where*: tuple[path: string, line: int]
    scopes*: seq[Scope]
    output*: seq[string]
    stopReason*, logPath*: string
    socket: Socket
    inbuf, outbuf: string
    nextSeq: int
    pending: Table[int, DapCallback]
    initialized, attached, configured: bool
    breakpoints: Table[string, seq[int]]
    aliases: Table[string, string]  # real path sent -> the editor's path for it
    retries: seq[tuple[at: float, index, generation, attempt: int]]
    generation: int
    log: File

const logCap = 4 shl 20

proc logLine(c: DapClient, s: string) =
  if c.log == nil: return
  try:
    if c.log.getFilePos > logCap:
      c.log.close()
      c.log = nil
      c.log = open(c.logPath, fmWrite)
      c.log.write("(log truncated)\n")
    c.log.write(s & "\n")
    c.log.flushFile()
  except IOError: discard

proc flushLog*(c: DapClient) =
  if c != nil and c.log != nil: c.log.flushFile()

proc stopVersion*(c: DapClient): int = c.generation

proc clearStop(c: DapClient) =
  inc c.generation
  c.frames.setLen(0)
  c.scopes.setLen(0)
  c.where = ("", -1)

proc close(c: DapClient, state: DapState, error: string) =
  c.state = state
  c.outbuf = ""
  if c.socket != nil:
    c.socket.close()
    c.socket = nil
  c.clearStop()
  let waiting = c.pending
  c.pending.clear()
  for cb in waiting.values:
    if cb != nil: cb(newJNull(), error)

proc fail(c: DapClient, why: string) =
  if c.state in {dsFailed, dsClosed}: return
  c.lastError = why
  c.logLine("failed: " & why)
  c.close(dsFailed, why)

proc flush(c: DapClient) =
  var sent = 0
  while c.socket != nil and sent < c.outbuf.len:
    let n = c.socket.send(c.outbuf[sent].addr, c.outbuf.len - sent)
    if n > 0: sent += n
    elif n < 0 and wouldBlock(): break
    else: raise newException(IOError, "Connection closed")
  if sent > 0: c.outbuf.delete(0..<sent)

proc request*(c: DapClient, command: string, args: JsonNode,
              cb: DapCallback = nil): int {.discardable.} =
  result = c.nextSeq
  inc c.nextSeq
  if c.state in {dsFailed, dsClosed}:
    if cb != nil: cb(newJNull(), if c.state == dsFailed: c.lastError else: "Connection closed")
    return
  c.pending[result] = cb
  let msg = %*{"seq": result, "type": "request", "command": command,
    "arguments": (if args == nil: newJObject() else: args)}
  c.logLine("send " & $msg)
  try:
    if c.outbuf.len > 64 shl 20: raise newException(IOError, "Adapter stopped reading")
    c.outbuf.add frame($msg)
    c.flush()
  except CatchableError: c.fail("Connection closed")

proc newDapClient*(command, root: string, tag = ""): DapClient =
  ## Connects to tcp://host:port; failure leaves the client dsFailed.
  result = DapClient(command: command, root: root, nextSeq: 1, threadId: 1,
    capabilities: newJNull(), where: ("", -1))
  var name = if tag.len > 0: tag else: command.replace("tcp://", "")
  for ch in name.mitems:
    if ch notin {'A'..'Z', 'a'..'z', '0'..'9', '+', '-', '_'}: ch = '-'
  result.logPath = getTempDir() / ("darger-dap-" & name & "-" & $getCurrentProcessId() & ".log")
  try: result.log = open(result.logPath, fmWrite)
  except IOError: discard
  result.logLine("start " & command & " in " & root)
  try:
    if not command.startsWith("tcp://"):
      raise newException(ValueError, "Expected tcp://host:port")
    # Validate before connectTcp converts the port to its narrower type.
    let colon = command.rfind(':')
    if colon <= 6 or colon == command.high:
      raise newException(ValueError, "Expected tcp://host:port")
    let port = parseInt(command[colon+1..^1])
    if port notin 1..65535: raise newException(ValueError, "Invalid TCP port")
    result.socket = connectTcp(command)
    result.socket.getFd.setBlocking(false)
  except CatchableError as e: result.fail(e.msg)

# --- startup

proc sendBreakpoints(c: DapClient, path: string, lines: seq[int]) =
  var points = newJArray()
  for line in lines: points.add %*{"line": line + 1}
  # Godot logs an error for a source without name and checksums.
  # Adapters compare real paths (Godot rejects /var/... for its /private/var/... project).
  let real = try: expandFilename(path) except OSError: path
  c.aliases[real] = path
  c.request("setBreakpoints", %*{"source": {"name": path.extractFilename, "path": real,
    "checksums": []}, "breakpoints": points})

proc setBreakpoints*(c: DapClient, path: string, lines: seq[int]) =
  ## Replaces this file's breakpoints; public lines are zero-based.
  c.breakpoints[path] = lines
  if c.configured and c.state notin {dsFailed, dsClosed}: c.sendBreakpoints(path, lines)

proc configure(c: DapClient) =
  if not c.initialized or not c.attached or c.configured or
      c.state in {dsFailed, dsClosed}: return
  c.configured = true
  for path, lines in c.breakpoints: c.sendBreakpoints(path, lines)
  if c.capabilities{"supportsConfigurationDoneRequest"}.getBool:
    c.request("configurationDone", newJObject(), proc(body: JsonNode, error: string) =
      if error.len > 0: c.fail(error)
      elif c.state == dsStarting: c.state = dsRunning)
  elif c.state == dsStarting: c.state = dsRunning

proc start*(c: DapClient, breakpoints: Table[string, seq[int]], attach = true,
            launchArgs: JsonNode = nil, attachArgs: JsonNode = nil) =
  ## Initializes, attaches or launches, then configures after initialized.
  if c.state != dsIdle: return
  c.state = dsStarting
  c.breakpoints = breakpoints
  proc connected(body: JsonNode, error: string) =
    if error.len > 0: c.fail(error)
    elif c.state notin {dsFailed, dsClosed}:
      c.lastError = ""
      c.attached = true
      c.configure()
  c.request("initialize", %*{"linesStartAt1": true, "columnsStartAt1": true,
    "pathFormat": "path", "adapterID": "darger", "clientID": "darger",
    "supportsVariableType": true}, proc(body: JsonNode, error: string) =
      if error.len > 0:
        c.fail(error)
        return
      c.capabilities = body
      # Godot answers launch only after configurationDone, so configuring waits for
      # the launch request to be sent, not for its response.
      proc launch() =
        c.request("launch", launchArgs, proc(body: JsonNode, error: string) =
          if error.len > 0: c.fail(error)
          else: c.lastError = "")
        if c.state notin {dsFailed, dsClosed}:
          c.attached = true
          c.configure()
      if attach:
        c.request("attach", attachArgs, proc(body: JsonNode, error: string) =
          if error.len > 0 and launchArgs != nil and c.state notin {dsFailed, dsClosed}: launch()
          else: connected(body, error))
      else: launch())

# --- stopped data

proc readVariables(c: DapClient, index, generation: int, attempt = 0) =
  let reference = c.scopes[index].variablesReference
  if reference <= 0: return
  c.request("variables", %*{"variablesReference": reference}, proc(body: JsonNode, error: string) =
    if c.generation != generation or c.state != dsStopped: return
    if error.len > 0:
      # Godot answers "unknown" when asked right after a step, before the game has
      # sent the frame's variables; asking again shortly after succeeds.
      if attempt < 5: c.retries.add (epochTime() + 0.2, index, generation, attempt + 1)
      return
    c.lastError = ""
    for v in body{"variables"}.getElems:
      c.scopes[index].vars.add Variable(name: v{"name"}.getStr,
        value: v{"value"}.getStr, typ: v{"type"}.getStr))

proc stopped(c: DapClient, body: JsonNode) =
  c.clearStop()
  c.state = dsStopped
  c.threadId = body{"threadId"}.getInt(1)
  c.stopReason = body{"reason"}.getStr
  let generation = c.generation
  c.request("stackTrace", %*{"threadId": c.threadId, "startFrame": 0, "levels": 20},
    proc(body: JsonNode, error: string) =
      if error.len > 0 or c.generation != generation or c.state != dsStopped: return
      for f in body{"stackFrames"}.getElems:
        c.frames.add Frame(id: f{"id"}.getInt, name: f{"name"}.getStr,
          path: c.aliases.getOrDefault(f{"source", "path"}.getStr, f{"source", "path"}.getStr), line: f{"line"}.getInt - 1)
      if c.frames.len == 0: return
      c.where = (c.frames[0].path, c.frames[0].line)
      c.request("scopes", %*{"frameId": c.frames[0].id}, proc(body: JsonNode, error: string) =
        if error.len > 0 or c.generation != generation or c.state != dsStopped: return
        for s in body{"scopes"}.getElems:
          # Globals (rdbg's $LOADED_FEATURES and friends) bury the locals; only the
          # heading is kept, as VS Code leaves them collapsed.
          let skip = s{"presentationHint"}.getStr == "globals" or s{"expensive"}.getBool
          c.scopes.add Scope(name: s{"name"}.getStr,
            variablesReference: if skip: 0 else: s{"variablesReference"}.getInt)
        for i in 0..<c.scopes.len: c.readVariables(i, generation)))

proc resume(c: DapClient, command: string) =
  let generation = c.generation
  c.request(command, %*{"threadId": c.threadId}, proc(body: JsonNode, error: string) =
    if error.len == 0 and c.generation == generation and c.state notin {dsFailed, dsClosed}:
      c.clearStop()
      c.state = dsRunning)

proc continueRun*(c: DapClient) = c.resume("continue")
proc next*(c: DapClient) = c.resume("next")
proc stepIn*(c: DapClient) = c.resume("stepIn")
proc stepOut*(c: DapClient) = c.resume("stepOut")

proc handle(c: DapClient, data: string): bool =
  c.logLine("recv " & data)
  var msg: JsonNode
  try: msg = parseJson(data)
  except CatchableError: return false
  if msg.kind != JObject: return false
  let body = if msg{"body"} != nil: msg{"body"} else: newJObject()
  case msg{"type"}.getStr
  of "response":
    let id = msg{"request_seq"}.getInt
    let cb = c.pending.getOrDefault(id)
    c.pending.del id
    var error = ""
    if not msg{"success"}.getBool:
      error = body{"error", "format"}.getStr  # the readable text; Godot's message is a short id
      if error.len == 0: error = msg{"message"}.getStr
      if error.len == 0: error = msg{"command"}.getStr & " failed"
      c.lastError = error
    if cb != nil: cb(body, error)
    true
  of "event":
    let event = msg{"event"}.getStr
    # exited may follow terminated in the same read; it is still logged above.
    if c.state in {dsFailed, dsClosed}: return false
    case event
    of "initialized":
      c.initialized = true
      c.configure()
    of "stopped": c.stopped(body)
    of "continued":
      c.clearStop()
      c.state = dsRunning
    of "terminated", "exited": c.close(dsClosed, "Connection closed")
    of "output":
      c.output.add "[" & body{"category"}.getStr & "] " &
        body{"output"}.getStr.strip(leading = false, chars = {'\r', '\n'})
    else: return false
    true
  else: false

proc poll*(c: DapClient): bool =
  ## Flushes, reads and dispatches without waiting; true when anything changes.
  if c.state in {dsFailed, dsClosed}: return false
  var alive = true
  try:
    c.flush()
    alive = drainSocket(c.socket, c.inbuf)
  except CatchableError: alive = false
  var waiting: typeof(c.retries)
  for r in c.retries:
    if r.generation != c.generation or c.state != dsStopped: continue
    if epochTime() >= r.at: c.readVariables(r.index, r.generation, r.attempt)
    else: waiting.add r
  c.retries = waiting
  var malformed = false
  for body in takeFrames(c.inbuf, malformed):
    if c.handle(body): result = true
  if malformed: c.logLine("malformed header; input dropped")
  if not alive and c.state notin {dsFailed, dsClosed}:
    c.fail("Connection closed")
    result = true

proc shutdown*(c: DapClient) =
  ## Disconnects and waits at most one second before closing.
  if c == nil: return
  if c.state notin {dsFailed, dsClosed}:
    var answered = false
    c.request("disconnect", newJObject(), proc(body: JsonNode, error: string) = answered = true)
    let deadline = epochTime() + 1
    while not answered and c.state notin {dsFailed, dsClosed} and epochTime() < deadline:
      discard c.poll()
      if not answered: sleep(10)
  c.close(dsClosed, "Connection closed")
  if c.log != nil:
    c.log.close()
    c.log = nil
