# darger

Windows 11 と Linux 向けの小さな GPU テキストエディタです。Nim 2.2.10 以降でビルドします。
Windy がウィンドウ、OpenGL コンテキスト、入力、クリップボードを受け持ち、Pixie が
グリフをラスタライズして Boxy の GPU アトラスに載せます。macOS はコンパイルは通りますが
未検証です。`agent-command` は `claude -p --output-format text` をそのまま使えます。

C-c a (`agent-prompt`) は現在のファイルと指示を `agent-command` に送って一回限りの編集を
行い、diff レビューを開きます。C-g で中止します。C-c c (`agent-chat`) は代わりに
`Agent chat (<ルートディレクトリ名>): ` と尋ね、プロジェクトの最上位ディレクトリで複数ターンの
会話を行います。最上位とは `.git` を持つ最も近い祖先ディレクトリ、なければファイルの
ディレクトリです。チャットバッファからはそのチャットのルートを使い、パスを持たない他の
バッファからは作業ディレクトリから探し、見つからなければそのディレクトリを使います。

ルートごとにメモリ上のセッションと、`*agent <ルートディレクトリ名>*` という名前の Markdown
トランスクリプトがあり、C-x b で開けます。C-c c Enter をテキストなしで押すと、何も送らずに
既存のトランスクリプトを開きます。メッセージはそのまま stdin に渡され、返答は Markdown と
コードフェンスを保ちます。両コマンドを通じて同時に動くエージェントは一つだけです。C-g は
キャンセルを記録し、失敗はトランスクリプトに現れます。返答が来ても別のバッファから切り替わる
ことはありません。トランスクリプトを kill すると会話は忘れられ、保留中の返答も捨てられます。
トランスクリプトは保存を求めず、チャット履歴はディスクに保存されません。
`M-x agent-chat-new` は現在のルートのトランスクリプトを空にしてセッションをリセットします
(その会話が実行中なら拒否されます)。

`M-x acp-chat` は [ACP v1](https://agentclientprotocol.com/protocol/v1/overview)
エージェントを選び、プロジェクトルートで起動します（前回の選択を入力済みにします）。
セッションごとの読み取り専用 `*acp:<agent>:<project>*` に、メッセージ・ツールの種類／状態／題名・
色付き差分・計画のチェックリストを逐次表示します。Enter または `M-x acp-chat` で次の入力、
`M-x acp-toggle-thoughts` で薄色の思考を開閉、バッファ内の C-c C-k で中止します。
`M-x acp-chat-new` は別セッションを作ります。最終セッション ID はエージェント／プロジェクトごとに
`~/.darger-acp-sessions.json` に保存し、再接続時は対応エージェントだけ `session/load` で再開します。

権限要求は `*acp-approval*` に詳細を表示し、番号1キーで allow once / always / reject などから
選びます。差分があれば先に一時バッファでレビューします（y/k、q で終了後に権限選択）。
ファイル読み取りは未保存のバッファ内容も返します。書き込み要求は別途 y/k でレビューし、q で
確定して採用分を保存します。全却下やレビュー中の競合はエージェントにエラーを返します。
差分のない空ファイル作成や未保存内容の保存は y/n で確認します。
対象ファイルはリンク解決後もプロジェクト内に限ります。端末は読み取り専用 `*acp-terminal*` に表示し、
権限要求とは別の y/n で実行を確認します（`acp-terminal-confirm` は既定 t、nil で確認なし）。
`(setq agent-backend 'acp)` で行コメント・`agent-plan`・`compile-ask-agent` を現在の ACP セッションへ
送れます。計画段階では ACP の書き込みと端末作成を拒否します。既定の送り先は従来の `cli` です。

ACP の stdio 接続は現時点では macOS/Linux 対応です。エージェントの導入・認証は別途必要です。
[ACP レジストリ](https://github.com/agentclientprotocol/registry) で確認した既定値は次のとおりです。

```lisp
(setq acp-agents '(("claude" . "npx -y @agentclientprotocol/claude-agent-acp")
                   ("codex" . "codex-acp") ("gemini" . "gemini --acp")))
```

既定の `npx -y` は起動時に未導入のアダプタを取得し得るため、取得を避ける場合は導入済みの実行ファイルを
指定してください。ACP 経由の書き込みはレビューを通しますが、このクライアントは端末コマンドや
エージェント独自のファイル操作を隔離しません。それらの直接書き込みには ACP レビューを強制できません。
チャットの更新描画は既存部品を共有し、従来の CLI チェックポイントとは別に動作します。

各チャットターンの直前にファイルのチェックポイントを保存します。
`M-x agent-checkpoints` は番号・時刻・プロンプトの先頭・変更ファイル数の読み取り専用一覧です。
Enter でそのターンの差分を branch-diff と同じ形式で表示し、`r` でターン直前の状態への
巻き戻しを `y` / `k` でレビューします（各ファイルの確定は `q`、一覧の `q` は閉じる）。
巻き戻し前の状態も保存するため、同じ一覧からやり直せます。Git では `stash create` と
`refs/darger/checkpoints/<session>/<n>` を使い、index・作業ツリーを変えずに保存します。
未追跡ファイル・プロンプトの先頭・メタデータは `~/.darger-checkpoints/` に保存し、
Git 外や初回コミット前では元のファイル内容もコピーします。保持数はセッションごとに最新50件です。
対象はプロジェクトのファイル一覧です（Git の無視対象、Git 外の隠し・ビルドフォルダは除外）。
巻き戻しではバイナリ・シンボリックリンク・未保存／読み取り専用バッファを飛ばし、
レビュー中に変わったファイルも上書きしません。戻すのはファイルだけで、index と会話は戻しません。
Claude Code の会話を巻き戻すときは Claude Code の `/rewind` を使ってください。

チャットの返答はライブで表示され、ツール名と短い要約が Markdown の引用行として、プロセスの
実行中は末尾に `...` が付いて現れます。思考とツール結果は隠されます。完結した出力行だけが
表示されます。通常のプレーンテキストを返すエージェントコマンドも動作します。キャンセルや
失敗があっても、それまでに受け取った出力は残ります。カーソルは最初は最下部にあり、最終行に
いる間は新しい出力を追いかけます。上に移動すれば追従せずに読めます。更新は undo 履歴に
追加されません。チャットと一回限りのエージェントの両方で、経過時間 (`Agent running 1:23`)
がエコー行に表示され、チャットでは最新のツール活動も出ます。

ターンの完了・失敗時はモードラインに `agent ✓ done` / `agent ✗ failed` を表示し、
キー入力または対象バッファに戻ると消えます。Darger が前面にない場合は macOS 通知も出します
（Linux は `notify-send` があれば使用、Windows はモードラインのみ）。端末の BEL / OSC 9 /
OSC 777 通知も同じ方法で知らせますが、前面でその端末を表示中なら通知しません。
`(setq agent-notify nil)` で無効化、`(setq agent-notify-sound "Glass")` で macOS の通知音を
指定できます（既定は nil、音なし）。

`M-x agent-rules` は user → 上位ディレクトリ → プロジェクトの順に、ルールのスコープ・パス・
行数を読み取り専用バッファに表示します。対象は `CLAUDE.md`、`.claude/CLAUDE.md`、`AGENTS.md`、
`.cursor/rules/*.mdc`、`.github/copilot-instructions.md`、`CLAUDE.local.md` と、
`~/.claude/CLAUDE.md` / `~/.codex/AGENTS.md`。ユーザールールは行数だけを数え、開くまで本文を
保持・表示しません。Enter で開き、M-, で戻り、g で更新、q で一覧を離れます。
複数クライアントの探索順を示す一覧で、条件付きルールの適用判定は行いません。
`M-x agent-remember` は1行と追記先を受け取り、末尾の `- text` を追加ハンク1つでレビューします。
既定の追記先はプロジェクトの `CLAUDE.md`、なければ `AGENTS.md`、両方なければ新規 `CLAUDE.md`。
y で採用、k で却下、q / Enter で確定します。開いているファイルはバッファに反映して未保存のまま、
未オープンなら承認後に保存します。レビュー中に対象が変わると追記を中止します。

デフォルト (`~/.darger.el` で上書きできます) は次の通りです。

```lisp
(setq agent-chat-command "claude -p --output-format stream-json --verbose --session-id {id}")
(setq agent-chat-resume-command "claude -p --output-format stream-json --verbose --resume {id}")
```

すべての `{id}` はセッションのランダムな UUID に置き換えられます。resume コマンドは
返答が成功した後にだけ使われ、最初のメッセージが失敗した場合は最初のコマンドで再試行します。
このデフォルトでは `claude -p` はプロジェクトを読めますが、誰にも確認を求められないため、
Claude Code の設定で既に許可されていない限りファイルの編集やコマンドの実行を拒否します。
両変数に `--permission-mode acceptEdits` を加えると編集が許可されます。自分では編集していない
バッファはファイルに追従します。エージェント (や他の何か) がディスク上で変更すると、darger は
1 秒以内に読み直します (`Reverted NAME`。undo 1 回で元のテキストに戻せます)。編集済みの
バッファはあなたのテキストを保ち、ディスク上で変わったファイルへの C-x C-s はまず
`NAME changed on disk; save anyway? (y or n)` と尋ねます。`M-x revert-buffer` は編集を捨てて
ファイルを読み直します。

```powershell
nimble build -d:release
.\darger.exe [file...]
nim r tests/tbuffer.nim
```

```sh
nimble build -d:release       # または: nimble install -d && nim c -d:release --outdir:. src/darger.nim
./darger [file...]
nim r tests/tbuffer.nim
nim r tests/tfileio.nim   # POSIX の保存動作
nim r tests/trecent.nim
nim r tests/tbuffers.nim
nim r tests/tcomplete.nim
nim r tests/tsyntax.nim
nim r tests/thtml.nim     # Web ビューア用の HTML レイアウト
nim r tests/tfeed.nim     # RSS / Atom の解析
nim r tests/tfetch.nim    # curl ダウンロード (curl が必要。file:// URL を使う)
nim r tests/tupdate.nim   # ローカルの bare リポジトリに対する自己更新 (git が必要)
nim r tests/torg.nim      # Org 構造と org-roam ノート
nim r tests/tfootnote.nim # Org 脚注の解析・挿入・診断
nim r tests/tfootnotenav.nim # 脚注コマンド・移動・プレビュー・undo
nim r tests/tterm.nim     # シェル出力のテキスト化と pty (/bin/sh が必要)
nim r tests/tscreen.nim   # 端末の画面モデルとキー列
nim r tests/tpanes.nim    # ウィンドウ配置
nim r tests/tshader.nim   # 背景シェーダーのソース
nim r tests/tgrep.nim     # rg / grep の出力解析と実検索
nim r tests/teagle.nim    # Eagle API の解析とリンクパス
nim r tests/tproject.nim  # プロジェクトのファイル列挙 (git / 素) と既知プロジェクト
nim r tests/tmigemo.nim   # migemo のローマ字 → かな → 辞書語
nim r tests/tpictures.nim # pixie が読めない画像の PNG 変換キャッシュ
nim r tests/tchanges.nim  # 2 時点のスナップショット間で変わったプロジェクトのファイル
nim r tests/texecpath.nim # GUI 起動向けにログインシェルの PATH を取り込む
nim r tests/tplaces.nim   # grep-mode 風の places 一覧
nim r tests/tledger.nim   # 理解台帳のエントリと用語集
nim r tests/tfontinstall.nim # カタログ、SHA-256、ZIP 検証・配置 (オフライン)
nim r tests/tnovel.nim    # 縦書きの列、禁則、スクロール、フォントの vert 表
nim r tests/tmonkey.nim   # ファズ: Buffer、SKK、Lisp、HTML、端末、ペインにランダム入力
tests/editormonkey/run.sh 1 16 300   # エディタ全体: seed ごとにランダムなコマンド列 (ウィンドウが開く)
```

## macOS の darger.app

`nimble app` はリリースビルドを行い、そのコピーを中に入れた `~/Applications/darger.app` を
組み立てて LaunchServices に登録します。これで Spotlight、Dock、Finder の「このアプリケーションで
開く」(プレーンテキスト、ソースコード、Markdown、`.org`)、`open -a darger file.org` から darger を
開けます。チェックアウトのバイナリを直接動かさずコピーするのは、macOS が `~/Documents` (Desktop、
Downloads も) 配下の実行ファイルの LaunchServices 経由の起動を、プライバシーの許可ダイアログの
後にしか通さず、署名のないビルドではそのダイアログが出ないためです。起動は最初の命令の前で
止まり、同じバイナリでもターミナルからは普通に動きます。バンドルの `darger` はチェックアウトの
場所を `DARGER_SOURCE` に記録してコピーの `darger-bin` を起動するスタブなので、`M-x darger-update`
はチェックアウトを見つけられ、バンドルから起動した場合は `nimble -y app` でビルドしてコピーも
更新します。手で `nimble build` した後は `nimble app` をもう一度実行してください。この経路で
開いたファイルは引数ではなく Apple Event で届きます (AppKit はコマンドライン引数も同じ形で
報告するので、それは捨てます)。windy の macOS バックエンドのパッチ版
(`patches/windy/macos/platform.nim`) がそれを受け取り、エディタがダッシュボードの代わりに開きます
(起動中の darger があればそこへ)。こうして起動するとウィンドウがフォーカスも取ります。最近の
macOS では、他のプログラムから素の `./darger` を起動してもフォーカスは来ません。スクリプトからは
`open -n -W -a darger --args FILE` で、FILE を開いた新しいインスタンスを起動して閉じるまで
待てます。

Finder、Spotlight、Dock から起動したとき、darger はログインシェルの PATH (`$SHELL -l -c 'printf %s
"$PATH"'`) を取り込み、存在する定番のツールディレクトリ (Homebrew、`~/.local/bin`、`~/.bun/bin` など) を
足します。macOS はアプリに最小限の PATH しか渡さないため、そのままだと `agent-command` の `claude` や
`rg`、`git` が「not found」になるからです。

## darger の更新

`M-x darger-update` は GitHub に新しいコミットがないか確認し、あれば pull してバックグラウンドで
エディタを再ビルドします。実行中の実行ファイルを含むチェックアウト
(`(setq darger-source-directory "~/src/darger")` で上書き可能) に対して動作し、そこは
`darger.nimble` を持つ git clone である必要があります。手順は `git fetch`、upstream ブランチとの
比較、`git merge --ff-only`、そして `darger-build-command` (デフォルト
`nimble -y build -d:release`。nimble が古すぎる場合は上記の `nim c` の行を設定してください)
です。エコー行には `Updating darger  checking GitHub 0:03  C-g:cancel` (続いて `pulling`、
`building`) と表示され、C-g で実行中のステップを止められます。各ステップのコマンドと出力は
`*darger update*` バッファ (C-x b) に入りますが、そこへ切り替わることはありません。結果は
`darger is up to date`、`darger updated to <hash> (N commits): restart to use it`、
`darger update failed: ...` のいずれかです。GitHub にないローカルコミットがマージで上書きされる
ことはありません。upstream に新しいコミットがなければ最新扱いになり、あれば
`local commits diverge from GitHub` で更新が止まります。git は認証情報を尋ねません
(`GIT_TERMINAL_PROMPT=0`)。Windows では実行中の `darger.exe` をビルド前に `darger.old.exe` に
リネームし、ビルドが失敗したら戻し、次回起動時に削除します。`~/.darger.el` に
`(darger-update)` と書けば、起動と再読込のたびに確認します。

0.24 より古い Nimble (例: Nim 2.2.10 に同梱の 0.22.x) は `cannot open file: opengl` で
失敗します。代わりに `nim c` の行を使ってください。

Linux では windy は X11 + GLX のみを使うため、Wayland セッションには XWayland が必要です。
libX11、libXext、libXcursor、libGL.so.1 は起動時に dlopen で読み込まれます (`ldd` には
出ません)。Arch なら `libx11 libxext libxcursor libglvnd mesa xorg-xwayland`、Debian なら
`libx11-6 libxext6 libxcursor1 libgl1` です。`config.nims` は Linux でのみ、`patches/windy` にある
windy 0.5.0 の X11 バックエンドのパッチ版を `patchFile` で差し替えます
(`patches/windy/README.md` を参照)。windy は 0.5.0 に固定されています。

ウィンドウにはシステムのタイトルバーも枠もありません。darger は独自のタイトルバーを
テキスト 1 行分の高さで描きます。中央にバッファ名、最小化・最大化・閉じるボタン (macOS では左、
それ以外では右) があります。左ボタンでどこをドラッグしてもウィンドウが動き、右端か下端
(6 px) または右下隅 (32 px) をドラッグするとリサイズし、タイトルバーのダブルクリックで
最大化を切り替えます。最大化はタスクバーを含む画面全体 (macOS ではメニューバーと Dock の
脇の領域) を覆います。テキストをクリックするとそのウィンドウが選択されてカーソルがそこに移り
(マークは解除)、ホイールはポインタの下のウィンドウを 1 ノッチ 3 行スクロールします。カーソルは
Emacs と同様、画面内に留まるのに必要な分だけ動きます。マウスはそれ以外には何もしません。macOS では windy 0.5.0 が
ボーダーレスウィンドウの `canBecomeKeyWindow` オーバーライドを誤ったセレクタで登録するため、
そのウィンドウはキーボードフォーカスを取れません。上記のパッチ版バックエンドが正しい
ものを登録します (windy を上げたら再確認してください)。macOS 自体が C-SPC を
「前の入力ソースを選択」(システム設定 > キーボード > キーボードショートカット > 入力ソース)
に、C-矢印を Mission Control に取っています。それらを切るか、`~/.darger.el` で `mark` を
別のキーに割り当ててください。Option は多くのキーで特殊文字を入力するため、macOS では
Command キーが Meta です (`meta-modifier` は `"cmd"`。システムは Cmd-Tab と Cmd-Space を
保持します)。`~/.darger.el` に `(setq meta-modifier "alt")` と書けば他の OS と同じく Option が
Meta になります。C-x C-c で終了します。Windows ではビルドは GUI プログラム
(`config.nims` の `--app:gui`) なので背後にコンソールは開かず、stderr のメッセージは
表示されません。

ファイルなしで起動すると、エディタは `*scratch*` を開き、その上にダッシュボードを表示します。nvim の
スタート画面風で、DARGER のロゴ (フォントに依存しないよう塗りつぶしのセルと影で描画) とその下の一行、
中央寄せのメニュー (右側に実際のキー: `j` 日報、`J` 日報クイック追記 (`q` はダッシュボードを閉じる
キーなので大文字)、`t` capture、`a` agenda、`u` understanding、`d` ブランチ差分、`f` ファイルを
開く、`p` プロジェクト、`g` エージェントチャット、`s` シェル、`m` マニュアル)、最近のファイル、日付・
件数・理解負債のフッターが並び、ウィンドウの大きさに合わせて配置し直されます。選択行は帯で強調され、
C-n / C-p や矢印で選び、Enter で実行、メニューキーやラベルで即実行です。それ以外の割り当て済みの
キー (C-c u、C-c p、C-x g、M-x など) はダッシュボードを閉じてそのまま実行されます。
まず「Today」として 1 キーのコマンド (`j` 今日の日報、`t` タスクを capture、`a` アジェンダ、`s`
シェル)、続いて最近のファイルを最大 10 件、1-9 と 0 のラベル付きで並べます (HOME は `~` で表示、
長いパスは左から切り詰め)。C-n / C-p / 矢印で項目間を移動し、Enter か項目のラベルで開きます (もう
存在しないファイルは報告され、ダッシュボードはそのまま残ります)。q、C-g、Escape で閉じて
`*scratch*` に戻り、C-x C-f でファイルを尋ね、F1 でマニュアルに切り替え、C-x C-c で終了します。
`M-x dashboard` で開き、`dashboard` に割り当てたキーで閉じることもできます。デフォルトでは
何も割り当てられていません。一覧は `~/.darger-recent` (1 行に 1 つの絶対 UTF-8 パス、新しい順、
最大 30 件、アトミックに書き込み) にあります。コマンドライン、C-x C-f、`find-file` から
訪れた既存のファイルと、保存したすべてのファイルが先頭に移動します。`*scratch*` は記録されず、
一覧の読み書きエラーは無視されます。

F1 (または `M-x help`) は、プロンプトとレビューの外で内蔵マニュアル (日本語) を切り替えます。
その中では移動キーと C-v / M-v / PageDown / PageUp / C-l でスクロールし、q、Enter、Escape、
C-g、F1 で閉じ、C-x C-c で終了します。編集中のバッファには触れません。

UTF-8 ファイルは保存時に CRLF/LF を保ちます。存在しないファイルを開くと、そのパスに結び付いた
空のバッファができます。UTF-8 BOM はファイルの接頭辞として保たれ、編集可能な文字にはなりません。
保存はターゲットの隣に一意な一時ファイルを書き、検査してフラッシュしてからターゲットを
置き換えます。途中で失敗したら一時ファイルは削除され、元のファイルは無傷で、バッファは
変更済みのままです。ディレクトリをターゲットにすることは拒否されます。Linux/macOS では
読み取り専用ファイルは拒否され、シンボリックリンクはリンク先に書き込まれ、ファイルモード
(と許される場合は所有者) が保たれ、find/write プロンプトで `~` が展開されます。

フォントを選ぶには `$env:DARGER_FONT = 'C:\path\to\monospace.ttf'` (POSIX:
`DARGER_FONT=/path/mono.ttf DARGER_FALLBACK_FONTS=/usr/share/fonts/noto-cjk/NotoSansCJK-Regular.ttc ./darger`)
を設定します。デフォルトの主フォントは、どの OS でもまず Iosevka Nerd Font Mono
(`IosevkaNerdFontMono-ExtraLight.ttf`、次に `-Light`、次に `-Regular`。Linux では
`/usr/share/fonts/TTF` と `~/.local/share/fonts`、Windows ではユーザーごとのフォルダと
`C:\Windows\Fonts`、macOS では `~/Library/Fonts`)、次にユーザーごとの HackGen Console NF、
Cascadia Mono、Consolas、Courier New (Windows)、次に DejaVu Sans Mono、Liberation Mono、
Noto Sans Mono、Adwaita Mono (Linux)、Menlo のパスの順です。Linux では `fc-match monospace` が
最後の手段です。`DARGER_FALLBACK_FONTS` はどの OS でも `;` 区切りの TTF/OTF/TTC パスを受け付け、
デフォルトでは Windows で BIZ UD Gothic、Yu Gothic、MS Gothic、Malgun Gothic、Segoe UI Emoji、
Segoe UI Symbol を、それ以外で Noto Sans CJK、Noto Sans Symbols 2、Hiragino を、さらに Linux では
日本語と韓国語の `fc-match` の結果を試します。カラー絵文字フォント (CBDT、sbix) は
未対応です。読めないフォントは stderr にメッセージを出してスキップします。TTC ファイルは
最初のフェイスを使います。`~/.darger.el` でもフォントを選べます。`(set-font "path")` は
そのファイルを主フォントにし (`DARGER_FONT` とデフォルトより優先)、フォールバックは保ちます。
`(set-fallback-fonts "path;path")` はフォールバックを置き換えます。どちらもいつでも (M-: でも)
使え、読み込めないフォントは現在のフォントをそのままにして、エコー領域に
`Cannot load font …` と報告します。

`(set-text-gamma 2.0)` は文字の濃さを補正し、細い線を見やすくします。
デフォルトは 2.0、設定範囲は 1.0〜3.0 で、1.0 にすると補正を無効にします。

テキストは 16 ピクセル × ウィンドウの DPI スケール × ズームで、フォールバックのベースラインは
揃えられます。`DARGER_SCALE` (例: `2`) で DPI スケールを上書きできます。Linux で windy が 1.0 を
報告する場合 (`Xft.dpi` のない X11、XWayland) は、設定されていれば `GDK_SCALE` を使います。
F2 は粘着ズーム (Emacs の `hydra-zoom` のようなもの) を始めます。`g` で拡大 (x1.1)、`l` で縮小、
`0` でリセットし、F2 なしでキーを繰り返せます。別のキーを押すとズームを抜けて通常通り実行
されます (C-g は抜けるだけ)。ズームは 50%..400% の範囲に収まり、エコー領域に表示されます。
Emacs の `internal-border-width` 32 と同様に、テキスト領域、モードライン、エコー行は
32 ピクセル × DPI スケールの枠 (ズームされない) だけ内側に寄り、小さなウィンドウでは縮みます。

デフォルトの配色は modus-vivendi (Emacs の modus-themes と同じ黒背景) です。
`(load-theme "catppuccin")` で以前の Catppuccin Mocha の配色に切り替え、
`(load-theme "modus-vivendi")` で戻せます。いつでも (M-: でも `~/.darger.el` でも) 使えます。
未知の名前は `No such theme: …` と報告します。

Git リポジトリ内のファイルでは、選択中のウィンドウのモードラインに ` git:<ブランチ名>` も
表示します（detached HEAD では短いコミットハッシュ）。worktree にも対応し、Git コマンドを
起動せず、最大1秒に1回、ブランチ情報の更新を確認します。

シンタックスハイライトは内蔵です (外部の文法ファイルやライブラリを使わないので、Windows でも
同じように動きます)。言語はファイル拡張子 (大文字小文字を区別しない) か、Python、Ruby、
シェルスクリプトの `#!` 行から決まり、モードラインに表示されます。Nim (`.nim .nims .nimble`)、
GLSL (`.glsl .frag .vert .fs .vs`)、
Python (`.py .pyi`)、Ruby (`.rb .rake .jbuilder .rabl .gemspec .ru .thor`、Gemfile、Rakefile、Capfile、Guardfile、`.pryrc .irbrc`)、GDScript (`.gd`)、
JS/TS (`.js .mjs .ts .tsx .jsx`)、C/C++ (`.c .h .cpp .hpp .cc`)、Rust (`.rs`)、Go (`.go`)、
Shell (`.sh .bash .zsh`)、Lisp (`.el .lisp .scm .clj`、`.emacs`)、JSON、TOML、
YAML (`.yaml .yml`)、Markdown (`.md .markdown`)、ERB (`.erb .rhtml`: HTML のタグ・属性・コメントに加え、`<% %>`
`<%= %>` `<%# %>` の中を Ruby として色付け。`.yml.erb` も対応)、
HTML (`.html .htm .xhtml`)、Vue (`.vue`)、Svelte (`.svelte`)、
XML/SVG/plist (`.xml .svg .plist .xsd .xsl .xslt`)、CSS (`.css`)、SCSS (`.scss`)、
Sass (`.sass`)、Less (`.less`)、SQL (`.sql`、キーワードの大文字小文字を区別しない)、
Haml (`.haml`)、Slim (`.slim`)、Dockerfile (`Dockerfile`、`Dockerfile.*`、`*.dockerfile`)、
Makefile (`Makefile`、`makefile`、`GNUmakefile`、`*.mk`)、INI/conf/env
(`.ini .cfg .conf .env .env.* .properties`、`.editorconfig .gitconfig .npmrc .yarnrc`)、
Procfile (INI と同様にキーを色付け)、GraphQL (`.graphql .gql`)、Org (`.org`) です。
Vue/Svelte は HTML として扱い、script/style 内の言語は個別に色付けしません。
`Gemfile.lock` と `.rspec`、それ以外の形式、`*scratch*` は
Text です。ファイルを開いたり書いたりした後に再判定されます。コメント、文字列、キーワード、
関数名と変数名、型、定数/数値、組み込みはテーマのフェイス (modus-vivendi では Emacs と同じく
fg-dim、blue-warmer、magenta-cooler、magenta、cyan、cyan-cooler、blue-cooler、magenta-warmer)
を取ります。トークナイザはテーブル駆動で近似的です。ブロックコメント、複数行文字列、
Markdown のフェンス、Org の `#+begin_src` ブロックは行をまたぎますが、本当の構文解析は
ありません。変更のたびにバッファ全体が再ハイライトされます (3000 行で数ミリ秒)。ヘルプ、
ダッシュボードのオーバーレイはプレーンのままです。

`show-paren-mode` と同様に、ポイントの後ろの括弧、なければ前の閉じ括弧が、対応する相手と
一緒にハイライトされます。`()`、`[]`、`{}`、`（）「」『』【】` が対象です。文字列やコメント内の
括弧は互いにしか対応しません。種類ごとに別々に数えるので `( [ ) ]` のような食い違いでも
対応し、探索は 5000 行離れたところで止まります。

ファイルバッファと `*scratch*` は左のガターに行番号を表示します。右揃え、最低 3 桁幅、
薄い色 (テーマの `lineNo`) で、カーソル行は明るく (`lineNoNow`)、その後に 2 セルの空きがあります。
オーバーレイ (ヘルプ、ダッシュボード、バッファ一覧、ファイラ、Web ページ、RSS 一覧) には行番号はありません。

CJK と対応する絵文字範囲は 2 セルを占めます。結合文字、異体字セレクタ、ジョイナー、
肌の色修飾子は 0 セルです。U+2600..27BF は Emacs と同じく 1 セルのままです。絵文字は
シェーピングなしのモノクロアウトラインで描かれます。ZWJ シーケンス、旗、キーキャップは
部品ごとに描かれます。欠けたグリフは中空の箱で表示されます。ファイル中のタブは 8 セル
ごとのストップで表示され、Tab キーは次の 4 セルストップまで空白を挿入します。長い行は
横にスクロールし、カーソルブロック全体が見えるようにします。IME の変換中テキストは
ハイライトされた背景でインラインに表示され、表示上の後続テキストを右にずらし、確定される
までバッファは変わりません。ネイティブ IME は Windows/macOS でのみ動きます。windy の X11
バックエンドには XIM がないので、Linux では fcitx/ibus、デッドキー、Compose は動きません。
内蔵の SKK (C-\ または C-x C-j) を使ってください。

`C-` は Ctrl、`M-` は Alt を意味します。左右どちらの修飾キーでも動きます。

| 操作 | キー |
| --- | --- |
| HEAD 差分: 次／前の塊・表示 | C-x v ] / C-x v [ / C-x v = |
| 文字 / 行の移動 | C-f / C-b / C-n / C-p、矢印 |
| 行頭 / 行末 | C-a / C-e、Home / End |
| 単語 / インデント位置 | M-f / M-b、M-m |
| バッファ先頭 / 末尾 | M-< / M->、C-Home / C-End |
| ページ / 再センタリング | C-v / M-v、PageDown / PageUp。C-l は中央/上/下を巡回 |
| 行番号へ移動 | M-g g / M-g M-g |
| 一致する行へジャンプ (consult-line) | M-g l |
| 言語サーバー: 補完 / ホバー | C-M-i (自動でも) / C-c h |
| 言語サーバー: 定義 / 戻る / 参照 | M-. / M-, / M-? |
| 言語サーバー: バッファを整形 | C-c = |
| 挿入 / 削除 | Enter / C-m / C-j、Tab / C-i、Backspace / C-h、C-d / Delete |
| 行を開く / 入れ替え | C-o / C-t |
| 行 / 単語 / 前の単語を kill | C-k / M-d / M-Backspace |
| 単語を大文字 / 小文字 / 先頭大文字 | M-u / M-l / M-c |
| マーク切替 / 交換 / 全選択 | C-SPC または C-@ / C-x C-x / C-x h |
| リージョンを kill / コピー | C-w / M-w |
| yank / 直前の yank を巡回 | C-y / M-y |
| undo | C-/、C-_ (Ctrl+Shift+Minus)、C-x u |
| 開く / 保存 / 別名保存 / 終了 | C-x C-f / C-x C-s / C-x C-w / C-x C-c |
| ウィンドウを下 / 右に分割 | C-x 2 / C-x 3 |
| 他のウィンドウ / ウィンドウを消す / 他を消す | C-x o / C-x 0 / C-x 1 |
| ファイルツリー開閉 / ツリーとファイル間の移動 | C-x t t / M-0 |
| ウィンドウを縦に広げる / 横に広げる / 狭める / 均等化 | C-x ^ / C-x } / C-x { / C-x + |
| 他のウィンドウにバッファ / ファイル | C-x 4 b / C-x 4 f |
| その方向のウィンドウへ (windmove) | C-c 左 / 右 / 上 / 下 |
| インクリメンタル検索 前方 / 後方 | C-s / C-r。繰り返すと次 / 前 |
| キャンセル | C-g |
| SKK 日本語入力 オン / オフ | C-\ または C-x C-j |
| マニュアル (ヘルプ) オン / オフ | F1 |
| ダッシュボード (最近のファイル) オン / オフ | M-x dashboard |
| GitHub から pull して再ビルド | M-x darger-update |
| ズーム 拡大 / 縮小 / リセット (粘着) | F2 g / l / 0 |
| 初期化ファイル `~/.darger.el` を開く | C-c , |
| Web ブラウザ (eww) / RSS リーダー | C-c w / C-c r |
| GLSL バッファ: シェーダー適用 / 絵だけ / 解除 | C-c C-c / C-c C-o / C-c C-k |
| シェルバッファ / 割り込み / EOF | C-c s / C-c C-c / C-d |
| Claude Code: 起動・フォーカス / ウィンドウ切替 / 新セッション | C-c C c / C-c C t / C-c C n |
| Claude Code: リージョン送信 / ファイル送信 | C-c C r / C-c C f |
| Org: TODO / チェックボックス / 新しい項目 | C-c C-t / C-c C-c / M-Enter |
| Org: 昇格 / 降格 / サブツリーを上 / 下へ | M-Left / M-Right / M-Up / M-Down |
| Org: 見出し一覧 / リンクを開く / タイムスタンプ | C-c C-j / C-c C-o / C-c . |
| Org: 脚注の挿入 / ジャンプ | C-c C-x f |
| Org: 見出しを折りたたむ / ファイル全体 | TAB / Shift-TAB |
| Org: refile / スケジュール / 締切 / アーカイブ | C-c C-w / C-c C-s / C-c C-d / C-c C-x C-a |
| Org: 優先度を上げる / 下げる (見出し上) | Shift-Up / Shift-Down |
| Org: 日報エントリ / クイック追記 / capture | C-c j / C-c q / C-c t |
| Org: Eagle から画像 (キーワード / フォルダ) | C-M-e / C-c e |
| Org: クリップボードの画像を貼り付け | C-M-y |
| org-roam: 検索 / リンク挿入 / バックリンク / 今日 | C-c n f / C-c n i / C-c n l / C-c n d |
| org-roam: 今日のデイリーに時刻エントリ | C-c n j |
| org-roam: ノートを capture / ファイルタグを追加 | C-c n c / C-c n t |
| org-roam: グラフをブラウザで | C-c n g |
| 理解バッファ (ブランチごとの負債) | C-c u |
| Org ディレクトリを全文検索 (consult-ripgrep) | C-c n s |
| プロジェクト: ファイル / 切替 / バッファ | C-x p f / C-x p p / C-x p b |
| projectile hydra (f p b s r v d l q) | C-c p |
| エージェントに場所を聞く (プレビュー付き一覧) | C-c l |

検索は、すべて小文字のクエリでは大文字小文字を区別しません。入力すると現在の一致が
伸び、バッファ端に当たった検索は `Failing I-search` を表示し、C-s/C-r を繰り返すと
折り返します (`Wrapped`)。繰り返しは現在の一致と重なりません。空のクエリでの C-s/C-r は
直前の検索を再利用します。Backspace で前の検索状態に戻ります。Enter で一致を確定し、
他のコマンドは一致位置で検索を終えて実行し、C-g は元のポイントに戻します。
インクリメンタル検索以外のプロンプトはウィンドウ上部付近のポップアップに浮かびます
(M-g l のものは下部。ウィンドウが小さすぎるときは最下行)。メッセージは最下行に留まります。
ミニバッファは挿入、Backspace、C-a/C-e/C-f/C-b、C-k、C-y、Enter、C-g に対応します。
Find/Write/Agent/バッファ/行のプロンプトとインクリメンタル検索は、C-\ または C-x C-j
(`skk-mode` に割り当てたキー) で SKK も切り替えられます。確認プロンプトには `y` か `n` を
入れて Enter で答えます。Backspace と Delete はアクティブなリージョンを kill せずに削除します。
kill/コピーはクリップボードを更新します。C-y は、エディタが最後に置いた・取った内容より
新しいテキストがクリップボードにあればそれを貼り付け (Emacs と同じく 60 件の kill リングに
積むので M-y で前の kill にも戻れます)、なければ kill リングを貼り付けます。C-c C-y
(`clipboard-yank`) は常にクリップボードを貼り付けます。undo は 200 個のスナップショットを保持し、空白以外の連続した self-insert を
まとめます。スナップショット方式の undo と平坦化された編集は小さなファイル向きです。

## エージェントで文章を書く

`C-c G` 以下のコマンドは `agent-command` に選択範囲（有効なマークがなければバッファ全体）を送ります。`s b` は常に全体を使います。自動翻訳は、ひらがな・カタカナ・漢字を含めば英語へ、それ以外は日本語へ翻訳します。

| キー | コマンド | 動作 |
| --- | --- | --- |
| C-c G t t | `agent-translate-auto` | 日英自動翻訳 |
| C-c G t j | `agent-translate-to-japanese` | 日本語へ翻訳 |
| C-c G t e | `agent-translate-to-english` | 英語へ翻訳 |
| C-c G p p | `agent-proofread` | 校正・推敲 |
| C-c G p e | `agent-proofread-en` | 英文校正 |
| C-c G p f | `agent-rewrite-formal` | 丁寧なビジネス文体 |
| C-c G p c | `agent-rewrite-casual` | 親しみやすい文体 |
| C-c G s r | `agent-summarize-region` | 箇条書き要約 |
| C-c G s b | `agent-summarize-buffer` | バッファ全体を要約 |
| C-c G s k | `agent-extract-keywords` | キーワードをカンマ区切りで抽出 |
| C-c G d t | `agent-suggest-title` | タイトル候補を3つ提案 |
| C-c G d n | `agent-draft-blog-from-notes` | メモから Markdown のブログ下書き |
| C-c G d d | `agent-draft-blog-interactive` | テーマを入力してブログ下書き |
| C-c G g | `agent-chat` | 既存のエージェントチャット |

翻訳・校正・文体変更は対象範囲の置換案、要約・キーワード・タイトルは対象範囲の直後（全体なら末尾）への追記案を `Agent writing` レビューで表示します。`y` で採用、`k` で見送り、`q` で決定を適用します。ブログ下書きは別ウィンドウの `*agent draft*` に表示し、元の文章は変更しません。`d d` は入力したテーマと対象の文章を使います。処理中に元の文章が変更された場合も、結果を `*agent draft*` に保存します。実行中のエージェントがある場合や `agent-command` が空の場合は開始しません。

`*agent draft*` と `*explain*` の文章は、表示時に表示先ウィンドウの幅（最低20桁）で
折り返します。日本語は全角2桁として数え、括弧や句読点の禁則、空行を保持し、
`- `・`* `・番号付きリストの続きは字下げします。折り返し前の文章も保持します。
表示中のウィンドウをリサイズしただけでは折り返し直しません。

## レビュー

行コメントは `*branch-diff*` とレビューの `c`、`*magit*` の `C` で1行入力します。
magit の `c` は従来どおりコミットです。行の印 `▌` と下の薄いコメントは表示のみで、
バッファ本文は変えません。`C-c C-k` / `M-x review-comment-delete` でポイントのコメントを削除、
`M-x review-comments` で一覧を開き、Enter で移動、M-, で戻ります。
`~/.darger-review-comments.json` にリポジトリ別に保存し、パス・新しい側の行番号・行内容が
一致するコメントは `g` 後も表示します。行内容が変わったコメントは一覧に残し、別の内容に
付け替えません。削除行は新しい側の最寄りの行番号を使います。差分とレビューの `S`、
または `M-x review-comments-send` でプロジェクトの全コメントを `path:line` と差分の抜粋付きで
既存の agent-chat にまとめて送り、正常終了後に送信分を消します。失敗・中止した場合は残します。

`M-x agent-plan` はやりたいことを受け取り、同じプロジェクトのチャットで Markdown の計画だけを
依頼します。Claude のコマンドには `--permission-mode plan` を追加します。
`agent-plan-command` で専用コマンドを設定でき、`{id}` はセッション ID、継続時は
`--session-id` を `--resume` に置き換えます。`*agent-plan*` は Markdown として編集でき、
`c` で行コメントも付けられます。ここでは `C-c C-k` は計画の破棄なので、コメントの削除には
`M-x review-comment-delete` を使います。`C-c C-c` で編集後の計画とコメントを同じセッションに
送り、通常の agent-changes のレビュー手順で実装を確認します。Claude の実装時は通常の
チャットコマンドの権限モードに戻し、指定がなければ明示的に `default` を使います。
失敗・中止した回答や、セッションが変わった計画は承認できません。計画の承認待ち中は、
コメント一括送信で実装が始まらないよう、先に計画の承認または破棄が必要です。
計画は受信時と承認時に `.darger/plans/<日時>-<題名>.md` に保存します。
`agent-plan-directory` で保存先（相対パスはプロジェクト基準）を変更でき、nil なら保存しません。
破棄しても保存済み Markdown は残り、エージェントには送りません。`.gitignore` は変更しません。

レビューは通常の読み取り専用バッファ `*review*` に表示し、レビューのキーはこのバッファだけに割り当てます。
C-x b、C-x o、C-x C-f、M-x、isearch、すべての移動キーをそのまま使えます。
別のバッファに移ってもレビューは残り、戻れば続けられます。終了すると対象バッファに戻ります。
`*review*` または対象バッファを破棄するとレビューを中止します。`*review*` 自体にファイルパスはありません。

レビューでは、別バージョンとの差分をハンクとして表示します。エージェントの編集と同じ見せ方で、
削除行は赤、追加行は緑、今のハンクは明るく表示されます。キー: y はハンクの提案側を採用、k はバッファ側を
維持、u は判断を取り消し、n / p で移動、l でハンク一覧 (`3  -1 +2  [taken]  先頭行`) から選んで
ジャンプ、a は未判断をすべて採用して終了、A は未判断をすべて維持して終了、w はここまでの判断を
適用して残りのレビューを続行、q か Enter で判断を適用 (未判断はそのまま)、C-g で中止、? でキー一覧。
矢印、C-n / C-p、C-v / M-v、M-< / M->、C-l は普通のバッファと同じくレビューを読むための移動です
(ハンクは n / p で動かした位置のまま)。本文はそのファイルの言語の色で表示します。
`|` で左右の読み取り専用表示に切り替えます。左は `*review: before*`、右は `*review: after*` で、
空行を補って行位置を揃えます。n / p で両側を今のハンクへ移動し、y / k / u で判断、a / A / q で終了、
C-g で中止、? でヘルプを表示します。移動・スクロール・検索・ウィンドウ・prefix のキーは普通の
バッファと同じく使え、編集のキーだけ拒否します。両側ともファイルの言語の色で表示します。もう一度
`|` を押すと統合表示に戻ります。
この切替で作った分割は終了時に閉じ、既存のペインを使った場合は元の表示に戻します。
e は今のハンクの提案行を、別ペインの編集用 `*hunk*` バッファにプレーンテキストで開きます。
C-c C-c で提案行を置き換えて判断をやり直し、C-c C-k で編集を取り消します。どちらもレビューに戻ります。
空にすると追加行を削除します。読み取り専用の比較では使えません。
r は今のハンクへの修正をエージェントに頼みます。指示がそのハンクと提案全文と一緒に `agent-command` に
渡り、返ってきた完全な新テキストが提案を置き換えます (判断はやり直し、ハンク位置は維持)。バッファを
離れずにレビュー → フィードバック → 再提案を回せます。`(review-request-changes "…")` は同じことを
Lisp から行います。未判断のハンクでは k 番目の削除行と追加行を比べ、違う部分だけをさらに明るく
表示します (diff-refine-hunk 相当)。エコー行に差分の相手、ハンク番号、`-削除 +追加` の行数が出ます。エージェント (C-c a) の
ほかに、次でレビューが開きます。

- `M-x diff-buffer-with-file`: バッファとディスク上のファイル。エージェントや別のエディタが書いた内容を
  自分の編集とハンク単位で統合できます。ディスクで変わったファイルへの保存時の確認にも `r` (レビュー) が
  加わりました。
- `M-x vc-review`: バッファとコミット済みの内容 (`git show HEAD:…`)。ハンクを採用するとコミット時の
  内容に戻ります。
- `(review-file "other.txt")` または `M-x review-file` (プロンプトで指定): 別のファイルとの比較。
  ediff-buffers に相当します。
- 編集中のバッファのファイルがディスクで変わると、エコー行で一度だけ知らせてこのレビューを勧めます。
  `(setq auto-revert-review t)` なら、そのバッファが表示中で他に何も開いていないときレビューが
  自動で開きます。未編集のバッファは従来どおりファイルに追従します。
- エージェントのチャット 1 ターン (C-c c) の後、チャットのルート配下で変わったファイル数がエコー行に
  出て、`M-x agent-changes` で一覧できます。Enter でそのファイルを開き、バッファがディスクと違えば
  その差分、同じなら git HEAD との差分をレビューします。プロジェクト全体へのエージェントの編集も
  同じゲートを通ります。

### 理解台帳

エージェントの書いたものを理解しないまま採用すると理解負債になります。レビューがその帳簿を付けます。
x で今のハンクの説明をエージェントに求めます (何を変えるか、なぜか、注意点、そして依拠するドメイン用語・
技術用語を `- 用語 :: 定義` の形で)。説明は隣のウィンドウの幅で折り返して `*explain*` に出て、そのハンクは理解済みに
なります。エージェントまたはディスクの変更のレビューを終えると、採用した各ハンクが `understanding-ledger`
(既定 `~/.darger-understanding.org`、`nil` で無効) に Org のエントリとして追記されます: 説明なしなら
`* TODO ファイル:行  taken without explanation  :debt:プロジェクト:` にハンクの diff ブロック、説明ありなら
`* DONE … :understood:` に説明文。agenda や TODO の道具でそのまま「まだ理解していないもの」を追えます。
`M-x understanding-debt` は未返済のエントリを一覧し、Enter でその場所へ (`M-x understanding-ledger` で
台帳ファイル自体を開く)。説明に出た用語は `glossary-file` (既定 `~/.darger-glossary.org`、1 行 1 語の
`- 用語 :: 定義`、既存の語は保持) に集まり、`M-x glossary` で引けます。X は自分の言葉でそのハンクについて質問するキーです
(それまでの説明も一緒に送られます)。答えは `*explain*` の説明と台帳に追記されるので、短い対話で
ハンクを理解していけます。U は「説明なしで理解した」と自己申告するキーで、同じく DONE で記録されます。何かを強制することはなく、台帳は「自分がまだ理解
したいもの」を自分で付ける帳簿です。

`M-x understanding-repay` は、ブランチを問わず現在のファイルのカーソル位置に最も近い未返済の
エントリを説明します。記録されたハンクと現在のファイルの前後40行を送り、回答を `*explain*` に表示し、
台帳を説明付きの DONE に更新して用語集にも追記します。`*understanding*` の負債行では x で
その場所へ移動して返済できます。Enter は従来どおり移動だけを行います。

エントリには git のブランチ (`:BRANCH:`、タグにも) とそのファイルの最終変更コミット (`:REV:`) が
入るので、負債はブランチごとに持てます。`M-x understanding-debt` は今のブランチの未返済分を一覧し
(`understanding-debt-all` で全ブランチ)、`M-x branch-debt` はブランチ自身の仕事を負債にします:
base ブランチ (`main` / `master` / `develop`、または `understanding-base-branch`) との merge base
から変わったファイル (`understanding-range` が `"tip"` なら `git diff base` と同じく base の先端との差分。
既定は `"merge-base"`。`*understanding*` の `t` で切り替え、base と一緒に記憶) のうち、今のコミットでこのブランチの DONE エントリがないものを `+/-` 行数と
`(uncommitted)` 付きで一覧。Enter でそのファイルを base → ブランチの向きで読む比較を開きます (削除行が base、追加行が自分の
変更。採用の操作はなし)。x で説明、X で質問、U で自己申告、q で全ハンク (理解済みか否か) を台帳に
記録します。もう一度実行すると申告済みのファイルは
消えます。マージ前の「自分がここでやったことで、まだ理解していないものは何か」に答える道具です。

`M-x compile` はコマンドをミニバッファで受け取り、プロジェクトルートで非同期に実行します。
既定値は前回のコマンド、初回は darger.nimble / package.json / Cargo.toml / go.mod /
Makefile から推測します。読み取り専用の `*compilation*` に標準出力・標準エラーを逐次表示し、
最後に終了コードと所要時間を出します。`M-x recompile` またはバッファ内の `g` で再実行
（実行中なら停止・再実行を確認）、`C-c C-k` または `M-x compile-stop` で子プロセスごと停止します。
Nim、GCC/Clang/Rust/Go/TypeScript、Python、Node、汎用の `path:line:` を認識・色分けし、
相対パスは実行ディレクトリから解決します。`M-g n` / `M-g p`（`next-error` / `previous-error`）、
次へ進む ``C-x ` ``、出力行の Enter でソースへ移動し、`M-,` で戻れます。`consult-flymake` は従来どおりです。
失敗後の `a` または `M-x compile-ask-agent` は、コマンド・終了コード・出力最大200行
（エラー周辺を優先、残りは末尾）と該当コードの前後20行を既存の agent-chat に送ります。
変更は `agent-changes` から開き、`y` / `k` でレビューします。
`(setq compile-ask-agent-on-failure t)` なら失敗時に一度だけ送信を確認します（既定は nil）。
リモート実行には未対応です。

`M-x branch-diff` は、GitHub の Files changed のように差分だけを読む
`*branch-diff*` バッファを開きます。base との merge base から作業ツリーまでを比較し、
ステージ済み・未コミットの変更と未追跡ファイルも含めます。base はリポジトリごとに
understanding で覚えた値、`understanding-base-branch`、main / master / develop の順で選び、
どれもなければ選択を求めます。全体とファイルごとの増減行数、色付きの unified diff を表示します。
`n` / `p` でファイル間を移動、TAB でそのファイル、Shift-TAB で全ファイルを開閉します。
Enter で実ファイルの対応行へ移動し、M-, で戻れます。`b` で base を選び直して記憶、
`g` で更新、`q` で離れます。読み取り専用で、通常の移動・検索・ウィンドウ操作も使えます。
大きなファイルは最初は折りたたみ、削除ファイルは差分の閲覧のみです。

C-c u (`understanding`) は `*understanding*` バッファを開きます。台帳を眺めながら返していくための
ビュー (理解負債の magit status) で、普通の読み取り専用バッファに専用キーが付いたものなので C-x o や
分割、C-x b はいつもどおり使えます。ブランチと base の比較 (まだ理解していないファイルを `+n -m` と
`(uncommitted)` 付きで、理解済みのファイルも)、ブランチの未返済エントリ、用語集の語数が並びます。
ファイルの行で Enter すると base との比較が開き、閉じるとバッファに戻ります。負債の行で Enter で
その場所へ、U でファイル全体を理解済みに、o で台帳ファイルを開く、g で再構築、q で離れる。
リポジトリで初めて開くときは、黙って master と比べるのではなく、どのブランチに対して理解するかを
尋ねます (ローカルとリモート追跡ブランチ。いつもの main / master / develop が先頭)。選択は
リポジトリごとに `~/.darger-understanding-bases` に覚え、b で変更、`(setq understanding-base-branch
"名前")` なら全リポジトリで固定です。
ポップアップ版 (`understanding-debt`、`branch-debt`) は素早く飛ぶ用に残っています。

レビューのキーはコマンドでもあります (`review-take`、`review-keep`、`review-next`、
`review-previous`、`review-finish`、`review-explain-hunk`、`review-attest`)。init ファイルや
エージェントからレビューを操作できます。

## HEAD との差分表示 (diff-hl)

通常のファイルバッファでは、行番号の右に HEAD との差分を表示します。
緑の `▎` は追加、黄の `▎` は変更、赤の `▁` は削除位置の直後の行
（末尾削除では最終行）です。未保存の編集も反映します。
`C-x v ]` / `C-x v [` で次／前の変更の塊へ移動し、`C-x v =` で
カーソル位置の unified diff を読み取り専用表示します（`q` で閉じる）。
`M-x diff-hl-mode` で切替、設定の `(setq diff-hl-mode nil)` で無効化できます。
未追跡・Git管理外・リモートのバッファ、2万行超のファイルは対象外です。
行番号を表示しないペインと折りたたみ行には印を表示しません。
HEAD の変更は約1秒間隔で確認し、Git の取得は非同期で行います。

## Git (magit)

`C-x g` (`magit-status`) は現在のファイルのリポジトリを読み取り専用の `*magit*`
バッファで表示します。HEAD、upstream との ahead/behind、未追跡・未ステージ・
ステージ済みのファイル、直近 10 コミットが並びます。`n` / `p` で行を移動、
`g` で更新、`q` で隣のウィンドウ (なければ前のバッファ) へ移動、`?` でキー一覧です。

- TAB (`C-i`): ファイルの直下で差分を開閉。節の見出しでは節全体 (履歴も含む) を開閉し、
  差分の中では差分を閉じてファイル行へ戻ります。Shift-TAB は全ファイルの差分を開閉します。
  未ステージは index との差分、ステージ済みは HEAD と index の差分です。
  未追跡は全行を追加行として表示し、大きなファイルやバイナリは説明の1行だけを表示します。
- `s` / `u`: ファイルを stage / unstage。差分の中ではそのハンクだけが対象です
  (未追跡ではファイル全体)。未追跡・未ステージの見出しで `s` を押すと
  全変更を stage (`git add -A`)、ステージ済みの見出しで `u` を押すと全件を unstage。
- Enter: レビューせずにファイルを開きます。差分の中では変更後の行へ移動し、削除行では
  そのハンクの変更後の最も近い行へ移動します。`M-,` で `*magit*` の元の位置へ戻れます。
  ファイルを開いたときにも、エコー行に戻るキーを表示します。
- `r`: ファイルを開き、未ステージの変更があれば HEAD とレビューします (`git HEAD`)。
  ハンクを採用するとバッファ内の該当部分が HEAD の内容に戻ります。
  未追跡・ステージ済みのみのファイルは開くだけです。
- `k`: y/n で確認して未ステージの変更を破棄 (index の内容に戻す)。
- `c`: メッセージを入力して commit。`P`: push。`F`: `--ff-only` で pull。

Git 操作は保存済みファイルに対して同期実行します。stage の前に編集を保存してください。
操作後は表示を更新し、可能な範囲で選択中のファイル・行を維持します。
差分の開閉状態は節とパスの組で記憶し、節の開閉状態とともに `g` や stage / unstage 後も維持します。
バッファの先頭にはキーの案内を表示します。

## SSH 経由のリモートファイル (TRAMP)

C-x C-f に `/ssh:HOST:/absolute/path` または `/ssh:user@host:~/file` を入力します。
C-x C-s／C-x C-w でリモートに保存でき、UTF-8 BOM と CRLF を維持します。
保存は同じディレクトリの一時ファイルを rename し、既存ファイルのパーミッションを維持します。
ディレクトリは Dired で開き、補完候補は3秒間キャッシュします。
モードラインに `ssh:HOST` を表示し、最近のファイルにも記録します。
リモート Dired は閲覧・ファイルを開く・親への移動・再読み込みに対応します。
mkdir・名前変更・削除、自動再読み込み、ローカル Git 検索、プロジェクト列挙、
ローカル言語サーバーはリモートファイルでは利用しません。

SSH は同期処理かつバッチモードです。鍵認証／ssh-agent とホスト鍵を事前に設定してください。
ControlMaster の接続維持は120秒、接続タイムアウトは8秒です。
エラーはエコー領域に表示し、保存失敗時は未保存状態を維持します。
`(setq tramp-ssh-options "-p 2222")` で SSH オプションを追加できます。
`M-x tramp-cleanup` でこのセッションが使った制御接続を閉じます。
一覧には BSD／GNU の一般的な `ls -lA` 出力を使います。改行を含むファイル名と
シンボリックリンク先ディレクトリの補完は未対応です。リモート検索とリモート LSP は後続実装です。

## ファイルツリー (treemacs)

`C-x t t` (`treemacs`) で左側のファイルツリーを開閉します。開いた直後はファイル側が
選択されたままです。`M-0` (`treemacs-select-window`) でツリーへ移り、ツリー内の
`M-0` / `q` でファイル側へ戻ります。ルートは現在のファイルのプロジェクト
（最寄りの `.git`）、なければファイルのディレクトリ、ファイルがなければ作業ディレクトリです。
SSH パスには対応しません。

`n` / `p` で移動、Enter / `f` で別ウィンドウにファイルを開くかディレクトリを開閉、
Tab / Space でディレクトリを開閉します。`^` / `u` は親の行へ、ルートでは親を新しい
ルートにします（`treemacs-root-up`）。`C-c C-r` は選択ディレクトリをルートにします。
`g` は再読み込み、`H` は隠し項目の表示切り替え、`?` は操作説明です。
ディレクトリを先に、大文字小文字を区別せず並べます。子がディレクトリ1つだけの連鎖は
`a/b/c` と表示し、その行の操作は末尾のディレクトリを対象にします。

`~/.darger.el` の設定は `treemacs-width` が既定35セル、`treemacs-follow-mode` が `t`
（現在のファイルを表示）、`treemacs-collapse-dirs` が3（1行にまとめる名前の上限、0で無効）、
`treemacs-show-hidden` と `treemacs-stay-on-open` が `nil` です。
`treemacs-stay-on-open` を `t` にするとファイルを開いた後もツリーを選択したままにします。
`treemacs-is-never-other-window` は既定 `t` で、別の移動先がある場合は `other-window` と
別ウィンドウでファイル・バッファを開くコマンドがツリーを飛ばします。

エディタのフォントが Nerd Font（`~/Library/Fonts` にあれば Iosevka Nerd Font Mono を
自動で使います）なら、各行にファイル種別のアイコンが付きます。フォルダは開閉状態で、
Nim / Ruby / ERB / JavaScript / TypeScript / JSON / YAML / Markdown / Org / HTML / CSS /
シェル / SQL / Docker / 画像 / アーカイブなどを種類ごとの色で表示します。
`(setq treemacs-icons nil)` で消せます。グリフのないフォントでは ▸ / ▾ だけの表示に戻ります。

## ファイラ (Dired)

C-x d はディレクトリを尋ねます。開始位置は現在のファイルのディレクトリ (scratch なら
作業ディレクトリ) で、`M-x dired` も同じです。`(dired "path")` とコマンドラインの
ディレクトリ引数はファイラを直接開きます。C-x d プロンプトでは Enter でそれまでに入力した
ディレクトリを開くので、C-x d Enter で現在のディレクトリを一覧できます。Tab で補完します。
C-x C-f では、ディレクトリ候補での Enter は従来通り降りていき、選ぶものが何もない
ディレクトリだけがファイラを開きます。

読み取り専用のオーバーレイには隠しファイルも含まれ、ディレクトリが先、名前は大文字小文字を
区別せずにソートされます。行には種類 (`d`、`l`、`-`)、サイズ、更新時刻、名前が表示され、
ディレクトリ名には末尾に `/` が付いてハイライトされます。

- n / C-n / 下 と p / C-p / 上 で項目間を移動。C-v / M-v でページ、M-< / M-> で
  最初 / 最後の項目へ。
- Enter / f でファイルを開くかディレクトリに入る。^ で親へ移動し、出てきたディレクトリを
  選択する。g で再読込 (選択中の名前を保持)。
- + でディレクトリを作成 (親も含む)。R で項目をリネームまたは移動 (既存の移動先は拒否)。
  どちらもパス補完付きのプロンプトを使う。
- D は `Trash NAME? (y or n)` と尋ね、y で Windows のごみ箱か Linux の `gio trash` を使う。
  エラーはエコー領域に表示され、完全削除へのフォールバックはない。他のプラットフォームでは
  ごみ箱は未対応。
- q / C-g / Escape でファイラを閉じる。C-g / Escape は作成/リネームのプロンプトを
  キャンセルして一覧に戻る。

## シェル

C-c s (`M-x shell`) は `*shell*` を開きます。comint 風のシェルバッファです (macOS / Linux)。
`shell-file-name` (既定は `$SHELL`、なければ `/bin/sh`) を、現在のファイルのディレクトリで
擬似端末上に `TERM=dumb`、`INSIDE_DARGER=1`、`PAGER=cat` 付きで起動します。出力はエスケープ
シーケンス、復帰、バックスペースを適用し、ANSI の前景 8 色 (`ESC[31m` … `ESC[37m`、明るい
`90`-`97`、`38;5;n` は最初の 16 色。他の属性と背景色は捨て、トゥルーカラーは既定色) を
テーマの `ansi` パレットで付けてバッファ上部に溜まり、その後ろに打った文字がコマンドで、
Enter で送ります (pty はエコーしないので、打った行はそのまま残り、出力がその下に続きます)。
C-c C-c で割り込み (`SIGINT`)、空のコマンドでの C-d で EOF を送ります。プロセスは `*shell*` を
表示しているウィンドウの大きさ (`$COLUMNS`、`$LINES`) を知り、分割・リサイズ・ズームに
追従します。出力は約 400 KB を保ちます。バッファは保存を求めず、kill するか終了するとシェルは
HUP され、シェルが終わった後 (`Process shell finished`) の C-c s は新しいシェルを起動します。

`M-x term` はもう一つの端末で、Emacs の `term` の char モードに当たります。C-c C-j (`term-line-mode`) で
Emacs の term と同じ行モードに切り替わります。バッファが普通のテキストになるので編集キーも SKK も使え、
スクロールバックの検索やコピーもできます。画面の文字列の後に打った入力は新しい出力が来ても残り、Enter で
プログラムに送ります (エコーはプログラムが返す)。C-c C-k (`term-char-mode`) でキーをプログラムに戻し
(未送信の入力は捨てる)、モードラインに `[Line]` / `[Char]` が出ます。`*terminal*` は
本物の画面 (`src/termscreen.nim`: カーソル移動、消去、スクロール領域、代替画面、色。上に流れた
行はその上に残る) をウィンドウの大きさで表示し、シェル、または `(term "command args")` で
そのプログラムを `TERM=xterm-256color` で動かすので、`claude`、`top`、`vim` のような全画面
プログラムが動きます。キーはすべて端末が送るとおりにプログラムへ渡り (Enter、矢印、ファンクション
キー、C-a … C-z、M-x は ESC x、Escape、Shift-Tab)、打った文字もそのまま送るので、ここでは SKK は
介在しません。エディタのプレフィックス C-x と C-c (と M-x、M-:、C-g) だけが darger に残るので、
C-x o、C-x b、C-c s はそのまま使え、C-c C-c はプログラムに C-c を送ります。バッファのカーソルが
端末のカーソルで、全角 (CJK) の文字は 2 セルを占めます。ANSI 8 色は前景・背景とも表示し、下線は
下線に、反転は前景と背景の入れ替えで描きます。太字は主フォントの Bold がインストールされていれば
そのウェイトを使います (なければ SemiBold、Medium の順に探し、いずれもなければ端末と同じように輪郭を
1 ピクセルずらして二度塗りする合成の太字)。
端末には行番号のガターがなく、ウィンドウの全桁がプログラムのものです。マウス報告を要求したプログラム (`?1000`、
`?1002`、`?1003`、SGR の `?1006`) には、darger のカーソル配置やスクロールの代わりにクリック・
リリース・ホイールをセル座標で送ります。報告なしの代替画面では、`less` や `vim` 向けに端末が
するようにホイールを矢印キーとして送ります。バッファを kill するか終了するとプログラムは HUP
されます。

Claude Code はこの端末で、あなたの Emacs 設定と同じキーで動かせます。C-c C c (`claude-code`) は
`claude-command` (既定 `claude`) をプロジェクトルート (ファイルの上にある最も近い `.git`) で
`*claude-code: <プロジェクト名>*` として起動し、右側のウィンドウ (1 つしかなければ分割) に表示して
選択します。既に動いていればそこへ移るだけです。C-c C t (`claude-code-toggle`) はそのウィンドウを
隠す / 出す、C-c C n (`claude-code-new`) はセッションを捨てて新しく起動、C-c C r
(`claude-code-send-region`) はリージョンを貼り付けて (bracketed paste なので改行で送信されない)
Enter、C-c C f (`claude-code-send-file`) は `このファイルを見てください: <プロジェクトからの相対パス>`
と Enter を送ります。

IDE 連携は端末の起動時に有効になります（`(setq claude-code-ide nil)` で無効）。
認証付きの loopback WebSocket で接続し、接続中はモードラインに `Claude ⇄` を表示します。
選択範囲は最短150 ms間隔で通知し、`M-x claude-code-mention` でファイル・範囲を明示的に渡せます。
C-c C r のリージョン送信はそのままです。Claude の `openDiff` は普段のレビューで待機し、
y/k で選択、q で確定、a で全部採用、C-g で却下します。全ハンクを y にした場合も確定します。
部分採用・ハンク編集後の本文を Claude に返し、保存は Claude が行います。承認前には保存しません。
レビューは順番に表示し、切断時はその接続の未確定レビューを却下します。
対象は `openDiff` の提案であり、端末内の任意のシェル書き込みを制限する機能ではありません。

MCP は標準 IDE ツールに加え、読み取り専用の `darger_xref_definition`、`darger_references`、
`darger_buffer_text`、`darger_list_buffers`、`darger_imenu`、`darger_org_agenda`、
`darger_project_files` を公開します。定義は LSP／dumb-jump、参照は LSP、診断は LSP と
*compilation* を使います。既定は全ツール有効で、例えば
`(setq claude-code-ide-tools '(openDiff close_tab getCurrentSelection darger_buffer_text))`
で公開・呼び出しの両方を絞れます。nil は全ツールを無効にします。連携を再び有効にしたら
Claude 端末を再起動してください。任意の Lisp 評価や Darger 独自の書き込みツールは公開しません。

非公式プロトコルは [claudecode.nvim](https://github.com/coder/claudecode.nvim/blob/main/PROTOCOL.md) と
[claude-code-ide.el](https://github.com/manzaltu/claude-code-ide.el/blob/main/claude-code-ide-mcp-handlers.el)
に準拠します。列位置は VS Code と同じ UTF-16（Neovim の UTF-8 バイト位置とは異なる）、
承認応答は Emacs 実装と同じ `FILE_SAVED` ＋確定本文です。

## ウィンドウの半透明

`(setq frame-alpha 0.85)` でウィンドウ全体が (文字も含めて) その不透明度になります。Emacs の `alpha`
フレームパラメータと同じで、1 が不透明、0.1 が下限です。`~/.darger.el` で変えるとすぐに反映されます。
今のところ macOS のみ (ウィンドウの alphaValue)。Linux / Windows では読むだけで無視します。文字はくっきり
のまま背景だけ透かしたい場合は、下の背景シェーダーの dim を使ってください。

## 背景シェーダー

NeoEmacs のフレームシェーダーと同じように、GLSL のフラグメントシェーダーをテキストの下で
動かせます。`~/.darger.el` か M-: で `(background-shader "~/.emacs.d/bg-shader.glsl")` と
すると、そのファイルをコンパイルしてウィンドウ全体に毎フレーム描き、その上にテーマの背景色を
`background-shader-dim` の不透明度 (既定 `0.6`。`0` で絵だけ) で重ねます。ファイルは Shadertoy
形式 (`mainImage(out vec4 fragColor, in vec2 fragCoord)`。`iResolution`、`iTime`、`iMouse`、
`iFrame` が使える) か、独自の `main` と `out` を持つ `#version 410 core` のフラグメント
シェーダー全体です。GLSL バッファ (`.glsl .frag .vert .fs .vs`。ハイライトあり) では C-c C-c で
バッファの内容を適用、C-c C-o で絵だけ (文字もモードラインもエコー行も消え、タイトルバーだけ残る。
キーは効くので、もう一度 C-c C-o で文字が戻る) ↔ うっすら背景を切り替え、C-c C-k で解除します。
`M-x background-shader` (バッファを適用)、`background-shader-toggle`、`background-shader-clear`
はどこからでも使えます。適用中のファイルを保存するか、ディスク上で変わると再適用されるので、
動かしながら書けます。コンパイルエラーのときは前のシェーダーが動いたまま、GL のログが
ファイルの行番号に直されてエコー行と `*shader*` バッファ (C-x b) に入ります。シェーダー実行中は
入力時だけでなく毎フレーム再描画します。`shaders/` に出発点になるサンプルが 3 本あります
(`gradient.glsl`、`plasma.glsl`、`stars.glsl`)。

## Web ブラウザ (eww)

C-c w (`eww`) は `URL or search: ` と尋ねます。URL は入力通りに読み込まれ、ドットを含む単語
(`example.com`) には `https://` が付き、それ以外は `eww-search-prefix` (デフォルトは
DuckDuckGo の HTML 版) で検索されます。空のプロンプトで Enter を押すと最後のページを
再び開きます。`(eww "url")` と `M-x eww` は Lisp から同じことをし、ページ上での C-c w は
ページを閉じます。

ページは `fetch-command` (デフォルト
`curl -sSL --max-time 30 --max-redirs 10 --compressed -A darger/0.1`。curl は Windows 10/11、
macOS、ほぼすべての Linux に入っています) でバックグラウンドにダウンロードされるので、
エディタは応答し続け、エコー行に `Loading url 0:03  C-g:cancel` が刻まれます。本文は
パイプではなく一時ファイルに入り、ダウンロードは 20 MB で止まります。cookie jar、JavaScript、
フォーム送信、画像表示はありません。

ページは内蔵の寛容な HTML トークナイザ (外部ライブラリなし) でレイアウトされます。段落、
見出し (関数名と同じ色)、リスト (`•`、`1.`)、`<pre>` はそのまま、引用はインデント、表は
セル間 2 スペースの行、画像は `[alt]`、`<hr>` は罫線、script と style は除去されます。
テキストはウィンドウ幅 (最大 100 セル) で空白と CJK 文字の間で折り返され、ウィンドウや
ズームが変わると再レイアウトされます。リンクは青 (文字列フェイス) です。最初の行は URL、
モードラインは `<title>` を表示します。文字コードは `Content-Type` ヘッダ、BOM、
`<meta charset>`、XML 宣言から決まり (Shift_JIS、EUC-JP、ISO-2022-JP、GBK、Big5、EUC-KR、
Windows-125x ... は OS のコンバータ経由)、不正なバイトは U+FFFD になります。フィード URL
(RSS/Atom) はエントリ一覧として表示され、`text/plain` と JSON はそのまま、他の種類 (画像、
PDF) は表示されません (`&` で外部で開けます)。HTTP エラーページはエコー行に `HTTP 404` を
出して表示されます。

- C-n / C-p / n / p / 矢印で行移動。C-f / C-b は行内を移動。C-v / M-v / SPC / Backspace で
  ページ。M-< / M-> で先頭 / 末尾へ。C-l で再センタリング。
- Tab / Shift-Tab で次 / 前のリンクへ。Enter / f でカーソル下のリンク、なければカーソル行の
  最初のリンクをたどる。
- l / r で戻る / 進む (ページは再取得され、カーソル行は保たれる)。g で再読込。G で別の
  URL か検索を尋ねる。
- & でポイントのリンク (なければページ) をシステムブラウザで開く。w でその URL を kill リングと
  クリップボードにコピー。v で生の HTML を `*web source*` バッファに開く。
- q / Escape / C-g でページを閉じる (C-g はまずダウンロードをキャンセルする)。F1 で
  マニュアル。C-x C-c で終了。ページは残り、C-c w Enter で戻せる。

## RSS

C-c r (`rss`) はリーダーを開きます。elfeed 風に、すべての購読のエントリを新しい順に
`date  feed  title` で並べ、既読は薄く表示します。購読は `~/.darger-feeds` (1 行に 1 つの URL、
任意でタイトルが続く。`#` はコメント) と、`~/.darger.el` の `(rss-feed "url" ["title"])` から
来ます。最初に開くとすべてのフィードを `fetch-command` で、最大で一度に全部取得し、
届くにつれて一覧が埋まり、ヘッダに `fetching 3/7`、続いて `12 new` か `up to date` と、
最初の失敗 (`host: HTTP 404`、`not a feed`、...) が表示されます。ページがフィードを告知している
(`<link rel=alternate type=application/rss+xml>`) サイト URL は一度だけたどられます。RSS 2.0、
Atom、RSS 1.0 (RDF) は標準ライブラリの寛容な XML パーサで解析します。title、link、guid/id、
pubDate/published/updated/dc:date、author/dc:creator、`content:encoded` (なければ
description/summary) を HTML として、Atom の XHTML コンテンツも含めて扱います。エントリは
ディスクにキャッシュされず、セッションごとにフィードを取り直します。

- n / p / C-n / C-p / 矢印で移動。C-v / M-v / SPC / Backspace でページ。M-< / M->。
- Enter / f でエントリを既読にして Web ビューアで表示する。タイトルは記事へのリンクで、
  続いてフィード、日付、著者、本文。中のリンクは他のページと同様に動き、q (または履歴なしの
  l) で一覧に戻る。
- & / b で記事をシステムブラウザで開く。w で URL をコピー。
- r / u でエントリを既読 / 未読にする (r は下にも移動)。R で表示中のすべてのエントリを
  既読にする。既読キー (guid、なければ link) は `~/.darger-rss-read` に最新 5000 件保たれる。
- g ですべてのフィードを再取得。a でフィード URL を尋ね、`~/.darger-feeds` に追記して取得。
  s でフィードとタイトルに対して orderless 風に一覧を絞り込む (空でリセット)。
- q / Escape / C-g で一覧を閉じる (取得は続き、終わると `RSS: 3 new (C-c r)` がエコーされる)。
  F1 でマニュアル。C-x C-c で終了。

## ウィンドウ

Emacs と同様に、フレームに複数のウィンドウを並べられます。C-x 2 (`split-window-below`) と
C-x 3 (`split-window-right`) は選択中のウィンドウを 2 つに分け、どちらも同じバッファの同じ
場所を表示します。C-x o (`other-window`) で次のウィンドウ (左から右、上から下、末尾で先頭に
戻る) を選択し、マウスクリックでその下のウィンドウを選択、C-x 0 (`delete-window`) で選択中の
ウィンドウを消して隣にスペースを渡し、C-x 1 (`delete-other-windows`) で選択中のものだけを
残します。C-x ^ (`enlarge-window`。縮めるのは M-x `shrink-window`) は選択中のウィンドウを上下の
ウィンドウから 1 行分広げ、C-x } / C-x { (`enlarge-window-horizontally` /
`shrink-window-horizontally`) は隣から 1 桁分広げる / 狭め、C-x + (`balance-windows`) はすべての
分割を両側のウィンドウ数で均等にします。C-x 4 b と C-x 4 f (`switch-to-buffer-other-window`、
`find-file-other-window`) はバッファやファイルを尋ねて次のウィンドウに出します (1 つしかなければ
分割)。C-c 左 / 右 / 上 / 下 (`windmove-left` …) は windmove のように、カーソルから見てその方向の
ウィンドウを選択します。各ウィンドウは自分のバッファ、ポイント、スクロール (同じバッファを 2 つの
ウィンドウで表示すると、それぞれにポイントがあります) とモードラインを持ちます。選択中の
モードラインは明るく、他は暗く、横並びのウィンドウの間には `│` の列が入ります。半分が 3 行か
10 桁より小さくなる分割は拒否されます。コマンド、プロンプト、オーバーレイ (dired、eww、
マニュアル)、カーソルボックスはすべて選択中のウィンドウで動き、他のウィンドウは
バッファをハイライトと折りたたみ付きで表示するだけです。別のウィンドウに表示中のバッファを
kill すると、そこには最近使ったバッファが入ります。プロンプトのポップアップとエコー行は
ウィンドウではなくフレームのものです。

長い行は既定で切り詰め、横スクロールします。`truncate-lines` の既定値は `t`
です (Emacs は `nil`)。`nil` にするとウィンドウの本文幅で折り返します。
`word-wrap` は既定の `nil` で文字単位、`t` で空白や CJK 文字の間を使い、禁則処理を
適用して折り返します。継続行には行番号を表示しません。
`M-x toggle-truncate-lines` で切り詰めを切り替え、`M-x visual-line-mode` で単語単位の
折り返しを切り替えます。`(visual-line-mode 1)` で有効、0 以下で無効にします。
設定は全バッファ共通で、C-n/C-p は引き続き論理行単位で移動します。端末画面を持つ
バッファとミニバッファの表示は従来どおりです。両コマンドに既定のキーはありません。

## バッファ

各ファイルは自分のバッファで開き、他のバッファはテキスト、ポイント、undo、スクロール位置、
言語を保ちます。すべてのコマンドライン引数が開かれ、最初のものが表示されます (読み込みに
失敗したものはエコー領域に報告されてスキップ)。初期の `*scratch*` の隣に並びます。既に
開いているファイルを開く (C-x C-f、`find-file`、ダッシュボード、C-c ,) とそのバッファに
切り替わり、編集内容は保たれます。

- C-x b (`switch-to-buffer`) はバッファ名を尋ねる。Enter だけなら最後に使った別のバッファ
  (デフォルトとして表示) に切り替わり、未知の名前はその名前の空バッファを作る。
  `(switch-to-buffer "name")` は Lisp から同じことをする。
- C-x k (`kill-buffer`) は名前を尋ね (デフォルト: 現在のバッファ)、変更済みなら
  `Buffer NAME modified; kill anyway? (y or n)` と尋ねる。現在のバッファを kill すると前の
  バッファが表示され、最後の一つを kill すると新しい `*scratch*` が残る。
- C-x 右 / C-x 左 (`next-buffer` / `previous-buffer`) は開いた順に巡回する。
- C-x C-b (`list-buffers`) はバッファを最近使った順に ` CRM Name  Path` の行で一覧する
  (`.` は現在のバッファ、`*` は変更済み)。C-n / C-p / n / p で移動、Enter で切り替え、k で
  その行のバッファを kill (変更済みならその場で y/n を尋ねる)、q、C-g、Escape で一覧を閉じる。

名前は Emacs に従います。ファイルの名前はそのベース名で、同名のバッファには親ディレクトリが
付きます (`darger.nim<src>`、`darger.nim<tests>`、必要なら `<a/src>` まで深くなる)。パスの
ないバッファは `*scratch*`、`*scratch*<2>`、... か、C-x b で入力した名前です。モードラインと
ウィンドウタイトルはこの名前を表示します。C-x C-s は現在のバッファだけを保存し、C-x C-c は
変更済みのバッファがあれば終了前に尋ねます。kill リングは共有で、切り替え先のバッファに
付いてきます。バッファはファイルに追従します (上のエージェントの節を参照)。未編集のバッファは
ファイルがディスク上で変わると読み直され、編集済みなら保存前に尋ねます。

## 補完

Find file / Write file (C-x C-f、C-x C-w)、M-x、C-x b、C-x k、M-g l、M-g f、M-? のプロンプトは、
vertico 風に入力の下に候補を並べます。最大 10 行 (低いウィンドウではテキストが残るよう
もっと少なく)、選択中のものがハイライトされ、プロンプトの右に `N/M` (選択 / 一致) が出ます。
一致は orderless 風です。入力を空白で分割し、すべての語が候補のどこかに、順不同、大文字小文字
無視 (日本語も含む) で現れる必要があります。最初の語で始まる候補が先に来て、それ以外は
元の順序を保ちます。

- 最初の候補が事前選択される。C-n / C-p (下 / 上) で移動し折り返す。C-v / M-v
  (PageDown / PageUp) で 10 件移動。
- TAB で選択中の候補を入力に挿入し、Enter で確定する。M-Enter は入力をそのまま確定する。
  例えば既存の `foobar` の隣に `foo` を作るときや、名前が他の接頭辞になる新しいバッファを
  作るとき。一致がなければ Enter も入力をそのまま使う。
- ファイル: 候補はそれまでに入力したディレクトリ (最後の `/` まで、`~` は展開) の項目で、
  ディレクトリには末尾に `/` が付き、大文字小文字無視でソートされ、残りの入力で絞り込む。
  ドットファイルは残りが `.` で始まると現れる。ディレクトリでの TAB か Enter は開く代わりに
  中に降りる。
- M-x はすべてのコマンドを一覧する。バッファコマンド、引数なしで呼べるプリミティブ、
  `~/.darger.el` の引数なし `defun`。C-x b は最近使った順にバッファを並べ、デフォルトが先頭。
  C-x k は現在のバッファから始まる。
- M-g l (`consult-line`) はすべての行を `number  text` (テキストは 200 文字で切る) として
  一覧し、テキストで絞り込む。選択を動かすとその行がセンタリングとハイライト付きで
  プレビューされる。Enter でそこに留まり、C-g で元の位置に戻る。一覧はモードラインの上、
  ウィンドウ下部に開くので、プレビュー中の行はその上に見えたままになる。

## ファイル横断検索

`M-x consult-ripgrep` は `Grep in <dir>: ` とクエリを尋ね、プロジェクト (ファイルの上の最寄りの
`.git`、なければそのディレクトリ) を ripgrep (`rg --vimgrep --smart-case`、1 ファイル最大 200 件。
rg がなければ `grep -rni`) で検索し、結果を `path:line: text` として consult 風に並べます。入力で
絞り込み、選択を動かすとその場所をプレビュー、Enter でジャンプ (M-, で戻る)、C-g で元の位置に
戻ります。`(consult-ripgrep "dir")` はそのディレクトリを、C-c n s (`consult-ripgrep-org`) は
`org-roam-directory` を検索します (あなたの `my/consult-ripgrep-org` と同じ)。検索は一覧が開く前に
完了まで走ります。

## エージェントに場所を聞く

C-c l (`agent-locate`) はプロジェクトについての質問 (「リトライ処理はどこ?」「日報のテンプレートを
埋めているのはどこ?」) を `agent-command` に送り、答えを Emacs の grep バッファのような `*grep*`
バッファで開きます。エージェントには `path:line: メモ` の行で、必要なら `== 1. 見出し` で区切って
答えるよう指示します。これは普通のバッファなので、C-x o や分割、C-x b がいつもどおり使えます。
読み取り専用で専用キーを持ち、n / p で場所を移動しながら隣のウィンドウがその場所に追従し (追従先の
行と一覧の現在行は帯で強調)、Enter でそこへ移動してそのウィンドウを選択、o で一覧を編集可能に
(M-x places で戻す)、g で読み直し、q で離れる、? でキー一覧。`(agent-locate "質問")` で Lisp からも。`M-x agent-references`
は今のバッファが言及する `path:line` を同じ形で一覧にします。

同じ形のテキストなら何でも使えます。1 行目が Emacs のクッキー `-*- mode: grep; default-directory:
"/the/project/" -*-` のファイル (Claude Code に質問の足跡として書かせたもの) は、開くとそのまま
Grep モードのバッファになります。grep の出力のようなファイル (`rg` や `grep -n` の結果を保存したもの:
実在ファイルを指す `path:line` の行が 2 行以上あり、行の半分以上を占める) も同様です。
`(setq grep-auto-open nil)` で無効、`M-x grep-mode` で今のバッファを手で Grep モードにできます。
`M-x rgrep` (または `(rgrep "検索語")`) は consult-ripgrep と同じ検索をして、結果をポップアップでは
なく `*grep*` バッファに出します (n / p で順に辿るとき向け)。モードラインには `(Grep)` と出ます。相対パスはクッキーのディレクトリ、なければ
ファイル自身のディレクトリで解決します。

## Migemo

Emacs と同じく、ローマ字の検索語でそれが表す日本語も見つかります。isearch (C-s / C-r)、
consult-line、consult-ripgrep の絞り込み、すべての補完プロンプトが対象です。`kensaku` は
`kensaku` 自身のほか `けんさく`、`ケンサク`、SKK 辞書でその読みの語 (検索、研削、…。読みの前方一致
なので `kens` でも検索が見つかる) に一致し、見つかった語の長さがハイライトされます。cmigemo は不要で、
SKK の辞書とローマ字規則を初回利用時に読み込んで使います。既定でオン (`(setq migemo-mode nil)` か
M-x migemo-mode でオフ)。

プロンプトが開いている間、`(insert "文字列")` はミニバッファに入力し (1 キーのプロンプトは先頭の
1 文字を取る)、`(exit-minibuffer)` は Enter と同じく確定します。init ファイルやエージェントから
プロンプトを操作できます。`(type-string "n")` はキーボードから打ったのと同じ経路 (rune フィルタ) で
入力するので、読み取り専用バッファ (places、understanding、magit) のキーや端末も操作できます。
`(press-key "C-c u")` はキーコードをキーボードと同じ経路で押します。

## プロジェクト

Emacs の project.el と同様です。C-x p f (`project-find-file`) はプロジェクト (現在のファイルの上の
最寄りの `.git`。`git ls-files` で追跡・未追跡ファイルを `.gitignore` 適用で列挙、リポジトリでなければ
そのディレクトリを隠しディレクトリとビルド系を除いて走査) の全ファイルを相対パスで一覧し、絞り込んで
開きます。C-x p p (`project-switch-project`) は以前訪れたプロジェクト (`~/.darger-projects`、新しい順。
任意のディレクトリも入力可) を選んでからその中のファイルを、C-x p b (`project-buffers`) は
プロジェクト配下の開いているバッファを一覧します。C-c p はこれらをまとめた projectile 風の hydra です:
`f` ファイルを開く、`p` プロジェクト切替、`b` バッファ、`s` grep (consult-ripgrep)、`r` rgrep (`*grep*`
バッファへ)、`v` magit、`d` ルートを dired で (`project-dired`)、`l` エージェントに場所を聞く、`q` 閉じる。
プロンプトを開く head で hydra は終わります。head を変えるには `~/.darger.el` で `defhydra` し直します。

## 言語サーバー

言語にサーバーがあるファイルは LSP 経由で診断を受け取ります。サーバーはその言語のバッファが
最初に表示されたときに起動し (言語ごとに一つ、ファイルの上にある `.git` を持つ最も近い
ディレクトリ、なければファイルのディレクトリをルートとする)、終了時に停止します。darger は
最後の編集から 150 ms 後と保存時に全文を送ります。

| 言語 | サーバー (インストールされている最初のものを使う) |
| --- | --- |
| Nim | `nimlangserver` |
| Python | `pyright-langserver --stdio`、`pylsp` |
| Ruby | `solargraph stdio`、`ruby-lsp` |
| GDScript | `tcp://127.0.0.1:6005` (Godot エディタのサーバー) |
| JS/TS | `typescript-language-server --stdio` |
| C/C++ | `clangd` |
| Rust | `rust-analyzer` |
| Go | `gopls` |
| Shell | `bash-language-server start` |
| JSON | `vscode-json-language-server --stdio` |
| YAML | `yaml-language-server --stdio` |
| Markdown | `marksman server` |

見つからないときはエコー領域に一度だけ、例えば `No language server for C/C++ (clangd not
found)` と出ます。言語のコマンド (空白で分割。`tcp://host:port` は起動せず接続する) は
`~/.darger.el` で上書きできます。

```elisp
(lsp-server "C/C++" "clangd --log=error")
(lsp-server "Python" "")   ; Python にはサーバーを使わない
```

- 診断はその範囲に下線を引く (エラー赤、警告黄、情報青、ヒント灰)。モードラインは言語名の
  後に ` E:n W:m` を表示する。カーソルを 500 ms 乗せると、エコー領域が空なら
  `error: message` が出る。
- M-g f (`consult-flymake`) はそれらを `line:col  E|W|I|H  message` としてウィンドウ下部に
  行順で一覧する。選択を動かすとその場所がプレビューされ、Enter で留まり、C-g で戻る。
- M-x `lsp-restart` は現在のバッファのサーバーを再起動する。M-x `lsp-log` はログを開く
  (ポイントは末尾)。ログは一時ディレクトリの `darger-lsp-<language>-<pid>.log` (サーバーの stderr と
  メッセージ。4 MB を超えると作り直され、終了時に削除)。
- 補完 (company 風): カーソル下のポップアップにサーバーの候補が、種類の文字 (f 関数、v 変数、
  m メソッド、c クラス/構造体、k キーワード、t 型、s スニペット、o その他) と詳細付きで並ぶ。
  識別子文字を 2 つ入力して 300 ms 止まるか、サーバーのトリガー文字 (`.` など) の直後に
  自動で開く。C-M-i (`completion-at-point`) はすぐに尋ねる。C-n / C-p (または矢印) で選択、
  Enter / TAB で挿入 (スニペットのプレースホルダはテキストに縮められ、clangd の `#include`
  のような項目の追加編集も入る)、C-g / Escape で閉じ、入力すると一覧が絞られる (一覧が
  打ち切られていたとサーバーが言った場合は 300 ms 止まった後に再び尋ねる)。他のキーは閉じて
  通常通り実行される。`~/.darger.el` の `(setq lsp-auto-complete nil)` で C-M-i だけになる。
- C-c h (`lsp-hover`) はポイントのシンボルについてのサーバーの説明をカーソル下の箱に表示する
  (最大 12 行。長いものは C-n / C-p / C-v / M-v でスクロール)。他のキーで閉じる。
- M-. (`lsp-definition`) は定義にジャンプし、必要ならそのファイルを開く。サーバーがない・
  起動中・定義が見つからない場合は `dumb-jump-go` で検索する。
  M-x `dumb-jump-go` は現在のバッファ（カーソルより上の近い宣言を優先）、次にプロジェクトを
  rg / grep で検索し、複数候補はプレビュー付き一覧で選べる。M-, (`lsp-back`) で
  戻る。元の位置は最新 50 件保たれる。M-x `lsp-type-definition` と `lsp-implementation` も
  同様にジャンプする。M-? (`lsp-references`) は参照を `path:line: text` としてウィンドウ下部に
  ファイルごとにまとめて一覧する。選択を動かすと各参照がプレビューされ、Enter で留まり
  (M-, で戻れる)、C-g で戻る。
- C-c = (`lsp-format-buffer`) はサーバーでバッファを整形する (4 スペースインデント)。C-/ で
  整形全体を一度に undo できる。
- サーバーが 10 秒答えないリクエストは `LSP: <method> timed out` で捨てられる。エディタは
  答えを待ってブロックせず、忙しいサーバーがまだ読んでいないテキストはキューされる
  (Windows では 4 KB ずつ書く)。

## デバッガー（DAP）

Godot エディタをプロジェクト付きで開き、GDScript の保存済みファイルで
`C-c d b` でブレークポイントを置き、`C-c d a` で接続します。
ゲームへの attach に失敗すると `launch {}` でメインシーンの実行を試みます。
ウィンドウなしでエディタを起動する場合は `godot --headless --editor --path <project>` を使えます。

| 言語 | 既定の接続先 |
|---|---|
| GDScript | `tcp://127.0.0.1:6006` |
| Ruby | `tcp://127.0.0.1:12345`（attach 引数 `{"localfs": true}`） |

接続先は `~/.darger.el` の `(dap-adapter "GDScript" "tcp://127.0.0.1:6006")`
で変更できます。

Ruby / Rails は debug gem の `rdbg` を TCP で開いておき、そこへ接続します。

```sh
rdbg --open --port 12345 --nonstop -c -- bin/rails s   # Rails
rdbg --open --port 12345 script.rb                     # スクリプト
```

`--nonstop` を付けると接続しても止まらず、ブレークポイントに来たときだけ止まります
(Rails ではリクエストを送ったとき)。付けないと 1 行目で一時停止して接続を待つので、
`C-c d a` の後に `C-c d c` で続けます。切断 (`C-c d q`) しても rdbg 側のプログラムは
動き続けます。グローバル変数のスコープ (`$LOADED_FEATURES` など) は見出しだけ出して
中身は取りにいかず、200 文字を超える値は省略します。

| キー | コマンド |
|---|---|
| `C-c d a` | `dap-attach` |
| `C-c d b` | `dap-toggle-breakpoint` |
| `C-c d c` | `dap-continue` |
| `C-c d n` | `dap-next` |
| `C-c d i` | `dap-step-in` |
| `C-c d o` | `dap-step-out` |
| `C-c d q` | `dap-disconnect` |

ブレークポイントはガターの赤い `●`（diff-hl より優先）、停止行は背景色で表示します。
停止時はソースへ移動し、下側の読み取り専用 `*dap*` バッファにスタックと
スコープ別の変数（1 階層）、出力を表示します。`n` / `p` で移動、スタック行の
Enter でソースへ移動、`q` でソース側に戻れます。接続は一度に 1 セッションです。
ブレークポイントはファイルパスと行番号で保持し、編集による行ずれは追跡しません。
編集後は保存してブレークポイントを設定し直してください。
`M-x dap-log` で一時ディレクトリの `darger-dap-*.log` を開きます。

## Org と org-roam

Org バッファ (`.org`) では、C-c C-t がポイント上か上方の見出しを TODO、DONE、なしの順に
巡回します。C-c C-c はリスト項目の `[ ]` / `[X]` を切り替えます。M-Enter はその行の下に同じ
種類の見出しかリスト項目を追加します (番号は進み、チェックボックスは空で来ます)。
M-Left / M-Right は見出しを昇格・降格し、M-Up / M-Down はそのサブツリーを上か下の兄弟と
入れ替えます。C-c C-j は M-g l のように見出しを一覧します (プレビューは選択に追従し、C-g で
戻り、ジャンプ後は M-, で戻れます)。C-c C-o はポイントの `[[link]]` をたどります (`id:` は
ノートを開き、`file:` とプレーンなパスはファイルを開き、URL はシステムブラウザへ、
`*Headline` はジャンプ)。C-c . は `<2026-10-07 Wed>` を挿入します。

C-c C-x f (`org-footnote-action`) はポイントに `[fn:N]` の参照を挿入し、
`* Footnotes` の下に定義を作って本文の入力位置へ移動します。脚注上では参照と定義の間を
ジャンプし、M-, で戻れます。M-x org-footnote-preview はカーソル下のボックスに定義を表示
します (C-n/C-p でスクロール)。M-x org-footnote-check は未定義の参照、未参照・重複の定義、
不正な脚注をプレビュー付きのジャンプ一覧にします。名前付きの `[fn:label:本文]`、匿名の
`[fn::本文]`、日本語ラベル、複数行の定義に対応します。ラベルは書き換えず、表示番号は
最初の参照の出現順で決まります。`org-footnote-section` の既定値は `"Footnotes"` で、
`"脚注"` ならその見出しの下へ、`nil` なら最後の定義の後 (定義がなければファイル末尾) に
追加します。`org-footnote-auto-label` は既定の `t` で未使用の最小の正整数、`"note-"` などの
文字列で接頭辞付きの番号、`nil` でラベルの入力になります。M-x org-footnote-insert と
M-x org-footnote-jump も個別に実行できます。

`(setq org-todo-keywords '("TODO(t)" "NEXT(n)" "WAITING(w)" "|" "DONE(d)"))` でキーワード列
(既定 `TODO` `DONE`) を決めます。C-c C-t はその順に巡回してなしに戻り、`|` の後の語 (`|` がなければ
最後の語) は agenda で完了扱い、見出しでは色が付きます (進行中の語は赤・黄・青・マゼンタ・シアンの順、
完了語は薄く)。`(t)` のような選択キーがあるときの C-c C-t は巡回ではなく `TODO: [t] TODO [n] NEXT …`
と尋ねて 1 キーで決めます (SPC でなし)。Emacs の高速 TODO 選択と同じです。

C-c n c (`org-roam-capture`) は題名を尋ね、`org-roam-capture-templates` (`(キー 説明 ファイル名 ヘッダ)`
のリスト) から `org-roam-directory` にノートを作ります。テンプレートが複数なら Emacs の capture と同じく
1 キーで選びます。ファイル名とヘッダでは `${title}`、`${slug}`、`${id}`、`%<書式>`、`%T` が使え、ヘッダに
ID がなければ ID ドロワーを付けます。例: `(setq org-roam-capture-templates '(("z" "🌱 Zettelkasten"
"%<%Y%m%d%H%M%S>.org" "\n#+date: %T\n#+title:${title}\n#+filetags:\n") ("w" "📝 Wiki"
"%<%Y%m%d%H%M%S>.org" "#+title:📝${title}\n#+filetags: :WIKI:\n")))`。C-c n t (`org-roam-tag-add`) は
ファイルの `#+filetags:` にタグを足します (既存ノートのタグを候補に出し、行がなければ `#+title:` の
後に作ります)。

C-c n g (`org-roam-graph`) はノートと `id:` リンクのグラフをブラウザで開きます (ページ内で力学配置。
Graphviz 不要)。今のノートは赤、ホバーで題名・タグ・リンク数、ドラッグで移動、ホイールで拡大縮小。

C-M-y (`org-insert-clipboard-image`) はクリップボードの画像をファイルの隣の
`img/YYYY-mm-dd-HH-MM-SS.png` に保存して (バッファにファイルが必要) `[[file:img/…]]` を挿入します。
Emacs のコマンドと同じで、pngpaste は要りません。使えるのは macOS と Windows です。Linux では
windy の X11 バックエンドに画像クリップボードがないため、非対応というメッセージを出します。

画像リンクは org-display-inline-images のようにインライン表示されます。`[[file:…png]]` (jpg、gif、
webp、bmp も。`~` やファイルからの相対パス可。WebP は macOS の sips 経由) のある行の下に、本文幅と `org-image-max-rows` 行
(既定 15) に収まるよう縮小した絵が入ります。ペイン下端にかかる絵は切り抜かれ、ホイール、C-v / M-v、
リセンターは絵の行数も数えます。ファイルが変わると読み直し、絵をクリックするとその行末に
ポイントが移ります。M-x org-toggle-inline-images で非表示 / 表示を切り替えます。

M-x olivetti-mode で、バッファごとに本文を中央へ寄せる表示を切り替えます。
`olivetti-body-width` (既定 100 セル) より広いペインでは左余白を加え、行番号は本文のすぐ左に
表示します。狭いペインでは余白を加えません。`(setq olivetti-languages '("Org" "Markdown"))`
を設定すると、その言語のファイルを開いたときに自動で有効になります (既定 nil)。

### フォントのインストール

`M-x font-install` で RinMincho / Nerd Fonts Symbols を選べます。候補には取得済みかを表示します。
固定の HTTPS URL から取得し、ZIP と各フォント・ライセンスの SHA-256 を検証してから配置します。
保存先は `font-install-dir` (既定 `~/.darger-fonts/`)。macOS で他のアプリと共有する場合は
`~/Library/Fonts` に設定できます。フォント自体は同梱しません。
`font-auto-install` は既定 `'ask` で、カタログにある小説用フォントが見つからないとき、
セッション中に一度だけ取得を確認します。`t` は自動取得、`nil` は確認しません。
取得後は再起動せず反映します。取得中は C-g で中止できます。失敗すると何も配置せず、理由をエコー行に出します。ツリーのアイコンには `nerd-symbols` を補助フォントとして使い、
不足時は取得コマンドを一度だけ案内します。任意 URL の指定には対応しません。

M-x novel-mode で、バッファごとに小説モードを切り替えます。本文を倫明朝 (RinMincho、
<https://rinmincho.pages.dev/>、SIL OFL 1.1。同梱はしません。`M-x font-install RET rinmincho` で取得できます) で、
既定では縦書きで表示します。行は上から下へ流れ、禁則処理をして次の列へ折り返し、列は右から左へ
進みます。他のバッファのフォントは変わりません。倫明朝にない文字は通常のフォントで表示し、倫明朝が
なければ通常のフォントで動いて、理由をエコー行に出します。

- 縦書きペインのキー: Down / Up で次 / 前の文字、Left / Right で次 / 前の列、C-v / M-v で列単位の
  ページ送り、C-l でカーソルの列を中央、右端、左端の順に。C-n / C-p も ← → と同じく 1 列ずつ
動きます (縦書きでの見た目の行。列内の位置は保ちます)。ホイールは
  列単位で動き、クリックするとその文字にポイントが移ります。行番号は出ません。
- 縦書き用の字形はフォント自身の OpenType `vert` 置換から取ります (`vert` がなければ `vrt2`)。
  どちらもないフォントでは、括弧・ダッシュ・リーダーを 90° 回転し、、。，．と小書きかなを右上へ
  寄せます。
- `!!`、`!?`、`?!`、`??` とちょうど 2 桁の半角数字は、1 マスに横並びの縦中横で表示します。
  `……` と `――` は組の途中で折り返しません (禁則を満たす位置がない場合は従来どおり分割します)。
  その他の半角英数字は 1 マスに 1 文字ずつ、正立させて列の中央に置きます。
- 縦書きペインでは、これらの規則を表示だけに適用します (`novel-display-rules`、既定 t)。
  数字・半角英字・`...`・`15:30` などは、バッファ内も保存ファイルも入力したままです。
  `(setq novel-display-rules nil)` で原文表示に戻せます。本文を書き換えるには引き続き
  `M-x novel-format` を使います。変換グループ内のクリックは原文の先頭に移動し、Down / Up は
  グループ単位で進みます。IME 入力中の行は整形せず表示します。
- `M-x novel-format` は選択範囲、未選択ならバッファ全体を整形します。小説モードがオフでも使え、
  1 回の undo で戻せます。英字・記号の全角化 (縦中横は半角のまま)、2 桁以外の数字の漢数字化
  (年号と 5 桁以上は数字を並べる)、リーダー・ダッシュの偶数化、`」』` 直前の `。` の除去、
  感嘆符・疑問符の後の全角空白挿入を行います。行末・閉じ括弧・次の感嘆符や疑問符の前には空白を
  挿入せず、それ以外の空白、長音 `ー`、単独の `-` は維持します。`hh:mm` の時刻は `hh時mm分`
  にします (`10:00` → `10時`、`3:05` → `三時五分`)。翔夜/エスの
  [「縦書き小説の見栄えを良くする七つのルール」](https://note.com/c_zest/n/ne85625a7b86b) を参考にしています。
- 設定: `novel-font`、`novel-bold-font` (フォント置き場から探すファイル名、またはパス)、
  `novel-vertical` (既定 t。nil で横書き、`novel-body-width` セル幅で中央寄せ、既定 80)、
  `novel-column-spacing` (既定 1.7 文字分)、`novel-font-scale` (既定 1.25、縦書きのみ)、
  `novel-languages`、`novel-file-suffixes` (自動で有効にする条件、既定 nil)。
- 縦書きペインでまだ扱わないもの: 折りたたみ (隠れた行も表示)、インライン画像、レビューの帯、
  対応括弧の強調。横書きの折り返しもまだありません。

Eagle (eagle.cool) からの画像も Emacs と同じ手順で入れられます。C-M-e (`org-insert-eagle-image`) は
キーワード (空なら新しい順) を尋ね、Eagle のローカル API から該当する画像を `name.ext  [タグ]` で
一覧し、C-c e (`org-insert-eagle-image-from-folder`) は先に Eagle のフォルダ (`親/子`) を選びます。
Enter でライブラリ実体へのリンク `[[file:~/…/Library.library/images/ID.info/name.ext]]` を挿入
します。`~` 表記なので、ライブラリを HOME 配下に置いているマシンならどこでも同じリンクで開けます。
Eagle が起動している必要があり (`eagle-api-base`、既定 `http://localhost:41595`)、コピーはしません。
一覧を開いている間、選択中の項目のサムネイルが右上にプレビューされます。

折りたたみは Emacs と同じように動きます。見出しで TAB を押すと FOLDED (サブツリーが隠れ、
見出しの末尾に `...`)、CHILDREN (本文と、折りたたまれた子見出し)、SUBTREE を巡回します。
Shift-TAB はファイル全体を OVERVIEW (トップレベルの見出しだけ)、CONTENTS (すべての見出し、
本文なし)、SHOW ALL と巡回し、`#+startup: folded` (または `overview`、`content`) のファイルは
その状態で開きます。見出し以外での TAB は従来通りインデントです。C-n / C-p、C-v / M-v、C-l は
表示中の行だけを数えます。検索、M-g g、リンク、編集で隠れた行に着くと、そこまでの折りたたみが
開き、途中の兄弟サブツリーは折りたたまれたままです。折りたたみより上の編集は折りたたみを
ずらし、折りたたんだ見出しを削除するとその本文は単に見えるようになります。コマンドは
`M-x org-cycle` と `org-shifttab` です。

C-c j (`org-journal-new-entry`) は org-journal のように日報を付けます。今日のファイルは
`org-journal-dir` / `org-journal-file-format` (既定 `~/org-journal`、`%Y%m%d.org`) で、
なければ `org-journal-file-header` と日付見出し (`org-journal-date-prefix` +
`org-journal-date-format`、既定 `* ` と `%A, %d %B %Y`) を付けて作り、末尾に時刻見出し
(`org-journal-time-prefix` + `org-journal-time-format`、既定 `** ` と `%R `) を足して、
カーソルをその後ろに置きます。`org-extend-today-until` 時 (既定 `"0"`) より前は前日の
ファイルに書きます。`org-journal-dir` は `/ssh:HOST:~/Dropbox/Org` のような TRAMP 形式の
リモートディレクトリでもよく、その日のファイルは C-x C-f と同じく SSH 越しに読み、作り
(ディレクトリは `mkdir -p`)、保存します。新しいファイルには `org-journal-daily-template-file` (既定なし) の内容が
日付見出しの下に入り、最初のエントリの前にその日の節が揃います。`org-journal-add-id` が `t`、
または既定の `'auto` で `org-journal-dir` が `org-roam-directory` の中にあれば、先頭に ID
プロパティドロワーが付いてその日が org-roam のノードになります (`nil` なら付けない)。ID のない
その日のファイルも、次の C-c j / C-c q で付きます。
`org-journal-condition-prompt` が `t` (既定 `nil`) なら、新しいエントリの後に `体調 [1-5]` を
1 キーで聞きます。数字ならその数の `★` を時刻の後ろに置いてカーソルをその後ろに、他のキーなら
スキップします (Emacs のフックと同じ)。書式は strftime の `%Y %y %m %d %e %H %M %S %R %A %a %B %b %j %%` を
受け付け、`(setq system-time-locale "C")` で英語名、`"ja_JP.UTF-8"` で日本語名に固定できます。
未設定なら日本語ロケール (`LANG=ja_JP.UTF-8`、LANG のない macOS のアプリではシステム言語) で
Emacs と同じく `%A` が `火曜日`、`%B` が
`10月` になります。他のツールが書いたその日のファイルは次の C-c j / C-c q で形を揃えます。
`#+title:` がなければヘッダを先頭に足し、既にある最上位見出しを日付見出しとみなして二重には
足しません。C-c q (`org-journal-quick-add`) は今のバッファのまま同じ日のファイルに 1 行
足します。`Journal: ` と尋ね、Enter で `org-journal-time-prefix` + 時刻 + 入力を足します。
`org-journal-time-format` の末尾に改行がなければ同じ行 (`** 14:30 手書きの方が残る`)、改行で
終わっていれば C-c j と同じ配置で時刻見出しの下の行に入力が入ります (`*** =14:30=` の次の行)。
空なら何もせず、C-g で取消です。ファイルがなければ C-c j と同じように作りますが、`体調` は聞きません。足す場所は
ファイルの末尾で、`org-journal-quick-add-headline` (既定 `""`) を指定するとその見出しの節の末尾
(節の末尾の空行の前。見出しがなければ末尾に足す) になります。`"** 今日の出来事"` にすると yuruorg の
日報クイック追記と同じ結果になります。そのファイルを開いているバッファがあればそれを編集して
(undo できます) 保存し、なければファイルに直接 (SSH 越しでも) 書きます。`(org-journal-quick-add "text")`
は尋ねずに足し、複数行の入力は 2 行目以降をエントリの本文にします。C-c t (`org-capture`) は `Capture: ` と尋ね、入力を `org-capture-template`
(既定 `* TODO %?\n`。`%?` が入力、`%t` / `%u` が今日のアクティブ / 非アクティブな
タイムスタンプ、`%T` / `%U` は時刻付き) に通して、`org-capture-file` 内の
`org-capture-headline` のサブツリー末尾 (既定は `""` でファイル末尾、`~/org/inbox.org`) に
入れます。見出しやファイルがなければ作ります。そのファイルのバッファが開いていれば編集して
保存し、なければファイルに直接書き、カーソルは今いる場所から動きません。
`M-x org-agenda` は `org-agenda-files` (パス、パスのリスト、または `.org` を含むディレクトリ。
既定なし) を読み、Emacs の日次アジェンダが今日表示するものを consult 風にプレビュー付きで
一覧します。今日以前に SCHEDULED された TODO (`Scheduled:` / `Sched. 3x:`)、期限切れか 14 日
以内の DEADLINE (`Deadline:` / `In 3 d.:` / `3 d. ago:`)、今日の日付を持つ見出し、そして日付の
ない TODO (`TODO:`) をファイル名付きで並べ、Enter で見出しへ (M-, で戻る)、C-g で元の位置に
戻ります。DONE と他の日の項目は出ません。キーは自分で割り当ててください。例えば
`(global-set-key "C-c a" 'org-agenda)` はエージェントのプロンプトを置き換えます。

`org-super-agenda-groups` は org-super-agenda のようにアジェンダを名前付きのグループに分けます。
`(:name "名前" キー 値)` の一つ一つが `:priority "A"`、`:todo "NEXT"`、`:tag "game"`、
`:scheduled today` に合う項目を取り (先に合ったグループが勝つ)、残りは「その他」に入ります。
既定は Daily dashboard (最重要 / 次にやる / 今日やる / タグ別 / 待ち / 未整理) です。
見出しの優先度 `[#A]` `[#B]` `[#C]` は色付きで、`M-x org-priority` が a / b / c (SPC で削除) を尋ね、
見出し上の Shift-Up / Shift-Down が一段ずつ変えます (見出し以外では従来どおり選択)。

C-c C-w (`org-refile`) はポイントのサブツリーを、今のバッファと `org-agenda-files` の見出し
(`org-refile-targets`、既定 `:maxlevel` 3) から `file.org/親/子` のパスで選んだ見出しの下へ、
レベルを付け直して移します。ない親見出しは確認してから作ります。C-c C-s / C-c C-d は
`2026-11-10`、`+3`、`fri`、空 (今日) から `SCHEDULED:` / `DEADLINE:` を付けます。C-c C-x C-a は
サブツリーを Emacs と同じ `ARCHIVE_TIME` / `ARCHIVE_FILE` / `ARCHIVE_OLPATH` / `ARCHIVE_TODO`
付きで `FILE_archive` へ移し、`M-x org-archive-done-tasks` は DONE をまとめてアーカイブします。

`org-modern-mode` (既定で有効、`M-x org-modern-mode` で切り替え) は TODO キーワードを
`org-todo-keyword-faces` の色のバッジに、`#+begin_src` / `#+end_src` を言語名を残した細線に、
チェックボックスを □ ✓ ■ に、`-` / `+` の箇条を • にして描きます。変わるのは表示だけで、
カーソルのある行は元のテキストのまま見えます。

org-roam ノートは `org-roam-directory` (デフォルト `~/org-roam`。`~/.darger.el` で
`(setq org-roam-directory "~/notes")`) の下にある、ID プロパティドロワーと `#+title:` を持つ
Org ファイルです。ディレクトリはコマンドのたびに、データベースなしで再走査されます。
C-c n f はタイトルを尋ねます。一覧にあるノートで Enter を押すと開き、新しいタイトルで Enter
(一致が並んでいる間に入力したタイトルを取るには M-Enter) を押すと
`<timestamp>-<slug>.org` を作って開きます。C-c n i はポイントに `[[id:…][Title]]` を挿入します
(アクティブなリージョンはタイトルになり、置き換えられます)。C-c n l は現在のノートに
リンクしているノートを、リンク行とともに参照のようにプレビュー付きで一覧します。C-c n d は
今日の `daily/YYYY-MM-DD.org` を開きます (なければ作成)。C-c n j (`org-roam-dailies-capture-today`) は
それを開いて末尾に `* HH:MM ` の見出しを足します。`M-x org-id-get-create` は任意の Org
ファイルに ID を与えてノートにします。

## アーキテクチャ

`src/core.nim` がエディタです。バッファレジストリ、ウィンドウとレンダラ、キーディスパッチ、
プロンプト、オーバーレイ、Lisp インタプリタ、そして他のすべてが差し込まれる API を持ちます。
`src/darger.nim` はウィンドウ (タイトルバー、マウス、キーボードのコールバック) とメインループ
だけを受け持ちます。すべての機能は `src/ext/` 以下の拡張で、`core` を import し、`darger.nim`
から import されたときに自分を登録する Nim モジュールです。`org` (Org と org-roam)、`web`
(eww)、`rss`、`dired`、`help`、`dash`、`blist`、`agent` (一回限りの編集、レビュー、チャット)、
`selfupdate`、`langserver` があります。それぞれが依って立つ純粋なロジック (解析、プロトコル、
ファイル操作) は `src/` 直下の独自モジュールに置かれ、テストを持ちます。

API は `core.nim` の「The extension API」の下にあります。`defineMode` はビュー (`Mode`: 表示する
バッファ、フェイス、モードラインのタグ、エコー行のメッセージ、キーハンドラ、close と
relayout の proc) を登録します。`definePrompt` はミニバッファプロンプト (`Prompt`: 候補、
位置をプレビューするかパスを補完するか、どのビューの上に浮かぶか、そしてプロンプトを開いた
ままにもできる `onAccept`) を登録します。`interp.defPrimitive` は M-x と `global-set-key` 用の
コマンドを追加します。`defaults.add` は組み込みのバインディングの後、`~/.darger.el` の前に
評価される Lisp を供給します。フック: `tickHooks` (ループごとにポーリング)、`messageHooks`
(エコー行の上書き)、`keyFilters`、`runeHooks`、`insertHooks`、`imeHooks`、`escapeHooks`、
`busyHooks`、`cancelHooks` (C-g)、`killHooks`、`saveHooks`、`modifiedIgnore`、`exitHooks`、
`langHints`、そして単一のプロバイダ `dirVisitor`、`marksHook`、`boxHook`、`modeLineHook`、
`startScreen`。ビューは他の機能を直接呼ばずキーマップ (`dispatch(full)`) 経由で届くので、
import を外せば拡張を取り除けます。

## 初期化ファイル

`~/.darger.el` は起動時にデフォルトのバインディングの後に評価され、ディスク上で変わるたび
(0.5 秒ごとに確認) に再評価されるので、保存すればすぐに適用されます。まずデフォルトの
バインディングが復元されるので、ファイルから消した `global-set-key`、`hydra`、`setq` は
デフォルトに戻ります。一方、既に追加されたフィード、LSP サーバー、`defun` は再起動まで
残ります。エコー行は `Loaded ~/.darger.el` かエラーを報告し、ファイルがなければ起動のたびに
`No ~/.darger.el (C-c , creates it)` と表示します。`M-x load-init` で手動で
再読込できます。C-c , で開きます (`(find-file "~/.darger.el")`。既に開いていればそのバッファに
切り替わります)。

`(local-set-key "n" 'next-line)` は現在のバッファだけにキーを割り当てます。
`global-set-key` と同じくシンボル・ラムダ・複数キーの組合せを指定でき、グローバルな割当より優先されます。
バッファを破棄すると割当も消えます。`(buffer-read-only t)` は現在のバッファへの文字入力と
組込みの編集コマンドを拒否し、`(buffer-read-only nil)` で編集を再開できます。
移動・検索・拡張コマンドはそのまま使えます。

初期化ファイルからのフックとエージェント: `(add-hook 'find-file-hook 関数)` は、ファイルが新しい
バッファに開かれた後に関数 (ラムダか `defun` のシンボル) を実行し、`after-save-hook` は現在の
バッファの保存後に実行します。`remove-hook` で外し、`(run-hooks 'my-hook)` で初期化ファイルだけが
知るフックも含めて任意のフックを実行できます。同じ関数は二重には登録されません。初期化ファイルの
再読込はキーと同様にまずフックを空にするので、保存しても重複しません。失敗したフックはエコー行に
報告され、残りのフックは実行されます。フックの中では `(buffer-file-name)` がファイルのパス
(ファイルのないバッファでは nil)、`(buffer-name)` が名前、`(buffer-string)` が本文です。
`(file-string "path")` はファイルを読みます (`~` は展開、`/ssh:` も可。無ければ nil)。
`(org-journal-file N)` は今日から N 日のジャーナルファイルのパスです (0 が今日、-1 が昨日。
`org-extend-today-until` を考慮。存在しなくても返します)。`(agent-ask "prompt" 関数)` は
プロンプトを `agent-command` にプロジェクトルートで送り、エディタを止めずに、返事が届いたときに
関数を返事の文字列で呼びます。そのとき現在のバッファは別のものかもしれないので、挿入する前に
`buffer-file-name` を確かめてください。エージェントは同時に一つだけで、実行中に聞くとエラーに
なります。たとえば、今日の日報を開いたときに昨日の日報から一つ質問させるには:

```elisp
(add-hook 'find-file-hook
  (lambda ()
    (let ((yesterday (file-string (org-journal-file -1))))
      (if (and yesterday (string= (buffer-file-name) (org-journal-file 0)))
          (agent-ask (concat "これは昨日の日報です。読んで、今日の私に聞きたいことを一つだけ、一行で。\n\n" yesterday)
                     (lambda (answer) (message answer)))))))
```

`global-set-key`、`setq`、`message`、`insert`、`command` のほかに、
`(load-theme "catppuccin")`、`(set-font "path")`、`(set-fallback-fonts "path;path")`、
`(find-file "path")` (`~` は展開)、`save-buffer`、`kill-emacs`、`skk-mode`、
`zoom-in` / `zoom-out` / `zoom-reset`、
`(eww "url")`、`(background-shader "path")`、`(setq background-shader-dim 0.6)`、
`(setq truncate-lines nil)`、`(setq word-wrap t)`、`visual-line-mode`、`toggle-truncate-lines`、
`(rss-feed "url")`、`(setq fetch-command "...")`、
`(setq eww-search-prefix "...")`、`(ignore-errors ...)` (本体を評価し、失敗してもファイルの読込を止めずに `nil` を返す)、
そして `(hydra "PREFIX" "hint")` が使えます。hydra は
1 キーのプレフィックスを粘着にします。割り当てられた `PREFIX x` コマンドの後もプレフィックスが
有効なままで、ヒントがエコー領域に出ます。デフォルトの
`(hydra "f2" "zoom  g:in  l:out  0:reset")` がその例です。Emacs の hydra を一つの形で書くには `defhydra`
を使います:

```elisp
(defhydra "C-c w" "windows"
  '(("o" other-window "other")
    ("2" split-window-below "split below")
    ("3" split-window-right "split right")
    ("1" delete-other-windows "only" :exit)
    ("q" nil "quit")))
```

prefix (`C-c w` のようなコードも可) が粘着になり、各 head がその下のキーになります。有効な間は
モードラインの上の箱に head が `[キー] 説明` の列で並び、最後の行にどのキーで抜けるかが出ます。
`:exit` 付きの head はコマンドを実行して抜け、コマンドが `nil` なら抜けるだけ、それ以外の未割り当ての
キーは抜けてから普通に動きます。`(hydra-enter "C-c w")` で Lisp から (または普通のキーに割り当てて)
hydra を開けます。既定のズームもこれで定義しています:
`(defhydra "f2" "zoom" '(("g" zoom-in "in") ("l" zoom-out "out") ("0" zoom-reset "reset")))`。

```elisp
(global-set-key "f2 r" 'zoom-reset)
(load-theme "catppuccin")
```

## SKK 入力

C-\ または C-x C-j (`skk-mode`) は内蔵の DDSKK 風 SKK を切り替えます (オフにすると進行中の
ものを確定します)。モードラインは `[かな]`、`[カナ]`、`[SKK]` (ラテン) を表示し、オフなら
何も出ません。保留中のローマ字、`▽読み`、`▼候補` は IME の変換中テキストのようにカーソル位置に
インラインで描かれ、バッファはかなが完成するか変換が確定したときにだけ、通常の挿入経路で
変わります (確定は 1 つの undo ステップ)。`~/.darger.el` に `(skk-mode 1)` と書くと起動時から
SKK がオンになります。Emacs と同じく正の引数でオン、それ以外でオフ、引数なしで切り替えなので、
ファイルの再読込でも設定が保たれます。`(skk-latin-mode 1)` なら ASCII のまま始まり、C-j で
かなに入ります。

- 直接入力は DDSKK のローマ字規則に従う。`nn`/`n'` → ん、子音の重ね → っ、`x` + 母音 /
  `xtu` / `xya` / `xwa` で小書き、`-` ー、`~` 〜、`! ? : [ ]` は全角、
  `z/ z. z, z- zh zj zk zl z[ z]` → `・ … ‥ 〜 ← ↓ ↑ → 『 』`。`.` と `,` は DDSKK の
  `skk-kutouten-type` に従い、既定 `"jp"` で `。` `、`、`"en"` で `．，`、`"jp-en"` で `。，`、
  `"en-jp"` で `．、`、`"ascii"` なら打ったまま。数字、空白は
  ASCII のまま。`(` はカーソルを中に置いて （） を挿入し、`)` は続く ） を飛び越える。`q` で
  カタカナ切替、`l` でラテンへ、`L` で全角英数 (`[全英]`。`Abc 1` → `Ａｂｃ　１`)、どちらからも
  C-j でひらがなに戻る。
- ▽: 大文字か `;` で読みを始める。2 つ目の大文字 (または `;`) が送り仮名を示す (`OkuRi` → 送り。
  かなが完成し次第変換)。SPC で変換、Enter / C-j で改行なしに読みを確定、`q` でカタカナとして
  確定、Backspace で最後のかなを削除、C-g でキャンセル。Enter、Backspace、Tab はここでは
  C-m、C-h、C-i と同じ意味。`(setq skk-egg-like-newline nil)` にすると、▽ / ▼ での Enter は
  DDSKK の既定どおり確定してから改行も入れる。既定の `t` は確定のみ。Tab は skk-comp のように読みを補完する。入力した文字で始まる辞書の
  見出し語 (ユーザー辞書が先、次に本辞書、五十音順。送りあり見出しは除く) に読みが置き換わり、
  もう一度 Tab で次、最後の次は入力した文字に戻る。補完の続きを打つこともでき、SPC で変換する。
- `/` で abbrev の読みを始める (`▽` に ASCII をそのまま入力。ローマ字変換なし、大文字と `;` も
  文字のまま)。`/dog` SPC は見出し語 `dog` を引くので、ユーザー辞書に `dog /犬/` があれば 犬 に
  なる。Enter で ASCII のまま確定、Tab は ASCII の見出し語だけを補完し、候補がなければ ASCII の
  見出し語で登録する。終わるとかな入力に戻る。
- ▼: SPC / `x` で候補 1-4 を順に進み、C-n / C-p (または矢印) はどこでも 1 候補ずつ進む・戻る。
  5 つ目からは現在のページ 7 件がカーソルの下に一覧で出て、選択キー `a s d f j k l` が付き、
  選択中の候補がハイライトされる (プロンプト内ではエコー行に `A:… ▶S:… D:…  [残り N]`)。
  SPC / `x` でページを変え、先頭候補での C-p は ▽ に戻る。Enter / C-j で確定、Backspace か
  C-g で ▽ に戻り、他のかなキーは確定して続ける。
- 候補のない読み、または最後の候補を越えた SPC は、DDSKK の辞書登録プロンプト
  `辞書登録 「よみ」: ` を開く (中でも SKK が使える)。単語を入れて Enter でユーザー辞書に登録して
  挿入し (送り仮名付き)、空の Enter か C-g で読みを残して ▽ に戻る。別のプロンプトの中では
  `No candidates for …` と言って ▽ に戻るだけ。
- 他のコマンド (C-a、C-f、M-x、C-x …) は、DDSKK と同様にまず SKK の進行中の入力を確定して
  から実行されるので、▽ / ▼ が元のカーソル位置に取り残されない。SKK はアクティブな Windows
  IME の変換中には関与しない。find-file、write-file、agent、バッファ、consult-line、isearch の
  ミニバッファも SKK を使う。y/n と goto-line のプロンプトは通さない。
- メイン辞書は `$env:DARGER_SKK_JISYO`、なければ `~/Dropbox/.emacs.d/skk-get-jisyo/SKK-JISYO.L`、
  `~/.emacs.d/skk-get-jisyo/SKK-JISYO.L`、`~/.skk/SKK-JISYO.L`、`/usr/share/skk/SKK-JISYO.L` の
  うち最初に存在するもの (1 行目に `coding: euc-jp` クッキーがあれば EUC-JP、なければ UTF-8)。
  最初の切替時に読み込み、`SKK: N entries loaded (t ms)` と報告する。なくてもかな入力は動き、
  変換は `No dictionary` と言う。
- ▼ からの確定のたびに選択を先頭に動かし、`~/.darger-skk-jisyo` (UTF-8 の SKK 形式。最初に
  検索され、キーは最近順ではなくソート) を書き直す。Emacs の `~/.skk-jisyo` には触れない。
- 辞書の候補は注釈 (`仮名;note`) を保ちます。▼ と確定では単語だけを使い、候補ボックスには注釈を
  横に出します。`(concat "a\057b")` 形式の候補 (SKK で `/` や `;` を書く方法) は評価して `a/b` を
  表示・挿入します。登録する語に `/` や `;` が含まれればその形式で書き、`単語;注釈` と入力すれば
  注釈付きで登録されます。
- 未実装: `l` 接頭辞の小書き (DDSKK と同じく `l` はラテンモードのキーなので `x` を使う)、
  送り `[…]` ブロック。

Windy 0.5.0 は Windows の WM_KEYDOWN の繰り返しイベントを `onButtonPress` に転送するので、
押しっぱなしのコマンドキーは OS ネイティブのリピートを使います。`onRune` は印字可能な
テキストだけを扱います。

Nimble が `~/.nimble/nimbledata2.json` を更新できないサンドボックスでは、インストール済みの
`pkgs2` ディレクトリと `*.json` ファイルを `~/.nimble` から `nimcache/nimble` にコピーし、
次を使います。

```powershell
nimble --nimbleDir:nimcache/nimble --offline build -d:release
```

コンパイラのキャッシュファイルはすべてプロジェクトの `nimcache/` ディレクトリ以下に残ります。
