## Scripting from ~/.darger.el: Lisp hooks on editor events (find-file-hook after a
## file opens into a new buffer, after-save-hook after the current buffer is saved),
## the current buffer's file, name and text, a file's text, and agent-ask, a one-shot
## question to the agent whose answer goes to a Lisp function. A few lines of init
## file can then make the editor act on what is written.
import std/[os, strutils, tables]
import ../[core, buffer, buffers, lisp, remote]
import agent

var lispHooks*: Table[string, seq[Value]]

proc sameFunction(a, b: Value): bool =
  a == b or (a.kind == vSymbol and b.kind == vSymbol and a.str == b.str)

proc runLispHook*(name: string) =
  ## Each function on the hook in turn; one that fails reports in the echo line and
  ## the rest still run.
  for fn in lispHooks.getOrDefault(name):
    try: discard interp.call(fn, @[])
    except LispError as e: lispError(e)

proc hookName(v: Value): string =
  if v.kind != vSymbol: raise newException(LispError, "Expected a hook symbol such as 'find-file-hook")
  v.str

proc function(v: Value): Value =
  if v.kind notin {vSymbol, vLambda, vPrimitive}: raise newException(LispError, "Expected a function or symbol")
  v

interp.defPrimitive("add-hook", proc(args: seq[Value]): Value =
  ## (add-hook 'find-file-hook FUNCTION): a function already on the hook is not added twice.
  args.arity(2, 2)
  let name = hookName(args[0])
  let fn = function(args[1])
  for present in lispHooks.getOrDefault(name):
    if sameFunction(present, fn): return fn
  lispHooks.mgetOrPut(name, @[]).add fn
  fn)
interp.defPrimitive("remove-hook", proc(args: seq[Value]): Value =
  args.arity(2, 2)
  let name = hookName(args[0])
  let fn = function(args[1])
  var kept: seq[Value]
  for present in lispHooks.getOrDefault(name):
    if not sameFunction(present, fn): kept.add present
  lispHooks[name] = kept
  nilValue())
interp.defPrimitive("run-hooks", proc(args: seq[Value]): Value =
  ## (run-hooks 'my-hook ...): any hook, including ones only the init file knows.
  for arg in args: runLispHook(hookName(arg))
  nilValue())

visitHooks.add proc() = runLispHook("find-file-hook")
saveHooks.add proc() = runLispHook("after-save-hook")
reloadHooks.add proc() = lispHooks.clear()  # the init file adds its hooks again, as it does its keys

interp.defPrimitive("buffer-file-name", proc(args: seq[Value]): Value =
  args.arity(0, 0)
  if b.path.len == 0: nilValue() else: stringValue(b.path))
interp.defPrimitive("buffer-name", proc(args: seq[Value]): Value =
  args.arity(0, 0)
  stringValue(reg.displayName(b)))
interp.defPrimitive("buffer-string", proc(args: seq[Value]): Value =
  args.arity(0, 0)
  stringValue(b.text))
interp.defPrimitive("file-string", proc(args: seq[Value]): Value =
  ## The text of a file as a buffer would load it (encoding and line ends normalised);
  ## nil when there is no such local file. A missing remote file reads as empty.
  args.arity(1, 1)
  let path = expandTilde(args[0].asString)
  if path.len == 0: raise newException(LispError, "Expected a file name")
  try:
    if isRemote(path):
      if remoteLoad == nil: raise newException(LispError, "Remote files are unavailable")
      return stringValue(remoteLoad(path).text)
    if dirExists(path): raise newException(LispError, "Is a directory: " & path)
    if not fileExists(path): return nilValue()
    stringValue(bufferFromBytes(readFile(path), path).text)
  except IOError, OSError, ValueError:
    raise newException(LispError, getCurrentExceptionMsg()))

interp.defPrimitive("agent-ask", proc(args: seq[Value]): Value =
  ## (agent-ask "prompt" FUNCTION): the prompt goes through agent-command at the project
  ## root without blocking the editor; FUNCTION gets the answer (a string, trailing
  ## blank lines dropped) when it arrives, in whatever buffer is current then. One
  ## agent runs at a time.
  args.arity(2, 2)
  let prompt = args[0].asString
  let fn = function(args[1])
  if agentProcess != nil: raise newException(LispError, "Agent already running")
  let command = interp.env.values["agent-command"].asString
  if strutils.strip(command).len == 0: raise newException(LispError, "agent-command is empty")
  onAgentResult = proc(text: string) =
    discard interp.call(fn, @[stringValue(strutils.strip(text, leading = false))])
  try: launchAgent(command, prompt, currentRoot())
  except CatchableError as e:
    onAgentResult = nil
    raise newException(LispError, e.msg)
  echoLine = "Agent: asking..."
  nilValue())
