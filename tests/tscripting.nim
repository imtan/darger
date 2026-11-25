{.define: headless.}
## Scripting from the init file: hooks, buffer and file text, org-journal-file, agent-ask.
import std/[os, tempfiles, strutils, times, tables]
import ../src/[core, buffer, lisp, render]
import ../src/ext/[agent, org, scripting]

let home = createTempDir("darger-scripting-", "")
putEnv("HOME", home)
renderer = Renderer(frameCols: 100, frameRows: 40)
layoutPanes()
proc eval(s: string): Value {.discardable.} = interp.evalString(s, "<scripting-test>")
proc str(s: string): string = $eval(s)
proc fails(src, message: string) =
  try:
    eval(src)
    doAssert false, src
  except LispError as e: doAssert message in e.msg, e.msg
eval(defaultBindings)
for source in defaults: eval(source)
eval("(setq understanding-ledger nil)")
eval("(setq agent-notify nil)")
let origin = newBuffer("source\n")
switchTo(origin)

block hooks:
  let note = home / "note.txt"
  writeFile(note, "hello\r\n")
  eval("(setq opened nil) (setq count 0)")
  eval("(defun count-open () (setq count (+ count 1)))")
  eval("(add-hook 'find-file-hook (lambda () (setq opened (buffer-file-name)) (setq count (+ count 1))))")
  eval("(add-hook 'find-file-hook 'count-open)")
  eval("(add-hook 'find-file-hook 'count-open)")  # already there: not twice
  doAssert lispHooks["find-file-hook"].len == 2
  eval("(find-file \"" & note & "\")")
  doAssert str("opened") == "\"" & note & "\"" and str("count") == "2"
  doAssert str("(buffer-string)") == "\"hello\\n\"" and str("(buffer-name)") == "\"note.txt\""
  switchTo(origin)
  doAssert str("(buffer-file-name)") == "nil"
  eval("(find-file \"" & note & "\")")  # already open: no new buffer, no hook
  doAssert str("count") == "2" and b.path == note
  eval("(remove-hook 'find-file-hook 'count-open)")
  doAssert lispHooks["find-file-hook"].len == 1
  # A failing hook reports and the others still run.
  eval("(add-hook 'find-file-hook (lambda () (no-such-function)))")
  eval("(add-hook 'find-file-hook 'count-open)")
  writeFile(home / "other.txt", "x\n")
  eval("(find-file \"" & home / "other.txt" & "\")")
  doAssert str("count") == "4", str("count")
  doAssert "Undefined function: no-such-function" in echoLine, echoLine
  # after-save-hook, with the saved buffer current.
  eval("(setq saved nil)")
  eval("(add-hook 'after-save-hook (lambda () (setq saved (buffer-file-name))))")
  b.splice(0, 0, "more ")
  eval("(save-buffer)")
  doAssert str("saved") == "\"" & home / "other.txt" & "\"" and readFile(home / "other.txt") == "more x\n"
  # Any hook can be run by hand.
  eval("(setq ran 0)")
  eval("(add-hook 'my-hook (lambda () (setq ran (+ ran 1))))")
  eval("(run-hooks 'my-hook 'my-hook 'unknown-hook)")
  doAssert str("ran") == "2"
  fails("(add-hook \"find-file-hook\" 'count-open)", "Expected a hook symbol")
  fails("(add-hook 'find-file-hook \"count-open\")", "Expected a function or symbol")
  # A reload of the init file starts from no hooks, so it never doubles them.
  for hook in reloadHooks: hook()
  doAssert lispHooks.len == 0
  switchTo(origin)
  writeFile(home / "third.txt", "y\n")
  eval("(find-file \"" & home / "third.txt" & "\")")
  doAssert str("count") == "4"
  switchTo(origin)

block fileString:
  doAssert str("(file-string \"~/note.txt\")") == "\"hello\\n\""
  doAssert str("(file-string \"" & home / "missing.txt" & "\")") == "nil"
  doAssert str("(or (file-string \"" & home / "missing.txt" & "\") \"fallback\")") == "\"fallback\""
  fails("(file-string \"\")", "Expected a file name")
  fails("(file-string \"" & home & "\")", "Is a directory")

block journalFile:
  eval("(setq org-journal-dir \"" & home / "journal" & "\")")
  eval("(setq org-extend-today-until \"0\")")
  let today = now()
  proc file(t: DateTime): string = home / "journal" / (t.format("yyyyMMdd") & ".org")
  doAssert str("(org-journal-file)") == "\"" & file(today) & "\""
  doAssert str("(org-journal-file 0)") == "\"" & file(today) & "\""
  doAssert str("(org-journal-file -1)") == "\"" & file(today - 1.days) & "\""
  doAssert str("(org-journal-file 7)") == "\"" & file(today + 7.days) & "\""
  doAssert not fileExists(file(today - 1.days))  # the path only; nothing is created
  doAssert journalQuickAdd(" ") and not dirExists(home / "journal")  # a blank quick add creates nothing either
  fails("(org-journal-file 1.5)", "Expected a whole number of days")
  fails("(org-journal-file \"1\")", "Expected number")

proc waitAgent() =
  let deadline = epochTime() + 5
  while agentProcess != nil and epochTime() < deadline:
    discard pollAgent()
    sleep(10)
  doAssert agentProcess == nil

block agentAsk:
  eval("(setq answer nil)")
  eval("(setq agent-command \"sed 's/^/A: /'\")")
  eval("(agent-ask \"question\\n\" (lambda (a) (setq answer a)))")
  doAssert agentProcess != nil and echoLine == "Agent: asking..."
  fails("(agent-ask \"again\" (lambda (a) nil))", "Agent already running")
  doAssert str("answer") == "nil"
  waitAgent()
  doAssert str("answer") == "\"A: question\"", str("answer")
  doAssert not reviewOpen() and b == origin
  # A defun by name, and the answer with its trailing blank lines dropped.
  eval("(defun keep (a) (setq answer (concat \"[\" a \"]\")))")
  eval("(setq agent-command \"printf 'one\\\\ntwo\\\\n\\\\n\\\\n'\")")
  eval("(agent-ask \"\" 'keep)")
  waitAgent()
  doAssert str("answer") == "\"[one\\ntwo]\"", str("answer")
  # A failing callback reports in the echo line.
  eval("(agent-ask \"\" (lambda (a) (no-such-function a)))")
  waitAgent()
  doAssert "Undefined function: no-such-function" in echoLine, echoLine
  # A failed agent: no answer, the error shown.
  eval("(setq answer nil)")
  eval("(setq agent-command \"sh -c 'echo broken >&2; exit 7'\")")
  eval("(agent-ask \"\" (lambda (a) (setq answer a)))")
  waitAgent()
  doAssert str("answer") == "nil" and echoLine == "broken", echoLine
  eval("(setq agent-command \"\")")
  fails("(agent-ask \"\" 'keep)", "agent-command is empty")
  fails("(agent-ask \"\")", "Not enough arguments")

removeDir(home)
echo "tscripting ok"
