import std/[os, osproc, strutils, tempfiles]
import ../src/ext/diffhlstate

block marks:
  doAssert lineMarks("a\nb\n", "a\nb\n").starts.len == 0
  doAssert lineMarks("a\n", "a\nb\n").marks == @[0'i8, 1, 0]
  doAssert lineMarks("a\nb\n", "a\nc\n").marks == @[0'i8, 2, 0]
  doAssert lineMarks("a\nb\nc\n", "a\nc\n").marks == @[0'i8, 3, 0]
  doAssert lineMarks("a\nb", "a").marks == @[2'i8] # final newline changed too
  doAssert lineMarks("a\nb\n", "a\n").marks == @[0'i8, 3]
  doAssert lineMarks("a\n", "").marks == @[3'i8]
  doAssert lineMarks("", "a\n").marks == @[1'i8, 0]
  let changed = lineMarks("a\nb\nc\nd\n", "A\nb\nc\nD\n")
  doAssert changed.starts == @[0, 3]
  doAssert changed.ends == @[0, 3]
  doAssert changed.unifiedHunk(0) == "@@ -1,1 +1,1 @@\n-a\n+A\n"
  doAssert "No newline at end of file" in lineMarks("a", "b").unifiedHunk(0)
  doAssert lineMarks("", repeat("x\n", 20000)).marks.len == 0
  doAssert lineMarks(repeat("x\n", 20000), "").marks.len == 0

let tree = createTempDir("darger-diffhl-test-", "")
var cache, missing, outside, remoteCache, linked: HeadCache
proc git(args: string) =
  let run = execCmdEx("git -C " & quoteShell(tree) & " " & args)
  doAssert run.exitCode == 0, run.output
proc settle(cache: var HeadCache, path: string, now: float) =
  # Poll just like the UI, while leaving the filesystem-check clock fixed.
  for i in 0..<400:
    discard cache.update(path, now)
    sleep(5)
try:
  git("init -q")
  git("config user.email diffhl@example.invalid")
  git("config user.name DiffHL")
  let path = tree / "file name.txt"
  writeFile(path, "a\nb\n")
  git("add .")
  git("commit -qm initial")
  cache.settle(path, 2)
  doAssert cache.available and cache.text == "a\nb\n"
  let generation = cache.generation
  writeFile(path, "disk\n")
  cache.settle(path, 3)
  doAssert cache.generation == generation
  doAssert lineMarks(cache.text, "a\nunsaved\n").marks == @[0'i8, 2, 0]
  git("add .")
  git("commit -qm second")
  cache.settle(path, 4)
  doAssert cache.available and cache.text == "disk\n"
  doAssert cache.generation > generation
  let untracked = tree / "untracked.txt"
  writeFile(untracked, "new\n")
  missing.settle(untracked, 5)
  doAssert not missing.available
  git("add untracked.txt")
  git("commit -qm tracked")
  missing.settle(untracked, 6)
  doAssert missing.available and missing.text == "new\n"
  discard outside.update(parentDir(tree) / "not-a-diffhl-repo.txt", 6)
  doAssert not outside.available
  discard remoteCache.update("/ssh:host:/tmp/file", 6)
  doAssert not remoteCache.available
  discard remoteCache.update("", 7)
  doAssert not remoteCache.available
  git("worktree add -qb linked " & quoteShell(tree / "linked"))
  linked.settle(tree / "linked" / "file name.txt", 8)
  doAssert linked.available and linked.text == "disk\n"
  let linkedGeneration = linked.generation
  writeFile(tree / "linked" / ".git", "gitdir: missing-git-dir\n")
  discard linked.update(tree / "linked" / "file name.txt", 9)
  doAssert not linked.available and linked.generation > linkedGeneration
  git("checkout --detach -q HEAD~1")
  cache.settle(path, 9)
  doAssert cache.available and cache.text == "disk\n"
  git("checkout --detach -q HEAD~1")
  cache.settle(path, 10)
  doAssert cache.available and cache.text == "a\nb\n"
finally:
  for item in [addr cache, addr missing, addr outside, addr remoteCache, addr linked]: item[].close()
  removeDir(tree)
echo "diffhl ok"
