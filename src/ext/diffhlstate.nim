## HEAD cache and line marks, independent of the editor UI.
import std/[os, strutils, times]
import ../[review, compilejob, remote]

type
  DiffMarks* = object
    marks*: seq[int8]
    starts*, ends*: seq[int]
    review*: Review
  HeadCache* = object
    path, stamp, pendingStamp, output: string
    checked: float
    job: CompileJob
    receivedLines: int
    discarded: bool
    text*: string
    available*: bool
    generation*: int

proc lineMarks*(original, current: string): DiffMarks =
  let count = current.count('\n') + 1
  if count > 20000 or original.count('\n') + 1 > 20000: return
  result.marks = newSeq[int8](count)
  result.review = newReview(original, current)
  for h in result.review.hunks:
    let first = min(h.startB, count - 1)
    let last = min(max(h.startB, h.startB + h.insertedB - 1), count - 1)
    result.starts.add first
    result.ends.add last
    for line in first..last:
      result.marks[line] = if h.insertedB == 0: 3'i8
                          elif h.deletedA > 0: 2'i8 else: 1'i8

proc unifiedHunk*(marks: DiffMarks, index: int): string =
  let h = marks.review.hunks[index]
  result = "@@ -" & $(h.startA + (if h.deletedA > 0: 1 else: 0)) & "," & $h.deletedA &
    " +" & $(h.startB + (if h.insertedB > 0: 1 else: 0)) & "," & $h.insertedB & " @@\n"
  let text = marks.review.hunkText(index)
  for (prefix, content) in [("-", text.removed), ("+", text.added)]:
    for line in content.splitLines(keepEol = true):
      if line.len == 0: continue
      result.add prefix & line
      if not line.endsWith("\n"): result.add "\n\\ No newline at end of file\n"

proc repository(path: string): tuple[root, gitdir: string] =
  var dir = parentDir(absolutePath(path))
  while dir.len > 0:
    let git = dir / ".git"
    if dirExists(git): return (dir, git)
    if fileExists(git):
      let data = readFile(git).strip
      if not data.startsWith("gitdir:"): return
      let target = data[7..^1].strip
      return (dir, if target.isAbsolute: target else: normalizedPath(dir / target))
    let up = parentDir(dir)
    if up == dir: break
    dir = up

proc signature(gitdir: string): string =
  let head = readFile(gitdir / "HEAD").strip
  var common = gitdir
  if fileExists(gitdir / "commondir"):
    let dir = readFile(gitdir / "commondir").strip
    common = if dir.isAbsolute: dir else: gitdir / dir
  result = gitdir & ":" & head
  var paths = @[gitdir / "HEAD", common / "packed-refs", gitdir / "index"]
  if head.startsWith("ref: "):
    paths.add common / head[5..^1]
    paths.add gitdir / head[5..^1]
  for path in paths:
    if fileExists(path):
      result.add ":" & $getLastModificationTime(path) & ":" & $getFileSize(path)
      # Ref contents also detect commits sharing the filesystem's timestamp resolution.
      if path != gitdir / "index" and path != common / "packed-refs": result.add readFile(path)

proc close*(cache: var HeadCache) =
  if cache.job != nil:
    cache.job.close()
    cache.job = nil

proc update*(cache: var HeadCache, path: string, now: float): bool =
  ## Never waits for Git; reads at most 64 KiB per poll. Cache failures too.
  if cache.path != path:
    cache.close()
    cache = HeadCache(path: path, checked: -2, generation: cache.generation + 1)
    result = true
  if path.len == 0 or isRemote(path): return
  if cache.job != nil:
    cache.job.poll()
    let chunk = cache.job.read()
    cache.receivedLines += chunk.count('\n')
    if cache.receivedLines >= 20000 or (not cache.job.finished and cache.job.elapsed > 10):
      cache.discarded = true
      cache.job.stop()
    if not cache.discarded: cache.output.add chunk
    if cache.job.finished and (chunk.len == 0 or cache.discarded):
      cache.available = cache.job.code == 0 and not cache.discarded
      cache.text = if cache.available: cache.output.replace("\r\n", "\n") else: ""
      if cache.text.startsWith("\xEF\xBB\xBF"): cache.text = cache.text[3..^1]
      cache.stamp = cache.pendingStamp
      cache.close()
      inc cache.generation
      result = true
    else: return
  if now - cache.checked < 1: return
  cache.checked = now
  try:
    let repo = repository(path)
    let stamp = if repo.root.len > 0: signature(repo.gitdir) else: "outside"
    if stamp == cache.stamp: return
    cache.available = false
    inc cache.generation
    result = true
    if repo.root.len == 0:
      cache.stamp = stamp
      return
    cache.pendingStamp = stamp
    cache.output = ""
    cache.receivedLines = 0
    cache.discarded = false
    let relative = relativePath(absolutePath(path), repo.root).replace('\\', '/')
    # ls-files excludes paths removed from the index and untracked paths.
    cache.job = startCompileJob("git ls-files --error-unmatch -- " & quoteShell(relative) &
      " > " & (when defined(windows): "NUL" else: "/dev/null") &
      " 2>&1 && git show " & quoteShell("HEAD:" & relative) & " 2> " &
      (when defined(windows): "NUL" else: "/dev/null"), repo.root)
  except CatchableError:
    if cache.available:
      inc cache.generation
      result = true
    cache.available = false
    cache.text = ""
    cache.stamp = ""
