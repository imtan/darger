## F1 key reference shown in help mode.

const manualText* = """
darger キー操作一覧      q / Enter / F1 で閉じる
C- は Ctrl、M- は Alt。左右どちらの修飾キーでも可。
F1 でこの画面を表示。C-n C-p C-v M-v でスクロール。

[移動]
C-f / C-b / C-n / C-p    文字・行を移動（矢印キーも可）
C-a / C-e                行頭 / 行末（Home / End も可）
M-f / M-b                単語単位で移動
M-m                      行のインデント位置へ
M-< / M->                バッファ先頭 / 末尾（C-Home / C-End）
C-v / M-v                次 / 前のページ（PageDown / PageUp）
C-l                      カーソル行を中央 / 上 / 下に再表示
M-g g / M-g M-g          行番号を指定して移動
M-g l                    行を絞り込んで移動（C-g で元の位置）
M-g f                    診断（エラー・警告）一覧から移動

[言語サーバー]
C-M-i                    補完候補を表示（入力中は自動で表示）
                         C-n / C-p で選択、Enter / Tab で確定
C-c h                    カーソル位置の説明（ホバー）を表示
M-. / M-,                定義へ移動 / 移動前の位置へ戻る
                         サーバーなし・起動中・定義なしなら dumb-jump-go で検索。
M-x dumb-jump-go          バッファ内の近い宣言、次にプロジェクトを検索（複数候補はプレビュー付き）。
M-?                      参照の一覧から移動（C-g で元の位置）
C-c =                    バッファ全体を整形（C-/ で元に戻す）

[編集]
Enter / C-m / C-j        改行
Tab / C-i                次の 4 桁位置まで空白を挿入
Backspace / C-h          前の文字を削除
C-d / Delete             次の文字を削除
C-o                      カーソル位置に空行を開く
C-t                      前後の文字を入れ替え
C-k                      行末まで削除
M-d / M-Backspace        次 / 前の単語を削除
M-u / M-l / M-c          単語を大文字 / 小文字 / 先頭だけ大文字

[選択とコピー]
C-SPC / C-@              マークを置く（もう一度で解除）
C-x C-x                  マークとカーソルを交換
C-x h                    全選択
C-w / M-w                切り取り / コピー
C-y / M-y                貼り付け / 貼り付け履歴を巡回 (他アプリで新しくコピーした文字があればそれを優先)
C-c C-y                  クリップボードを貼り付け (kill リングの内容に関わらず)

[取り消し]
C-/  C-_  C-x u          元に戻す

[検索]
C-s / C-r (migemo: ローマ字で日本語も一致)                前方 / 後方インクリメンタル検索
                         繰り返し押すと次 / 前の一致へ
                         Enter で確定、C-g で元の位置に戻る

[ファイル]
C-x C-f                  ファイルを開く（無ければ新規）
                         /ssh:user@host:/path または /ssh:host:~/file で SSH 編集
M-x tramp-cleanup        SSH 制御接続を閉じる（追加設定: tramp-ssh-options）
C-x C-s                  保存
C-x C-w                  別名で保存
C-x C-c                  終了

[ファイルツリー (treemacs)]
C-x t t / M-0            ツリー開閉 / ツリーへ（ツリー内ではファイルへ戻る）
Enter / f                別ウィンドウで開く / ディレクトリ開閉
Tab / Space / n / p      開閉 / 開閉 / 次の行 / 前の行
^ / u                    親の行へ（ルートでは親を新しいルートにする）
C-c C-r / g / H          選択ディレクトリをルートに / 再読み込み / 隠し項目
q / ?                    ファイルへ戻る / 操作説明
M-x treemacs-root-up     ルートを親ディレクトリに変更
                         幅35、追従あり。treemacs-width / treemacs-follow-mode で設定
                         treemacs-collapse-dirs: 3、treemacs-show-hidden: nil
                         treemacs-stay-on-open: nil、treemacs-is-never-other-window: t
                         treemacs-icons: t（Nerd Font のファイル種別アイコン）

[ファイラ (Dired)]
C-x d / M-x dired        ディレクトリ一覧（C-x d Enter で今のディレクトリ）
n / p / C-n / C-p        次 / 前の項目（上下矢印も可）
C-v / M-v / M-< / M->    ページ移動 / 先頭 / 末尾
Enter / f                ファイルを開く / ディレクトリに入る
^ / g                    親ディレクトリ / 再読み込み
+ / R                    ディレクトリ作成 / 改名（上書き不可）
D                        ごみ箱へ移動（y / n で確認、完全削除しない）
q / C-g / Escape         一覧を閉じる（作成・改名の入力中は一覧に戻る）

[Web ブラウザ (eww)]
C-c w / M-x eww          URL か検索語を入力（空で Enter: 前回のページ）
                         ドットを含む語は https:// を補う。他は eww-search-prefix で検索
                         取得は fetch-command（既定は curl）でバックグラウンド実行
Tab / Shift-Tab          次 / 前のリンクへ
Enter / f                カーソル位置（なければ行の先頭）のリンクを開く
l / r                    戻る / 進む
g / G                    再読み込み / 別の URL を入力
&                        リンク（なければページ）を OS のブラウザで開く
w / v                    URL をコピー / HTML ソースを *web source* に開く
n / p / C-v / M-v        行 / ページ移動（SPC / Backspace もページ）
q / C-g / Escape         閉じる（読み込み中の C-g は中止）。C-c w Enter で再表示
                         文字コードはヘッダ / meta / XML 宣言から判定（Shift_JIS, EUC-JP 等）
                         フィードの URL は記事一覧として表示。画像・PDF は表示しない

[RSS リーダー]
C-c r / M-x rss          購読フィードの記事一覧（新しい順、既読は暗く表示）
                         購読は ~/.darger-feeds（1 行 1 URL）と (rss-feed "url")
Enter / f                記事を既読にして本文を表示（q で一覧に戻る）
& / b                    記事を OS のブラウザで開く
r / u / R                既読 / 未読 / 表示中の全記事を既読に
g                        全フィードを再取得（到着順に一覧へ反映）
a                        フィード URL を追加（~/.darger-feeds に追記）
s                        フィード名と題名で絞り込み（空で解除）
w                        記事の URL をコピー
q / C-g / Escape         一覧を閉じる（取得は続く）
                         既読は ~/.darger-rss-read に保存。記事本文は保存しない

[バッファ]
C-x b                    バッファを切り替え（無い名前なら新規）
C-x k                    バッファを閉じる（変更ありなら確認）
C-x C-b                  バッファ一覧（Enter:切替 k:閉じる）
C-x ← / C-x →            前 / 次のバッファへ

[ウィンドウ]
C-x 2 / C-x 3            下 / 右に分割（同じバッファを表示）
C-x o                    次のウィンドウへ（クリックでも選択。クリック位置にカーソル、ホイールでスクロール）
C-x 0 / C-x 1            このウィンドウを消す / 他を全部消す
C-x ^ / C-x } / C-x {    縦に広げる / 横に広げる / 横に狭める   C-x + で均等化
C-x 4 b / C-x 4 f        他のウィンドウにバッファ / ファイルを開く
C-c ← → ↑ ↓              その方向のウィンドウへ (windmove)

[日本語入力]
C-x C-j / C-\            SKK の入れ / 切り
                         モードライン: [かな] [カナ] [SKK]
                         大文字で読み開始 SPC:変換 Enter:確定
                         ▼で C-n / C-p (矢印) 候補を 1 つずつ x:戻る
                         5 件目から候補一覧 a s d f j k l で選択
                         候補なし: 辞書登録プロンプト (空 Enter / C-g で ▽ に戻る)
                         ▽で Tab: 読みを辞書の見出し語で補完 (繰り返しで次)
                         /: abbrev (英字の読み。/dog SPC → 犬 など)
                         q:カナ切替 l:英数 L:全角英数 C-j:かなに戻る 他のコマンドは確定してから実行
                         (setq skk-egg-like-newline nil) で Enter が確定 + 改行
                         . , は 。、 (skk-kutouten-type: "jp" / "en" / "jp-en" / "en-jp" / "ascii")

[エージェント]
C-c G t t / t j / t e    日英自動翻訳 / 日本語へ / 英語へ (選択範囲、なければ全体)
C-c G p p / p e / p f / p c  校正・推敲 / 英文校正 / フォーマル / カジュアル
C-c G s r / s b / s k    範囲の要約 / 全体の要約 / キーワード抽出
C-c G d t / d n / d d    タイトル3案 / メモからブログ下書き / テーマを入力して下書き
C-c G g                  agent-chat (既存のチャット)
                         翻訳・校正は置換、要約・キーワード・タイトルは直後に追記する案をレビュー
                         ブログ下書きは別ウィンドウの *agent draft*。元の文章は変更しない
C-c a                    agent-command に指示を送る (結果はレビューで y/k/u/n/p/l/w/a/A/q、? でキー一覧)
                         *review* は読み取り専用。キーはバッファ内だけ有効。C-x b/o、C-x C-f、M-x、検索も使える
                         離れてもレビューは残り、戻れば続行。*review* または対象バッファの破棄で中止
                         矢印 / C-n C-p / C-v M-v / C-l は普通に移動 (ハンクは n/p の位置のまま)。言語の色付き
  | (レビュー中)         左に元の文、右に提案を行位置を揃えて表示。n/p、y/k/u、a/A/q、C-g、?。再度 | で戻る
                         移動・検索・ウィンドウのキーは普通に使え、編集キーだけ拒否。両側とも言語の色付き
  e (レビュー中)         提案行を別ペインの *hunk* で編集。C-c C-c で適用 (判断はやり直し)、C-c C-k で取消
  r (レビュー中)         今のハンクへの修正指示をエージェントに送り、再提案を受け取る
M-x diff-buffer-with-file  ディスク上のファイルとの差分をレビュー (保存時の確認でも r)
M-x vc-review            git HEAD との差分をレビュー。M-x review-file は別ファイルとの比較
M-x agent-changes        直前のチャットターンで変わったファイル一覧。Enter でレビュー
M-x agent-checkpoints    ターン直前の保存状態（番号・時刻・プロンプト先頭・変更ファイル数）。最新50件／セッション
                         Enter: ターンの差分  r: ファイルを y/k で巻き戻しレビュー（q で確定） q: 一覧を閉じる
                         巻き戻し前も保存。未追跡／Git 外は ~/.darger-checkpoints/ にコピー
                         未保存バッファ・バイナリ・リンクは対象外。会話の巻き戻しは Claude Code の /rewind
  x (レビュー中)         今のハンクの説明をエージェントに求める (*explain*)。説明なしで採用 → 理解負債
  X (レビュー中)         今のハンクについて質問する。答えは説明に追記され台帳にも残る
  U (レビュー中)         説明なしで「理解した」と自己申告 (DONE で記録)
M-x understanding-debt   理解台帳 (~/.darger-understanding.org) の今のブランチの未返済一覧 (-all で全部)
M-x understanding-repay  現在のファイルの最寄りの負債を説明して DONE に (*understanding* の負債行では x)
M-x branch-debt          このブランチで base から変わったファイルのうち未理解のもの。Enter で base と比較レビュー
M-x compile              前回／プロジェクトから推測したコマンドを入力し、ルートで非同期実行
                         *compilation* に出力・終了コード・所要時間。g / recompile: 再実行 (実行中は確認)
                         C-c C-k / compile-stop: 子プロセスごと停止。Enter: 出力行のソースへ、M-, で戻る
M-g n / M-g p           next-error / previous-error。C-x ` も次へ。Nim・各言語のコンパイラ／スタック位置を認識
M-x compile-ask-agent    *compilation* の a: 失敗を既存チャットへ。出力最大200行と該当コード前後20行を添付
                         変更は agent-changes → y/k でレビュー。compile-ask-agent-on-failure は既定 nil
                         t にすると失敗時に一度だけ送信を確認。リモート実行は未対応
M-x branch-diff          *branch-diff*: base との merge base → 作業ツリーの差分だけを読む (未追跡ファイルも含む)
                         n/p: 次/前のファイル、TAB: 開閉、Shift-TAB: 全体を開閉、Enter: 対応行へ (M-, で戻る)
                         b: understanding と共通の base を選んで記憶、g: 更新、q: 離れる。通常の移動・検索も可
行コメント               branch-diff / レビュー: c、magit: C（c はコミットのまま）。▌ と薄い注釈は表示のみ
                         C-c C-k / M-x review-comment-delete: 削除。M-x review-comments: 一覧、Enter で移動
                         パス・新しい側の行番号・内容で照合。g 後も保持し ~/.darger-review-comments.json に保存
                         S（差分/レビュー）/ M-x review-comments-send: 全コメントを既存チャットへ送り、送信分を消す
M-x agent-plan           計画だけを依頼（Claude は --permission-mode plan）。*agent-plan* を Markdown として編集、c でコメント
                         C-c C-c: 編集後の計画とコメントを同じセッションへ送り実装。変更は agent-changes でレビュー
                         C-c C-k: 破棄（保存済み Markdown は残す）。コメント削除は M-x review-comment-delete
                         agent-plan-command: 計画用コマンド。agent-plan-directory: 既定 .darger/plans、nil で保存しない
C-c u                    *understanding* バッファ: ブランチの未理解 / 理解済みファイル、未返済エントリ、用語集
                         Enter で比較 (閉じると戻る) / 負債の場所へ、b で base ブランチ選択 (origin/develop も可)、
                         t で範囲を切替 (分岐点から / base の先端と = git diff base)、U でファイル全体を理解済み、
                         o 台帳、g 再構築、q 離れる (普通のバッファ。C-x o 可)
M-x glossary             説明から集めた用語集 (~/.darger-glossary.org) を引く
                         実行中は C-g で中止
                         差分: y:採用 k:見送り a:全採用
                         n / p:次 / 前の差分 q:終了 C-g:破棄

C-c c                    プロジェクト単位の agent-chat（複数ターン会話）
                         空入力で Enter: 既存の会話を表示、C-g: 実行中止
                         *agent ディレクトリ名* は C-x b でも開ける
                         別バッファを見ている間の返信はエコー欄で通知
                         バッファを消すと会話も破棄。保存確認なし
                         回答とツール名・要約を逐次表示。実行中の末尾は ...
                         最終行にカーソルがあれば追従、上へ移動すると停止
                         取消・失敗でも途中の出力を残す。Undo 履歴は増えない
                         改行まで届いた出力だけを表示。通常のテキスト出力も対応
実行状況                 Agent running 1:23 と最新のツール活動をエコー欄に表示
                         C-c a も経過時間を表示。取消中は Agent cancelling...
完了通知                 agent ✓ done / agent ✗ failed。キー入力か対象バッファに戻ると消える
                         背景では OS 通知（macOS / Linux の notify-send）。端末 BEL / OSC 9 / 777 も対応
                         前面で表示中の端末は通知しない。agent-notify は既定 t、nil で無効
                         agent-notify-sound は既定 nil。"Glass" などで macOS 通知音を指定
M-x agent-rules          user → 上位 → プロジェクトのルールファイル（スコープ・パス・行数）
                         CLAUDE.md / CLAUDE.local.md / .claude/CLAUDE.md / AGENTS.md、Cursor / Copilot
                         ~/.claude/CLAUDE.md / ~/.codex/AGENTS.md は行数のみ。Enter で本文を開く
                         M-, で戻る、g で更新、q で閉じる。条件付きルールの適用判定はしない
M-x agent-remember       1行と追記先を選び、末尾の - text を追加ハンク1つでレビュー
                         既定 CLAUDE.md → AGENTS.md → 新規 CLAUDE.md。y/k、q/Enter で確定
                         開いていればバッファに反映、未オープンなら保存。対象の変更時は追記中止
M-x acp-chat             ACP v1 エージェントを選び、*acp:<agent>:<project>* で会話（macOS/Linux）
                         Enter で入力、C-c C-k で取消。acp-chat-new は新規セッション
M-x acp-toggle-thoughts  薄色の思考を開閉。ツール状態・差分・計画を逐次表示
                         権限は番号1キー、差分は先にレビュー。書き込みは別途 y/k、q で確定して保存
                         未保存バッファの読み取り対応。全却下・競合はエラー。対象はプロジェクト内
                         *acp-terminal* は読み取り専用。acp-terminal-confirm は既定 t（実行前 y/n）
                         acp-agents: 名前とコマンドの alist。認証は外部で行う
                         既定 claude: npx -y @agentclientprotocol/claude-agent-acp（未導入なら取得し得る）
                         codex: codex-acp、gemini: gemini --acp
                         agent-backend を 'acp にするとコメント・計画承認・compile-ask-agent も同じセッションへ
                         ~/.darger-acp-sessions.json に ID を保存。loadSession 対応時だけ再開
                         端末やエージェント独自の直接書き込みは隔離されず、ACP レビューを強制できない
M-x agent-chat-new       現在のルートの会話を空にして新規セッションへ
                         その会話の実行中はリセット不可
会話のルート             ファイルの最寄りの .git、なければそのディレクトリ
                         会話からは同じルート、その他は作業ディレクトリから探索
設定                     agent-chat-command / agent-chat-resume-command
                         {id} は UUID に置換。最初の成功後は resume を使用
                         既定は claude -p --output-format stream-json --verbose
                         初回は --session-id {id}、継続は --resume {id}
                         既定の claude -p は読み取りのみ（Claude Code 側で許可済みの操作は除く）
                         両設定に --permission-mode acceptEdits で編集を許可
                         未編集バッファはディスクの変更に追従 (Reverted)。編集済みは保存時に確認

[Org / org-roam]  （.org ファイルで。ノートは org-roam-directory、既定 ~/org-roam）
M-x olivetti-mode        本文を中央へ寄せる表示を切替 (olivetti-body-width 既定 100、olivetti-languages で自動有効化)
M-x font-install         カタログからフォントを取得 (RinMincho / Nerd Fonts Symbols)。HTTPS、ZIP と各ファイルの SHA-256 を検証。C-g で中止
  font-install-dir       既定 "~/.darger-fonts/"。他のアプリと共有するなら macOS では "~/Library/Fonts" も指定可
  font-auto-install      既定 'ask。小説用フォントの不足を一度確認。t で自動取得、nil で確認しない。取得後は再起動不要
M-x novel-mode           小説モードを切替: 倫明朝 (https://rinmincho.pages.dev/) で縦書き。バッファごと、行番号なし
                         down / up 次 / 前の文字  left / right 次 / 前の列  C-v / M-v 列単位で 1 画面  C-l 列を中央 → 右端 → 左端
                         C-n / C-p も ← → と同じく 1 列ずつ (列内の位置は保つ)。ホイールは列単位、クリックはその文字へ
M-x novel-format         選択範囲 (未選択なら全文) の英字・記号を全角化、数字を漢数字化 (2 桁は縦中横)、リーダー・ダッシュを偶数化、閉じ括弧前の句点と感嘆符・疑問符後の空白を整形、hh:mm は hh時mm分 に。小説モード外でも可、undo 1 回で戻す
  novel-display-rules    既定 t。縦書きの表示だけに整形規則を適用し、本文・保存ファイルは入力のまま。nil で原文表示。IME 入力中の行は整形しない
  novel-font             既定 "RinMincho-Regular.ttf" (フォント置き場から探す。パスも可)。読めなければ通常のフォント
  novel-bold-font        既定 "RinMincho-Bold.ttf"
  novel-vertical         既定 t。nil で横書き (novel-body-width 既定 80 セルで中央寄せ)
  novel-column-spacing   列の間隔、文字の何倍か。既定 1.7
  novel-font-scale       縦書きの文字の大きさ。既定 1.25
  novel-languages        自動で有効にする言語。既定 nil。例 '("Org")
  novel-file-suffixes    自動で有効にするファイル名の末尾。既定 nil。例 '(".novel" ".txt")
C-c C-t                  見出しの TODO を巡回 (org-todo-keywords。選択キーがあれば 1 キー選択)
C-c C-c                  チェックボックス [ ] / [X] を切り替え
M-Enter                  同じ階層の見出し・項目を下に追加（本文行では見出しを作る）
M-left / M-right         見出しの階層を上げる / 下げる
M-up / M-down            サブツリーを上 / 下の兄弟と入れ替え
TAB / Shift-TAB          見出しの折りたたみ（FOLDED → CHILDREN → SUBTREE）/ 全体（OVERVIEW → CONTENTS → SHOW ALL）
                         #+startup: folded のファイルは折りたたんで開く。検索や移動で隠れた行に着くと開く
C-c C-j                  見出し一覧から移動（C-g で元の位置）
C-c C-o                  リンクを開く（id: / file: / URL / *見出し）
C-c .                    今日の日付 <2026-10-07 Wed> を挿入
C-c n f                  ノートを題名で検索して開く（無ければ作成。M-Enter で入力どおり）
C-c n i                  ノートへのリンク [[id:…][題名]] を挿入（無ければ作成）
C-c n c / C-c n t        題名とテンプレートからノートを作成 / #+filetags: にタグを追加
C-c n g                  ノートのグラフをブラウザで開く
C-c n l                  このノートへのバックリンク一覧（C-g で元の位置）
C-c n d                  今日のデイリーノート daily/日付.org を開く
C-c n j                  今日のデイリーに時刻の見出しを足す
C-c n s                  Org ディレクトリを全文検索 (M-x consult-ripgrep はプロジェクト)
C-x p f / p / b          プロジェクトのファイルを開く / プロジェクト切替 / プロジェクトのバッファ
C-c p                    projectile hydra: f ファイル  p 切替  b バッファ  s grep  r rgrep  v magit  d dired  l 場所を聞く  q
C-x v ] / C-x v [        HEAD 差分: 次 / 前の塊へ (diff-hl-next-hunk / diff-hl-previous-hunk)
C-x v =                  現在の塊の unified diff を読み取り専用表示 (q:閉じる)
M-x diff-hl-mode          HEAD 差分の印を切替。緑▎追加 / 黄▎変更 / 赤▁削除。未保存編集も反映
                         (setq diff-hl-mode nil) で無効化。未追跡・リモート・2万行超は対象外
C-x g                    Git status (*magit*): HEAD / upstream / 未追跡 / 未ステージ / ステージ済み / 履歴
  TAB / C-i              差分・節を開閉 (差分内では閉じてファイル行へ)。S-TAB は全差分を開閉
                         未ステージは index と、ステージ済みは HEAD と比較。未追跡は全行追加 (大きい/バイナリは説明のみ)
  s / u                  ファイル・ハンクを stage / unstage (未追跡はファイル単位、見出しでは全件)
  Enter / M-,            ファイル・差分の変更後の行へ移動 / *magit* の元の位置へ戻る (削除行は最も近い行へ)
  r / k                  ファイルを開き HEAD とレビュー / 未ステージの変更を y/n 確認後に破棄
  c / P / F              メッセージを入力して commit / push / pull --ff-only
  n / p / g / q / ?      行移動 / 更新 / 離れる / キー一覧 (Git 操作は保存済みの内容が対象)
                         差分・節の開閉状態は g や stage / unstage 後も維持
C-c l                    エージェントに「どこ?」と聞き、答えを *places* (grep バッファ風) で開く
  n / p / Enter / o / q  場所を移動 (隣のウィンドウが追従) / そこへ移動 / 編集切替 / 離れる (普通のバッファ。C-x o 可)
M-x grep-mode            今のバッファを Grep モードに (-*- mode: grep -*- や grep 出力風のファイルは自動)
M-x rgrep                プロジェクトを検索して結果を *grep* バッファに (n / p で辿る)
M-x agent-references     今のバッファ (チャットの記録など) が挙げる path:line を一覧で開く
M-x org-id-get-create    ファイルに ID を付けてノートにする
C-c j                    日報 (org-journal)。org-journal-dir の今日のファイルに時刻見出しを足す
                         org-journal-condition-prompt t なら体調 [1-5] を 1 キーで聞く (★)
                         org-journal-dir は /ssh:HOST:~/path でもよい (SSH 越しに読み書き)
C-c q                    日報に 1 行クイック追記 (バッファはそのまま。Journal: で入力、体調は聞かない)
                         時刻書式が改行で終わるなら入力は時刻見出しの下の行に (C-c j と同じ配置)
                         system-time-locale "C" で英語の曜日・月名、"ja_JP.UTF-8" で日本語 (未設定は LANG かシステム言語)
                         org-journal-add-id 'auto (既定): org-roam-directory 内の日報に ID を付ける。t 常に、nil 付けない
                         org-journal-quick-add-headline "** 今日の出来事" でその節の末尾へ (yuruorg と同じ)
C-c t                    capture。入力を org-capture-file の org-capture-headline の下に追記
C-M-e / C-c e            Eagle の画像をキーワード / フォルダから選んで [[file:~/…]] を挿入
C-M-y                    クリップボードの画像を img/日時.png に保存して [[file:img/…]] を挿入
M-x org-agenda           org-agenda-files の今日の予定・期限・TODO を一覧 (Enter で移動、C-g で戻る)

[シェル]
C-c s                    *shell* を開く (comint 風。Enter で送信、C-c C-c 割り込み、C-d で EOF)
M-x term                 *terminal*: 全画面対応の端末 (全キーをプログラムへ。C-x / C-c は darger)
  C-c C-j / C-c C-k      行モード (普通に編集し Enter で送る。SKK 可) / 文字モードに戻す
C-c C c / C-c C t        Claude Code を右のウィンドウで起動・フォーカス / 隠す・出す
C-c C n / C-c C r / C-c C f  新セッション / リージョンを送る / このファイルを見てと送る
M-x claude-code-mention   ファイル・選択範囲を IDE の at-mention として渡す（既存キーは変更なし）
  Claude ⇄              IDE 接続中。openDiff は y/k、q で確定、a で全部採用、C-g で却下
                         全ハンクの y でも確定。編集・部分採用した本文を Claude に返して保存させる
                         (setq claude-code-ide nil) で無効（既定 t）。再有効化後は Claude 端末を再起動
                         claude-code-ide-tools のリストで MCP ツールを制限（既定は全部、nil は無し）
                         darger_ の定義・参照・本文・バッファ・imenu・Org agenda・プロジェクトは読み取り専用
                         診断は LSP と *compilation*。任意のシェル書き込みは openDiff の対象外

[背景シェーダー]  （.glsl バッファで。(background-shader "path") を ~/.darger.el に）
C-c C-c                  このバッファを背景シェーダーとして適用（保存・外部変更でも再適用）
C-c C-o                  絵だけ ↔ うっすら背景（background-shader-dim、既定 0.6）
C-c C-k                  解除。エラーは *shader* バッファとエコー行に

[その他]
C-g                      操作を中断
F1                       このヘルプを表示 / 閉じる
M-x dashboard            起動画面 (DARGER ロゴ、メニュー j/J/t/a/u/f/p/g/s/m、最近のファイル 1-9 0、理解負債のフッター)
M-x darger-update        GitHub に新しいコミットがあれば取り込んで再ビルド
                         実行中は Updating darger ... をエコー欄に表示、C-g で中止
                         結果: up to date / updated to ハッシュ（要再起動）/ failed
                         各手順の出力は *darger update* バッファ（C-x b）
                         対象は実行ファイルのあるチェックアウト。ローカルの
                         未プッシュコミットと衝突する場合は取り込まない
設定                     darger-source-directory（既定: 実行ファイルの場所）
                         darger-build-command（既定: nimble -y build -d:release）
F2 g / l / 0             文字の拡大 / 縮小 / 元に戻す（連打可。hydra。有効中は head の箱が出る）
                         自分の hydra は ~/.darger.el に (defhydra "C-c w" "windows" '(("o" other-window "other") ...))
C-c ,                    設定ファイル ~/.darger.el を開く
M-x                      コマンド名を入力して実行
M-:                      Lisp 式を評価
ミニバッファ             C-a C-e C-f C-b C-k C-y が使える
                         Enter で確定、C-g で中止
候補一覧                 空白区切りの語を順不同で絞り込み
                         C-n / C-p で選択、C-v / M-v で 10 件
                         Tab で候補を入力に、Enter で選択を確定
                         M-Enter で入力どおりに確定
確認プロンプト           y または n のあと Enter

設定ファイル: ~/.darger.el
  (global-set-key "C-c f" 'forward-word)
  (local-set-key "n" 'next-line)  ; 現在のバッファだけ。グローバルな割当より優先
  (buffer-read-only t)           ; 文字入力・編集を拒否。nil で解除。移動や検索は可能
  (setq frame-alpha 0.85)  ウィンドウ全体を半透明に (macOS。1 で不透明)
  (setq agent-command "...")
  (load-theme "catppuccin")    ; 既定は modus-vivendi
  (set-font "/path/mono.ttf")  ; 主フォント。DARGER_FONT と既定より優先、読めなければ現状維持
  (set-text-gamma 2.0)  ; 文字の濃さの補正。既定 2.0、範囲 1.0〜3.0、1.0 で無効
  (set-fallback-fonts "/path/a.ttc;/path/b.ttf")  ; 代替フォントを ; 区切りで置き換え
  (rss-feed "https://example.com/feed.xml")
  (setq fetch-command "curl -sSL --max-time 30 --compressed")
  (setq darger-build-command "nim c -d:release --outdir:. src/darger.nim")
"""
