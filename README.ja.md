<h1 align="center">tmux-persist-revamped</h1>

<div align="center">

<strong>tmuxのすべてのセッション、ウィンドウ、ペインを保存し、タイマーで自動保存して、再起動後にすべて復元します。</strong>

[English](README.md) &nbsp;|&nbsp; 日本語 &nbsp;|&nbsp; [简体中文](README.zh-Hans.md) &nbsp;|&nbsp; [繁體中文（香港）](README.zh-HK.md)

[![ci](https://img.shields.io/github/actions/workflow/status/tmux-revamped/tmux-persist-revamped/ci.yml?branch=main&style=flat-square&label=ci)](https://github.com/tmux-revamped/tmux-persist-revamped/actions/workflows/ci.yml)
[![release](https://img.shields.io/github/v/release/tmux-revamped/tmux-persist-revamped?style=flat-square&label=release)](https://github.com/tmux-revamped/tmux-persist-revamped/releases/latest)
[![openssf scorecard](https://img.shields.io/ossf-scorecard/github.com/tmux-revamped/tmux-persist-revamped?style=flat-square&label=openssf%20scorecard)](https://scorecard.dev/viewer/?uri=github.com/tmux-revamped/tmux-persist-revamped)
[![license](https://img.shields.io/github/license/tmux-revamped/tmux-persist-revamped?style=flat-square&label=license)](LICENSE)

<p align="center">
  <a href="#クイックスタート"><strong>クイックスタート</strong></a> &nbsp;|&nbsp;
  <a href="#使い方">使い方</a> &nbsp;|&nbsp;
  <a href="#how-it-works">仕組み</a> &nbsp;|&nbsp;
  <a href="#screens">画面</a>
</p>

</div>

<p align="center">
  <img src="screens/hero.gif" alt="保存したサーバーのセッションを復元し、prefix C-s で保存し、スロットを選び、メニューを開く persist-revamped" width="800">
</p>

```console
$ persist-revamped save work
Saved. 3 windows and 3 panes are in /Users/Shared/demo/home/.local/state/tmux/persist/slots/work.txt.
$ persist-revamped slots
work
$ persist-revamped verify work
OK   schema version 1
OK   3 window record(s)
OK   3 pane record(s)
```

コマンド **19** 個、設定 **29** 個、タイマー保存のデーモン **1** つ、macOS と Linux、tmux **3.2** 以降。

---

## クイックスタート

### 前提条件

| ツール | バージョン | 用途 |
| :--- | :--- | :--- |
| tmux | 3.2 以降 | ファミリーの下限 |
| gum | 任意 | `persist-revamped` のメニュー、表、色。ない場合はすべてのコマンドがプレーンテキストで出力します |
| fzf | 任意 | gum がないときのスロット選択 |
| launchctl または systemctl | 任意 | macOS または Linux のログインエージェント |
| bash | 任意 | フックは bash があれば bash で、なければ sh で実行されます |

BSD、GNU、uutils、BusyBox のツールで Linux と macOS 上で動作します。`persist-revamped doctor` がすべてのツールを示し、足りないものを知らせます。

### インストール

[TPM](https://github.com/tmux-plugins/tpm) を使う場合は、`~/.tmux.conf` にプラグインを追加して `prefix + I` を押します。

```tmux
set -g @plugin 'tmux-revamped/tmux-persist-revamped'
```

手動でインストールするには、リポジトリをクローンし、`~/.tmux.conf` からエントリポイントを実行します。

```bash
git clone https://github.com/tmux-revamped/tmux-persist-revamped ~/.tmux/plugins/tmux-persist-revamped
```

```tmux
run-shell ~/.tmux/plugins/tmux-persist-revamped/persist-revamped.tmux
```

クローン内で `make install` を実行すると、`persist-revamped` が `~/.local/bin` に、man ページと補完が `~/.local/share` に入ります。

### 確認

```bash
~/.tmux/plugins/tmux-persist-revamped/bin/persist-revamped doctor
```

## 使い方

`prefix + C-s` で保存し、`prefix + C-r` で最後の保存を復元します。プラグインを読み込むとデーモンが起動し、セッション、ウィンドウ、ペイン、フォルダー、プログラムが変わると 10 秒以内に保存し、さらに 15 分ごとにも保存します。保存は、すべてのセッション、ウィンドウ、ペインについて、名前、番号、レイアウト、ズーム、アクティブなウィンドウとペイン、各ペインのフォルダー、実行中のプログラムを記録します。復元はこのツリーを作り直し、すべてのペインを保存したフォルダーで開き、ビューアーかあなたのリストにあるプログラムをもう一度起動します。ほかのプログラムは、実行できるようにプロンプトに入力しておきます。

サーバーの起動時に復元し、保存の間隔を短くするには次のようにします。

```tmux
set -g @persist_revamped_restore_on_start 'on'
set -g @persist_revamped_interval '5'
set -g @persist_revamped_processes 'lazygit k9s'
```

すべての操作はコマンドでもあるため、キー、ポップアップ、スクリプトは同じコードに届きます。

| コマンド | 動作 |
| :--- | :--- |
| `apply` | キーを割り当て、イベントフックを設定し、タイマー保存を始めます。エントリポイントが実行します |
| `save [slot]` | 今すぐ保存します。名前を渡すとそのスロットに保存します |
| `restore [slot]` | 最後の保存または名前付きスロットを復元します。何も保存がないときは tmux のメッセージで知らせます |
| `merge session [slot]` | その名前のセッションがないときだけ、そのセッションを復元します |
| `slots` | 名前付きスロットを一覧表示します |
| `pick` | gum または fzf でスロットを選んで復元します |
| `history [slot]` | 最後の保存またはスロットの履歴を新しい順に、ID、経過時間、数とともに一覧表示します |
| `rewind ID [SESSION [NAME]]` | 履歴の保存 `ID` を復元します。`SESSION` を指定するとそのセッションだけを、`NAME` があればその名前で復元します |
| `import [FILE]` | tmux-resurrect の保存をスロット `resurrect` に変換します。`restore resurrect` で復元します。`FILE` の既定は tmux-resurrect の `last` です |
| `closed` | このサーバーで閉じたウィンドウとペインを、新しい順に、経過時間とフォルダー付きで一覧表示します |
| `reopen [N]` | 閉じた項目 `N` を戻します。ウィンドウは元の番号に、ペインは隣のペインの横に、それぞれのフォルダーで開きます。`N` がなければ選択します |
| `preview [slot]` | ファイル、スキーマ、保存元のホーム、ウィンドウ数とペイン数を表示します |
| `verify [slot]` | ヘッダー、レコード数、保存の古さを確認します |
| `auto` | 前回のタイマー保存から間隔が過ぎていれば保存します |
| `event` | クローズフック用に、デバウンス期間に一度だけ保存します |
| `daemon` | タイマー保存をフォアグラウンドで実行します |
| `boot` | サーバーの起動後に一度だけ復元します |
| `boot-install` | ログインエージェントを書き込んで読み込みます |
| `boot-uninstall` | ログインエージェントを解除して削除します |
| `boot-sync` | `@persist_revamped_boot` に合わせてログインエージェントを入れるか外します |
| `doctor` | このマシンを確認します |
| `version` | バージョンを表示します |
| `help` | ヘルプページを表示します |

## 設定

プラグインを読み込む前に、`~/.tmux.conf` でオプションを設定します。ツールは各オプションを `--scope-socket` のようなダッシュ付きの長いオプションと、`PERSIST_REVAMPED_SCOPE_SOCKET` のような環境変数で受け取ります。コマンドラインが環境変数に、環境変数が tmux オプションに、tmux オプションがデフォルトに優先します。tmux で空に設定したオプションはデフォルトを意味します。

| オプション | デフォルト | 意味 |
| :--- | :--- | :--- |
| `@persist_revamped_interval` | `15` | タイマー保存の間隔（分）。`0` でタイマー保存をオフにします |
| `@persist_revamped_watch` | `10` | セッション、ウィンドウ、ペインの追加、削除、移動、名前の変更と、フォルダーやプログラムの変化を確かめる間隔（秒）。変化があればすぐに保存します。`0` で確認をオフにします |
| `@persist_revamped_dir` | なし | 保存フォルダー。デフォルトは `$XDG_STATE_HOME/tmux/persist`。先頭の `~` と `$HOME`、`$HOSTNAME` は展開されます |
| `@persist_revamped_scope_socket` | `on` | デフォルトのソケット以外のサーバーごとに専用のフォルダーを使います |
| `@persist_revamped_processes` | なし | 組み込みのビューアーに加えて、保存した行でもう一度起動するプログラム。各項目はシェルのグロブです |
| `@persist_revamped_capture_panes` | `off` | `on` で各ペインの表示テキストを保存し、復元時に描き直します |
| `@persist_revamped_capture_args` | `off` | `on` で各プログラムのコマンドライン全体を保存して再実行します。シェルのメタ文字や引用符を含む行は、プログラム名だけで再実行されます |
| `@persist_revamped_scrollback` | `0` | ペインの保存で画面より上の履歴を何行残すか |
| `@persist_revamped_track` | すべて | スペース区切りのシェルのグロブ。どれかに一致するセッションだけを保存します |
| `@persist_revamped_ignore` | なし | スペース区切りのシェルのグロブ。どれかに一致するセッションは保存しません |
| `@persist_revamped_ai_resume` | `on` | `on` でペインが実行していた AI コーディングセッションを再開します。Claude Code はセッション ID で、Codex は開いているセッションファイルで、OpenCode はペインのタイトルに出ているセッションで、Copilot、Crush、Gemini、Qwen、Amp、Aider は最新のセッションで再開します。一致しない Codex のペインは Codex のセッション選択画面を開き、一致しないか検索に 5 秒以上かかる OpenCode のペインは最新のセッションを開きます。`capture_args` が on なら、`--model` か `-m` で選んだモデルと、Codex の `-p` で選んだプロファイルも引き継ぎます |
| `@persist_revamped_redact` | なし | ペインのテキストを保存しない追加のプログラム。`ssh sudo su vault gpg pass op ssh-add openssl` に追加されます |
| `@persist_revamped_restore_on_start` | `off` | `on` でサーバーの起動時に最後の保存を復元します |
| `@persist_revamped_halt_file` | `<save folder>/no-restore` | このファイルがある間は、起動時の復元をスキップします |
| `@persist_revamped_boot` | `off` | `on` でログイン時に tmux サーバーを起動するログインエージェントを入れます |
| `@persist_revamped_boot_command` | `new-session -d` | ログインエージェントが tmux に渡す引数 |
| `@persist_revamped_boot_label` | `tmux-persist-revamped` | launchd のラベルまたは systemd のユニット名 |
| `@persist_revamped_boot_grace` | `60` | 起動時の復元のあと、タイマー保存とイベント保存を行わない秒数 |
| `@persist_revamped_backups` | `5` | 各スロットの履歴に残す最新の保存の数。現在のものを含みます。これとは別に、1 日分は 1 時間ごとの最後の保存を、1 週間分は 1 日ごとの最後の保存を残します。下限は `1` です |
| `@persist_revamped_event_debounce` | `0` | 秒数。`0` より大きいと、セッションやウィンドウを閉じたときの保存は期間に一度までになります |
| `@persist_revamped_loss_grace` | `15` | 秒数。ウィンドウやペインが減るだけの定期保存とイベント保存は、その状態がこの秒数続くまで待つので、シャットダウン中の保存が完全な保存を置き換えることはありません。`0` ですぐに保存します |
| `@persist_revamped_stale_secs` | `0` | `verify` がこの秒数より古い保存を警告します。`0` でチェックをオフにします |
| `@persist_revamped_notify` | `0` | `1` にすると、保存に失敗したときに理由を添えたタイトル "Save failed" のデスクトップ通知を送ります。その後の保存が成功しても通知はありません。Linux では `notify-send`、macOS では `osascript` が必要です |
| `@persist_revamped_vim_sessions` | `off` | `on` で、ペインのフォルダーに `Session.vim` があるとき vim、nvim、vi、gvim、mvim を `-S` 付きで開き直します |
| `@persist_revamped_rewrite_home` | `off` | `on` で保存されたホームフォルダーを現在のものに書き換えます。マシン間で移した保存向けです |
| `@persist_revamped_save_key` | `C-s` | 保存するプレフィックスキー。`off` で何も割り当てません |
| `@persist_revamped_restore_key` | `C-r` | 復元するプレフィックスキー。`off` で何も割り当てません |
| `@persist_revamped_pick_key` | なし | ポップアップでスロット選択を開くプレフィックスキー |
| `@persist_revamped_pre_save_hook` | なし | 保存の前に毎回実行するシェルコマンド |
| `@persist_revamped_post_save_hook` | なし | 保存が成功するたびに実行するシェルコマンド |
| `@persist_revamped_pre_restore_hook` | なし | 復元の前に毎回実行するシェルコマンド |
| `@persist_revamped_post_restore_hook` | なし | 復元のたびに実行するシェルコマンド |

組み込みのビューアーは `vi vim nvim view gvim mvim emacs nano hx less more man tail top htop btop tig lazygit irssi weechat mutt claude codex` です。ビューアーは、保存した行に `vim -c`、`less -o`、`man -P` のようにコマンドを実行したりファイルを書いたりするオプションがなければもう一度起動します。あれば、その行をプロンプトに入力するだけで実行しません。`ssh`、`mosh`、`watch` を含むほかのプログラムを実行していたペインは、正しいフォルダーのシェルとして戻り、プログラムの行がプロンプトに入力されるので、Enter でもう一度実行できます。確認なしで起動したいプログラムは `@persist_revamped_processes` に加えます。`@persist_revamped_enable_logging` を `1` にすると、エラーを `~/.tmux/persist-revamped-logs` に書きます。`@revamped_theme` はファミリーのすべてのツールの見た目を決めます。

## キーバインド

| キー | 動作 | オプション |
| :--- | :--- | :--- |
| `prefix + C-s` | 保存 | `@persist_revamped_save_key` |
| `prefix + C-r` | 最後の保存を復元 | `@persist_revamped_restore_key` |
| 未割り当て | ポップアップでスロットを選ぶ | `@persist_revamped_pick_key` |

`C-s` と `C-r` は、tmux-revamped ファミリーがこのプラグインに割り当てたキーです。修飾キーを離さずに保存と復元ができるよう `C-` を使います。ほかの割り当てがすでに持っているデフォルトのキーはそのままにされ、`persist-revamped doctor` が知らせます。`off` にしたキーは何も割り当てません。

<a id="how-it-works"></a>

## 仕組み

**保存。** 保存は `list-windows -a` と `list-panes -a` でサーバーを読み、ウィンドウとペインごとにエスケープしたレコードを一時ファイルに書き、タイムスタンプ付きの名前で `history/` に移します。スロットである `last.txt` または `slots/NAME.txt` は最新のファイルへのリンクです。中断された保存が不完全なファイルを残すことはありません。`capture_panes` が `on` のとき、各ペインの最後のキャプチャはスロットの隣の `panes/` に保持され、前回の保存以降ウィンドウに何も出力されていないペインは再キャプチャせずにそれを使います。

**履歴。** 直前と同じ保存は捨てられます。履歴には最新の `@persist_revamped_backups` 個の保存と、1 日分の各時間の最後の保存、1 週間分の各日の最後の保存を残し、ほかは削除します。`history` で一覧表示し、`rewind ID` で一つを、またはそのセッションの一つだけを、元の名前か別の名前で復元します。ウィンドウのある保存を、ウィンドウのない保存が置き換えることはありません。サーバーは起動中と最後のセッションを閉じる間セッションを持たないためです。ウィンドウやペインが減るだけの定期保存とイベント保存は、その状態が `@persist_revamped_loss_grace` 秒続くまで待ちます。シャットダウンはそれらを一つずつ閉じ、そこまで続かないからです。何かが増える保存はすぐに書き込まれ、`save` は常に書き込みます。保存は一度に一つで、強制終了された保存が 2 分を超えて保持できないロックファイルで守られます。最後の保存より後に保存済みセッションと同じ名前で開かれ、保存したレコードよりウィンドウが少ないセッションは、タイマー保存とイベント保存でそのレコードを置き換えません。セッションのウィンドウ数が保存時に並ぶまで、それらの保存は保存済みのレコードを残します。`restore` の後はそうなります。`save` はセッションをそのまま書きます。

**復元。** 復元は各セッションを作り直し、すべてのウィンドウを保存した番号に戻します。その番号が使われていれば空いている番号に置きます。すべてのウィンドウとペインは保存したフォルダーで作られます。ビューアー、あなたのリストのプログラム、そして一つのホストにログインするだけの行の `ssh` と `mosh` は、ペインのシェルが起動してからもう一度起動します。ほかのプログラムの行は Enter なしで入力します。レイアウト、アクティブなウィンドウ、アクティブなペイン、ズームは最後に適用します。bash 版が書いたファイルも復元でき、ファイル形式とスキーマのバージョンは変わりません。起動時の復元は、起動時に tmux が開いたセッションを、名前が数字で、保存に含まれず、手を付けていないペインが一つだけのときに閉じ、そのクライアントを最初に復元したセッションに移します。

**タイマー保存。** `apply` はサーバーごとにデーモンを一つ起動します。デーモンはティッカーを確保し、最初のティックを飛ばし、その後は `@persist_revamped_watch` 秒ごとにセッション、ウィンドウ、ペイン、フォルダー、プログラムを前回の確認と比べ、違いがあれば保存し、1 分に一度 `auto` を実行します。ほかのプロセスがティッカーを確保するかサーバーがなくなると終了します。間隔と監視の両方が `0` のときは起動しません。1 回の確認は 10 ウィンドウ、19 ペインの Mac で約 34 ms の CPU 時間なので、既定の 10 秒では CPU 1 コアの約 0.3% を使います。

**複数のサーバー。** デフォルトのソケットだけが保存フォルダーの直下に保存します。`-L name` で起動したサーバーは `servers/name/` に、`-S path` で起動したものはそのパスから付けた名前のフォルダーに保存します。

**ログインエージェント。** `@persist_revamped_boot` が on のとき、macOS では `~/Library/LaunchAgents/` に launchd エージェントを、Linux では `~/.config/systemd/user/` に systemd のユーザーユニットを書きます。ログイン時に tmux サーバーを起動するので、起動時の復元はどのターミナルが開くより前に実行されます。macOS ではエージェントの `ProcessType` を `Interactive` にします。launchd はこの指定のないエージェントの CPU とディスクの使用を抑え、tmux の中で起動したすべてのプログラムがその制限を引き継ぐからです。実行中のサーバーは起動時の制限を保つので、変更は tmux を再起動したときに反映されます。launchd と systemd は短い `PATH` でプログラムを起動し、tmux やプラグインが呼ぶツールが見つからないことがあるため、エージェントはインストール時の `PATH` を保持します。起動ごとの同期は、その `PATH` で tmux が見つかる限りそのまま残します。新しい `PATH` を記録するには、シェルから `boot-install` を実行します。置き換えるファイルは `NAME.bak` として残ります。

**停止ファイル。** 復元で壊れたものが戻ったら、停止ファイルを作ってクリーンなサーバーを起動します。ファイルを削除するまで、起動時の復元はオフのままです。セッショングループは作り直されません。グループのセッションは別のセッションとして戻ります。

<a id="screens"></a>

## 画面

<details>
<summary>実際の tmux の中で <code>make screens</code> で録画した全画面。押したキーはすべてステータス行に表示されます</summary>
<br>

<table>
<tr>
<td width="50%" valign="top"><img src="screens/before.png" alt="persist-revamped: 復元前のセッション"><br><sub>復元前のセッション, 録画元 <code>hero.tape</code></sub></td>
<td width="50%" valign="top"><img src="screens/restored.png" alt="persist-revamped: prefix C-r で保存したセッションを復元"><br><sub>prefix C-r で保存したセッションを復元, 録画元 <code>hero.tape</code></sub></td>
</tr>
<tr>
<td width="50%" valign="top"><img src="screens/saved.png" alt="persist-revamped: prefix C-s で保存し、preview で保存を読む"><br><sub>prefix C-s で保存し、preview で保存を読む, 録画元 <code>hero.tape</code></sub></td>
<td width="50%" valign="top"><img src="screens/picker.png" alt="persist-revamped: prefix P でスロット選択を開く"><br><sub>prefix P でスロット選択を開く, 録画元 <code>hero.tape</code></sub></td>
</tr>
<tr>
<td width="50%" valign="top"><img src="screens/menu.png" alt="persist-revamped: メニュー"><br><sub>メニュー, 録画元 <code>hero.tape</code></sub></td>
<td width="50%" valign="top"><img src="screens/doctor.png" alt="persist-revamped: doctor がすべてのツールと設定を確認"><br><sub>doctor がすべてのツールと設定を確認, 録画元 <code>hero.tape</code></sub></td>
</tr>
<tr>
<td width="50%" valign="top"><img src="screens/save.png" alt="persist-revamped: save が名前付きスロットを書く"><br><sub>save が名前付きスロットを書く, 録画元 <code>features.tape</code></sub></td>
<td width="50%" valign="top"><img src="screens/slots.png" alt="persist-revamped: slots が名前付きスロットを一覧表示"><br><sub>slots が名前付きスロットを一覧表示, 録画元 <code>features.tape</code></sub></td>
</tr>
<tr>
<td width="50%" valign="top"><img src="screens/preview.png" alt="persist-revamped: preview がスロットを読む"><br><sub>preview がスロットを読む, 録画元 <code>features.tape</code></sub></td>
<td width="50%" valign="top"><img src="screens/verify.png" alt="persist-revamped: verify がスロットを確認"><br><sub>verify がスロットを確認, 録画元 <code>features.tape</code></sub></td>
</tr>
<tr>
<td width="50%" valign="top"><img src="screens/capture.png" alt="persist-revamped: --capture-panes on が各ペインの表示を保存"><br><sub>--capture-panes on が各ペインの表示を保存, 録画元 <code>features.tape</code></sub></td>
<td width="50%" valign="top"><img src="screens/agent.png" alt="persist-revamped: boot-install がログインエージェントを書く"><br><sub>boot-install がログインエージェントを書く, 録画元 <code>features.tape</code></sub></td>
</tr>
<tr>
<td width="50%" valign="top"><img src="screens/agent-removed.png" alt="persist-revamped: boot-uninstall がそれを削除"><br><sub>boot-uninstall がそれを削除, 録画元 <code>features.tape</code></sub></td>
<td width="50%" valign="top"><img src="screens/apply.png" alt="persist-revamped: apply がキーを割り当てる"><br><sub>apply がキーを割り当てる, 録画元 <code>features.tape</code></sub></td>
</tr>
<tr>
<td width="50%" valign="top"><img src="screens/plain-menu.png" alt="persist-revamped: gum なしのメニュー"><br><sub>gum なしのメニュー, 録画元 <code>stills.tape</code></sub></td>
<td width="50%" valign="top"><img src="screens/plain-doctor.png" alt="persist-revamped: gum なしの doctor。macOS 標準のツールで"><br><sub>gum なしの doctor。macOS 標準のツールで, 録画元 <code>stills.tape</code></sub></td>
</tr>
<tr>
<td width="50%" valign="top"><img src="screens/version.png" alt="persist-revamped: バージョン"><br><sub>バージョン, 録画元 <code>stills.tape</code></sub></td>
<td width="50%" valign="top"><img src="screens/error.png" alt="persist-revamped: 不明なコマンド"><br><sub>不明なコマンド, 録画元 <code>stills.tape</code></sub></td>
</tr>
<tr>
<td width="50%" valign="top"><img src="screens/accent.png" alt="persist-revamped: PERSIST_REVAMPED_ACCENT のアクセント"><br><sub><code>PERSIST_REVAMPED_ACCENT</code> のアクセント, 録画元 <code>stills.tape</code></sub></td>
<td width="50%" valign="top"><img src="screens/themes.png" alt="persist-revamped: 6 つのテーマのヘッダー"><br><sub>6 つのテーマのヘッダー, 録画元 <code>themes.tape</code></sub></td>
</tr>
<tr>
<td width="50%" valign="top"><img src="screens/help.png" alt="persist-revamped: ヘルプページ"><br><sub>ヘルプページ, 録画元 <code>help.tape</code></sub></td>
<td width="50%" valign="top"></td>
</tr>
</table>

</details>

## 移植性

プラグインは POSIX `sh` です。CI は下の各行ですべてのスイートを実行します。

| シェル | 状態 |
| :--- | :--- |
| `dash`、macOS の `/bin/sh` | 対応 |
| `bash` 3.2 と 5.x、標準の `zsh` と Homebrew の `zsh` | 対応 |

| システム | 状態 |
| :--- | :--- |
| macOS | Apple Silicon 上の Tahoe。標準のツール、Homebrew の GNU ツール、Homebrew の uutils |
| Linux | x86_64 と arm64 上の Ubuntu 26.04。GNU coreutils、uutils、BusyBox |

## 開発

| コマンド | 実行内容 |
| :--- | :--- |
| `make fmt` | すべてのスクリプトに shfmt `-i 2` |
| `make lint` | shfmt、ShellCheck、mandoc、yamllint、actionlint、ruff、ruby、jq、gawk、vhs を検出ゼロで |
| `make test` | 標準の `sh` で bats スイート |
| `make test-all` | インストール済みのすべてのシェルでスイート。macOS では bash と zsh の両ビルド |
| `make test-linux` | Ubuntu コンテナでスイート |
| `make coverage` | この Mac と Ubuntu コンテナで bashcov を実行し、統合して 100 パーセントを要求 |
| `make screens` | 上の画面を macOS で VHS を使い、tmux の中で実際のプラグインから録画 |
| `make install` | コマンド、man ページ、補完を `PREFIX` の下に |

macOS では、`brew bundle` がこれらのターゲットが呼ぶツールをすべて [`Brewfile`](Brewfile) からインストールします。

コミットは Conventional Commits 形式で、`main` に直接プッシュします。`main` で `ci` が成功すると、`release.yml` が semantic-release を実行します。前回のタグ以降の `feat` または `fix` ごとにリリースを公開し、バージョン定数を更新し、ノートを [`CHANGELOG.md`](CHANGELOG.md) に追加します。

## ライセンス

[MIT](LICENSE)、copyright Gustavo Franco。

<!-- family:begin -->

## tmux-revamped ファミリー

このプラグインは tmux-revamped ファミリーの一員です。すべてのメンバーが [`FAMILY.md`](FAMILY.md) の同じ規約と同じ共有ライブラリを持ちます。メンバーは一緒にインストールする前提で作られており、ほかのメンバーが使うキーや tmux オプションを使うメンバーはありません。

あるメンバーで見つかった不具合は、修正完了とする前に全メンバーで同じ不具合を探します。

| メンバー | 機能 |
| --- | --- |
| [`tmux-autoreload-revamped`](https://github.com/tmux-revamped/tmux-autoreload-revamped) | tmuxの設定を編集して保存するだけで、キーもコマンドも使わずに自動で再読み込みされます |
| [`tmux-battery-revamped`](https://github.com/tmux-revamped/tmux-battery-revamped) | tmuxのステータスバーに電池の状態を表示し、ステータスの描画を一切止めません |
| [`tmux-bluetooth-revamped`](https://github.com/tmux-revamped/tmux-bluetooth-revamped) | 接続中のすべてのBluetooth機器とその電池残量をtmuxのステータスバーに表示し、描画を止めません |
| [`tmux-cpu-revamped`](https://github.com/tmux-revamped/tmux-cpu-revamped) | CPUの負荷、温度、周波数をtmuxのステータスバーに表示し、描画を一切止めません |
| [`tmux-disk-revamped`](https://github.com/tmux-revamped/tmux-disk-revamped) | tmuxのステータスバーにディスク使用量を表示し、ステータスの描画を一切止めません |
| [`tmux-extract-revamped`](https://github.com/tmux-revamped/tmux-extract-revamped) | 画面上の URL、パス、ハッシュなどのトークンを fzf で選び、カーソル位置に入力します。純粋なシェルだけで動きます |
| [`tmux-fzf-revamped`](https://github.com/tmux-revamped/tmux-fzf-revamped) | ポップアップ内の fzf ピッカーから、tmux のセッション、ウィンドウ、ペインの切り替え、終了、名前変更、作成を行います |
| [`tmux-git-revamped`](https://github.com/tmux-revamped/tmux-git-revamped) | アクティブなペインのgitブランチ、変更、プロバイダーの件数を、描画を止めずにtmuxのステータスバーに表示します |
| [`tmux-gpu-revamped`](https://github.com/tmux-revamped/tmux-gpu-revamped) | NVIDIA、AMD、Intel、Apple の GPU の負荷、温度、クロック、電力、メモリを tmux のステータスバーに表示します |
| [`tmux-kube-revamped`](https://github.com/tmux-revamped/tmux-kube-revamped) | 現在の Kubernetes コンテキストと名前空間を、kubectl を使わずに kubeconfig から解析して tmux のステータスバーに表示します |
| [`tmux-launcher-revamped`](https://github.com/tmux-revamped/tmux-launcher-revamped) | 任意の TUI アプリを、現在のペインのディレクトリでポップアップまたはウィンドウとして起動します。アプリごとにキーを設定できます |
| [`tmux-logging-revamped`](https://github.com/tmux-revamped/tmux-logging-revamped) | 任意のペインをファイルに保存します。ライブのログ記録、スクロールバック全体、1 回限りのスクリーンショットに対応します |
| [`tmux-music-revamped`](https://github.com/tmux-revamped/tmux-music-revamped) | 再生中の曲をステータスバーに表示し、ステータスの描画を止めません |
| [`tmux-network-revamped`](https://github.com/tmux-revamped/tmux-network-revamped) | ネットワークのスループットをステータスバーに表示し、描画を止めません |
| [`tmux-pain-control-revamped`](https://github.com/tmux-revamped/tmux-pain-control-revamped) | tmux のペインとウィンドウの操作キー。tmux のバージョンに対応し、vim と共存でき、どの prefix キーも無効にできます |
| [`tmux-persist-revamped`](https://github.com/tmux-revamped/tmux-persist-revamped) | **このプラグイン**、tmuxのすべてのセッション、ウィンドウ、ペインを保存し、タイマーで自動保存して、再起動後にすべて復元します |
| [`tmux-plugin-template`](https://github.com/tmux-revamped/tmux-plugin-template) | tmux-revampedプラグインの出発点です。共有ライブラリ、batsハーネス、CIを含みます |
| [`tmux-pomodoro-revamped`](https://github.com/tmux-revamped/tmux-pomodoro-revamped) | すべての状態をtmuxオプションに保持し、一時ファイルを使わない、tmuxステータスバーのポモドーロタイマーです |
| [`tmux-ram-revamped`](https://github.com/tmux-revamped/tmux-ram-revamped) | RAM、スワップ、メモリプレッシャーをtmuxのステータスバーに表示します。計測はバックグラウンドで行うため描画を待たせません |
| [`tmux-reorder-revamped`](https://github.com/tmux-revamped/tmux-reorder-revamped) | tmuxのステータスバー上でウィンドウのタブをマウスでドラッグして、そのウィンドウを移動します |
| [`tmux-scroll-revamped`](https://github.com/tmux-revamped/tmux-scroll-revamped) | 自分でスクロールできるアプリにはマウスホイールを渡し、それ以外ではtmuxのコピーモードに入ります |
| [`tmux-sensible-revamped`](https://github.com/tmux-revamped/tmux-sensible-revamped) | tmuxのバージョンと端末に合わせて適用され、ユーザーが設定したオプションには触れない、妥当な初期設定です |
| [`tmux-tiling-revamped`](https://github.com/tmux-revamped/tmux-tiling-revamped) | tmuxのタイル型ウィンドウ管理です。BSPのdwindleとspiralを含む8つのレイアウトと、レイアウトの取り消しがあります |
| [`tmux-time-revamped`](https://github.com/tmux-revamped/tmux-time-revamped) | ステータスバーにローカル時計と世界時計を時間帯ごとの色で表示し、カウントダウンと夏時間の警告も出します |
| [`tmux-weather-revamped`](https://github.com/tmux-revamped/tmux-weather-revamped) | wttr.inの天気をバックグラウンドで取得し、ステータスバーを待たせずに表示します |

<!-- family:end -->
