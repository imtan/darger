import std/unicode
import ../src/[wrap, panes]

proc starts(s: string, width: int, words = false): seq[int] =
  segmentStarts(s.toRunes, width, words)

doAssert starts("abcdefg", 3) == @[0, 3, 6]
doAssert starts("one two three", 7, true) == @[0, 7]
doAssert starts("one two three", 6, true) == @[0, 4, 8]
doAssert starts("abcdefghij", 4, true) == @[0, 4, 8]
doAssert starts("日本語です", 4) == @[0, 2, 4]
doAssert starts("a日b本c", 3) == @[0, 2, 4]
doAssert starts("日本語です", 4, true) == @[0, 2, 4]
doAssert starts("e\u0301e\u0301x", 1) == @[0, 2, 4]
doAssert starts("\u0301ab", 1) == @[0, 2]
doAssert starts("日本", 1) == @[0, 1]
doAssert starts("abc", 1, true) == @[0, 1, 2]
doAssert starts("", 1) == @[0]
doAssert starts("abcd", 0) == @[0]
doAssert starts("a\tb", 8) == @[0, 2]
for mark in "、。」』）】".runes:
  let text = ("あいう" & $mark & "えお").toRunes
  let segments = segmentStarts(text, 6, true)
  doAssert segments == @[0, 2, 5]
  for at in segments: doAssert text[at] != mark
for mark in "「『（【".runes:
  let text = ("あい" & $mark & "うえお").toRunes
  for at in segmentStarts(text, 6, true):
    if at > 0: doAssert text[at - 1] != mark
# A narrow pane keeps indivisible punctuation groups and marks together.
doAssert starts("「あ」、い", 1, true) == @[0, 4]

block layout:
  let lines = @["abcdefg".toRunes, "hidden".toRunes, "end".toRunes]
  let fold = @[0'i8, 1, 0]
  let extra = rowsUnder(lines, fold, @[1, 2], 3, true, false)
  doAssert extra == @[3, 0, 0] # two continuations and one image row
  doAssert shownBetween(fold, 0, 3, extra) == 5
  doAssert stepShown(fold, 3, 0, 4, extra) == 2
  doAssert pointAt(lines, fold, 0, 0, 5, 6, 1, extra, 3) == (0, 4)
  doAssert pointAt(lines, fold, 0, 0, 5, 99, 1, extra, 3) == (0, 6)
  doAssert pointAt(lines, fold, 0, 0, 5, 5, 2, extra, 3) == (0, 6)
  doAssert pointAt(lines, fold, 0, 0, 5, 5, 3, extra, 3) == (0, 7)
  doAssert pointAt(lines, fold, 0, 0, 5, 5, 4, extra, 3) == (2, 0)
  doAssert rowsUnder(lines, fold, @[1, 2], 3, false, false) == @[1, 0, 0]
  doAssert rowsUnder(@["abc".toRunes], @[2'i8], @[], 3, true, false) == @[2]
  let wide = @["a日本b".toRunes]
  let wideExtra = rowsUnder(wide, @[], @[], 3, true, false)
  doAssert pointAt(wide, @[], 0, 0, 0, 1, 1, wideExtra, 3) == (0, 2)
  let words = @["one two three".toRunes]
  let wordExtra = rowsUnder(words, @[], @[1], 6, true, true)
  doAssert pointAt(words, @[], 0, 0, 0, 0, 1, wordExtra, 6, true) == (0, 4)
  doAssert pointAt(words, @[], 0, 0, 0, 5, 1, wordExtra, 6, true) == (0, 8)
  # A viewport can start inside a single tall logical line (page/wheel/recenter).
  let tall = @["abcdefghijklmnop".toRunes]
  let tallExtra = rowsUnder(tall, @[], @[], 2, true, false)
  doAssert shownBetween(@[], 0, 1, tallExtra) == 8
  doAssert pointAt(tall, @[], 0, 0, 0, 0, 4, tallExtra, 2) == (0, 8)
  let segments = segmentStarts(tall[0], 2)
  var cursorRow = 0
  for i, first in segments:
    if first <= 8: cursorRow = i
  doAssert cursorRow == 4 # exact boundary belongs to the next segment
  doAssert pointAt(@["abc".toRunes], @[2'i8], 0, 0, 0, 2, 2, @[2], 3) == (0, 3)

echo "wrap display ok"
