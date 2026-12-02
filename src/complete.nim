## Minibuffer completion: orderless-style matching and file-name candidates.
import std/[os, strutils, unicode, algorithm]

import remote

var remoteList*: proc(dir: string): seq[string]

proc lower(s: string): string = unicode.toLower(s)

type Expander* = proc(term: string): seq[string]
  ## Other strings a term may stand for (migemo: the Japanese a romaji term spells)

var expander*: Expander  ## nil: terms match as typed

type Query* = seq[seq[string]]
  ## Each term with its alternatives, lowered: what matches checks per candidate.

proc compile*(query: string): Query =
  ## Expands each term once, so a long candidate list does not ask the expander
  ## (a dictionary lookup) again for every candidate.
  for term in strutils.splitWhitespace(query):
    var alts = @[lower(term)]
    if expander != nil:
      for alt in expander(term): alts.add lower(alt)
    result.add alts

proc isAscii(s: string): bool =
  for c in s:
    if c.ord >= 0x80: return false
  true

proc matches*(q: Query, candidate: string): bool =
  # An ASCII candidate (most file paths) cannot hold a Japanese alternative, so the
  # expander's (often thousands of) alternatives are skipped for it.
  let ascii = isAscii(candidate)
  let hay = if ascii: strutils.toLowerAscii(candidate) else: lower(candidate)
  for alts in q:
    var found = false
    for alt in alts:
      if ascii and not isAscii(alt): continue
      if alt in hay:
        found = true
        break
    if not found: return false
  true

proc matches*(query, candidate: string): bool =
  ## Every space-separated term of query occurs in candidate, in any order, ignoring
  ## case; a term also counts when one of the strings the expander gives for it does.
  matches(compile(query), candidate)

proc filter*(query: string, all: openArray[string]): seq[string] =
  ## Matching candidates in source order, those starting with the first term first;
  ## one equal to the whole query goes before them, so Enter picks "foo" over "foo.txt".
  let terms = strutils.splitWhitespace(query)
  let first = if terms.len > 0: lower(terms[0]) else: ""
  let q = compile(query)
  var rest: seq[string]
  for c in all:
    if not matches(q, c): continue
    if lower(c).startsWith(first): result.add c else: rest.add c
  result.add rest
  let whole = lower(strutils.strip(query))
  for i, c in result:
    if lower(c) == whole:
      result.delete(i)
      result.insert(c, 0)
      break

proc splitInput*(input: string): tuple[dir, tail: string] =
  ## dir: input up to its last separator with ~ expanded except on Windows, like
  ## confirmMini (the current dir when there is none); tail: the rest, completed against.
  var cut = input.rfind('/')
  when DirSep != '/': cut = max(cut, input.rfind(DirSep))
  if cut < 0: (getCurrentDir() & DirSep, input)
  elif defined(windows): (input[0..cut], input[cut+1..^1])
  else: (expandTilde(input[0..cut]), input[cut+1..^1])

proc listDir*(dir: string, hidden = false): seq[string] =
  ## Entry names of dir sorted case-insensitively, directories with a trailing "/";
  ## dot-files only when hidden. An unreadable dir has none.
  try:
    if isRemote(dir):
      if remoteList != nil:
        for name in remoteList(dir):
          if hidden or not name.startsWith("."): result.add name
    else:
      for kind, path in walkDir(dir, relative = true):
        if path.startsWith(".") and not hidden: continue
        result.add(if kind in {pcDir, pcLinkToDir}: path & "/" else: path)
  except OSError: return @[]
  result.sort(proc(a, b: string): int = cmp(lower(a), lower(b)))
