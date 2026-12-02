{.define: headless.}
import std/[os, osproc, strutils, tempfiles, tables, unicode]
import ../src/[core, buffer, lisp, render]
import ../src/ext/diffhl

let tree = createTempDir("darger-diffhl-nav-", "")
proc eval(source: string) = discard interp.evalString(source, "<diffhl-test>")
proc tick() = discard tickHooks[^1]()
proc mark(buf: Buffer, line: int): int8 = gutterMarkers[^1](buf, line)
try:
  let path = tree / "file.txt"
  writeFile(path, "one\ntwo\nthree\nfour\n")
  let setup = execCmdEx("git -C " & quoteShell(tree) & " init -q && git -C " & quoteShell(tree) &
    " add . && git -C " & quoteShell(tree) &
    " -c user.name=Test -c user.email=test@example.invalid commit -qm initial")
  doAssert setup.exitCode == 0, setup.output
  renderer = Renderer(frameCols: 100, frameRows: 40)
  layoutPanes()
  eval(defaultBindings)
  let originalKey = keymap["C-f"].symName
  for source in defaults: eval(source)
  doAssert keymap["C-f"].symName == originalKey
  doAssert keymap["C-x v ]"].symName == "diff-hl-next-hunk"
  doAssert keymap["C-x v ["].symName == "diff-hl-previous-hunk"
  doAssert keymap["C-x v ="].symName == "diff-hl-show-hunk"
  let buf = loadBuffer(path)
  switchTo(buf)
  buf.splice(0, buf.text.runeLen, "ONE\ntwo\nthree\nFOUR\n")
  for i in 0..<400:
    tick()
    if mark(buf, 0) == 2: break
    sleep(5)
  doAssert mark(buf, 0) == 2 and mark(buf, 3) == 2 and mark(buf, 1) == 0
  buf.cursor = (0, 0)
  eval("(diff-hl-next-hunk)")
  doAssert buf.cursor == (3, 0)
  eval("(diff-hl-next-hunk)")
  doAssert echoLine == "No next diff-hl hunk"
  eval("(diff-hl-previous-hunk)")
  doAssert buf.cursor == (0, 0)
  eval("(diff-hl-previous-hunk)")
  doAssert echoLine == "No previous diff-hl hunk"
  eval("(diff-hl-show-hunk)")
  doAssert "-one" in boxHook().lines and "+ONE" in boxHook().lines
  let before = buf.text
  doAssert filterKey("C-n")
  doAssert buf.text == before and buf.cursor == (0, 0)
  doAssert filterKey("q")
  doAssert boxHook().lines.len == 0 and b == buf
  eval("(setq diff-hl-mode nil)")
  doAssert mark(buf, 0) == 0
  tick()
  doAssert "diff-hl-mode" in prompts["execute"].candidates()
  doAssert prompts["execute"].onAccept("diff-hl-mode")
  for i in 0..<400:
    tick()
    if mark(buf, 0) == 2: break
    sleep(5)
  doAssert mark(buf, 0) == 2
  buf.splice(0, buf.text.runeLen, "one\ntwo\nthree\nfour\n")
  tick()
  doAssert mark(buf, 0) == 0 and mark(buf, 3) == 0
  buf.cursor = (1, 0)
  eval("(diff-hl-show-hunk)")
  doAssert echoLine == "No diff-hl hunk at point"
finally:
  runExit()
  removeDir(tree)
echo "diffhl navigation ok"
