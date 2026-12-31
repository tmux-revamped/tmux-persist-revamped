<h1 align="center">tmux-persist-revamped</h1>

<div align="center">

<strong>儲存 tmux 的所有工作階段、視窗及窗格，按計時器自動儲存，並在重新開機後全部還原。</strong>

[English](README.md) &nbsp;|&nbsp; [日本語](README.ja.md) &nbsp;|&nbsp; [简体中文](README.zh-Hans.md) &nbsp;|&nbsp; 繁體中文（香港）

[![ci](https://img.shields.io/github/actions/workflow/status/tmux-revamped/tmux-persist-revamped/ci.yml?branch=main&style=flat-square&label=ci)](https://github.com/tmux-revamped/tmux-persist-revamped/actions/workflows/ci.yml)
[![release](https://img.shields.io/github/v/release/tmux-revamped/tmux-persist-revamped?style=flat-square&label=release)](https://github.com/tmux-revamped/tmux-persist-revamped/releases/latest)
[![openssf scorecard](https://img.shields.io/ossf-scorecard/github.com/tmux-revamped/tmux-persist-revamped?style=flat-square&label=openssf%20scorecard)](https://scorecard.dev/viewer/?uri=github.com/tmux-revamped/tmux-persist-revamped)
[![license](https://img.shields.io/github/license/tmux-revamped/tmux-persist-revamped?style=flat-square&label=license)](LICENSE)

<p align="center">
  <a href="#快速開始"><strong>快速開始</strong></a> &nbsp;|&nbsp;
  <a href="#用法">用法</a> &nbsp;|&nbsp;
  <a href="#how-it-works">運作原理</a> &nbsp;|&nbsp;
  <a href="#screens">截圖</a>
</p>

</div>

<p align="center">
  <img src="screens/hero.gif" alt="persist-revamped 還原已儲存伺服器的工作階段，用 prefix C-s 儲存，選擇槽位並開啟選單" width="800">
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

**19** 個指令、**29** 項設定、**1** 個計時儲存的常駐程式，支援 macOS 和 Linux，需要 tmux **3.2** 或更新版本。

---

## 快速開始

### 前置條件

| 工具 | 版本 | 用途 |
| :--- | :--- | :--- |
| tmux | 3.2 或更新 | 家族的最低版本 |
| gum | 選用 | `persist-revamped` 的選單、表格和顏色；沒有它時所有指令都輸出純文字 |
| fzf | 選用 | 沒有 gum 時的槽位選擇器 |
| launchctl 或 systemctl | 選用 | macOS 或 Linux 上的登入代理程式 |
| bash | 選用 | 掛鉤在已安裝 bash 時用 bash 執行，否則用 sh |

它在 Linux 和 macOS 上執行，可使用 BSD、GNU、uutils 或 BusyBox 工具。`persist-revamped doctor` 會列出每個工具，並指出欠缺哪一個。

### 安裝

使用 [TPM](https://github.com/tmux-plugins/tpm)，把插件加入 `~/.tmux.conf` 並按 `prefix + I`：

```tmux
set -g @plugin 'tmux-revamped/tmux-persist-revamped'
```

手動安裝時，複製儲存庫，並在 `~/.tmux.conf` 中執行入口指令碼：

```bash
git clone https://github.com/tmux-revamped/tmux-persist-revamped ~/.tmux/plugins/tmux-persist-revamped
```

```tmux
run-shell ~/.tmux/plugins/tmux-persist-revamped/persist-revamped.tmux
```

在複製的目錄中執行 `make install`，還會把 `persist-revamped` 放到 `~/.local/bin`，說明頁和自動完成放到 `~/.local/share`。

### 驗證

```bash
~/.tmux/plugins/tmux-persist-revamped/bin/persist-revamped doctor
```

## 用法

按 `prefix + C-s` 儲存，按 `prefix + C-r` 還原最近一次儲存。插件載入時會啟動一個常駐程式，工作階段、視窗、窗格、資料夾或程式一有變化就在 10 秒內儲存，另外每 15 分鐘也儲存一次。儲存會記錄每個工作階段、視窗和窗格：名稱、編號、版面配置、縮放、使用中的視窗和窗格、每個窗格的資料夾以及它執行的程式。還原會重建這棵樹，在儲存的資料夾中開啟每個窗格，程式是檢視器或在你的清單中時重新啟動它；其他程式的指令行會輸入到提示符，由你決定是否執行。

要在伺服器啟動時還原，並更頻密地儲存：

```tmux
set -g @persist_revamped_restore_on_start 'on'
set -g @persist_revamped_interval '5'
set -g @persist_revamped_processes 'lazygit k9s'
```

每個操作也是一個指令，所以按鍵、彈出視窗和指令碼都走同一份程式碼。

| 指令 | 作用 |
| :--- | :--- |
| `apply` | 綁定按鍵，設定事件掛鉤，並啟動計時儲存。入口指令碼會執行它 |
| `save [slot]` | 即時儲存；給出名稱時儲存到該槽位 |
| `restore [slot]` | 還原最近一次儲存或指定槽位。沒有儲存時會用 tmux 訊息說明 |
| `merge session [slot]` | 只在沒有同名工作階段時還原該工作階段 |
| `slots` | 列出命名槽位 |
| `pick` | 用 gum 或 fzf 選擇槽位並還原 |
| `history [slot]` | 按從新到舊列出最近儲存或某個槽位的歷史，附帶編號、距今時間和數量 |
| `rewind ID [SESSION [NAME]]` | 還原歷史中的儲存 `ID`；提供 `SESSION` 時只還原該工作階段，提供 `NAME` 時使用該名稱 |
| `import [FILE]` | 把 tmux-resurrect 的儲存轉換為槽位 `resurrect`，用 `restore resurrect` 還原。`FILE` 預設是 tmux-resurrect 的 `last` |
| `closed` | 按從新到舊列出此伺服器中關閉的視窗和窗格，附帶距今時間和資料夾 |
| `reopen [N]` | 把關閉的第 `N` 項放回：視窗回到原編號，窗格回到相鄰窗格旁，各自在原資料夾中。不提供 `N` 時進行選擇 |
| `preview [slot]` | 輸出檔案、結構版本、來源主目錄以及視窗數和窗格數 |
| `verify [slot]` | 檢查檔頭、記錄數和儲存的時間 |
| `auto` | 距上次計時儲存超過間隔時儲存 |
| `event` | 每個防抖週期儲存一次，供關閉掛鉤使用 |
| `daemon` | 在前景執行計時儲存 |
| `boot` | 伺服器啟動後還原一次 |
| `boot-install` | 寫入並載入登入代理程式 |
| `boot-uninstall` | 卸載並刪除登入代理程式 |
| `boot-sync` | 按 `@persist_revamped_boot` 安裝或移除登入代理程式 |
| `doctor` | 檢查這部電腦 |
| `version` | 輸出版本 |
| `help` | 輸出說明頁 |

## 設定

在插件載入之前，在 `~/.tmux.conf` 中設定選項。工具以帶連字號的長選項接收每一項，例如 `--scope-socket`，也從環境變數接收，例如 `PERSIST_REVAMPED_SCOPE_SOCKET`。指令列優先於環境變數，環境變數優先於 tmux 選項，tmux 選項優先於預設值。在 tmux 中設為空的選項表示使用預設值。

| 選項 | 預設值 | 含義 |
| :--- | :--- | :--- |
| `@persist_revamped_interval` | `15` | 計時儲存的間隔，單位為分鐘。`0` 關閉計時儲存 |
| `@persist_revamped_watch` | `10` | 檢查工作階段、視窗或窗格的新增、關閉、移動、改名，以及資料夾或程式變化的間隔，單位為秒。發現變化即時儲存。`0` 關閉檢查 |
| `@persist_revamped_dir` | 無 | 儲存資料夾，預設為 `$XDG_STATE_HOME/tmux/persist`。開頭的 `~` 會展開，`$HOME` 和 `$HOSTNAME` 也會 |
| `@persist_revamped_scope_socket` | `on` | 讓預設通訊端以外的每個伺服器使用自己的資料夾 |
| `@persist_revamped_processes` | 無 | 除內建檢視器外，用儲存的指令行重新啟動的程式。每一項都是 shell 萬用字元 |
| `@persist_revamped_capture_panes` | `off` | `on` 儲存每個窗格的可見文字，並在還原時重新繪製 |
| `@persist_revamped_capture_args` | `off` | `on` 儲存每個程式的完整指令列並重播。含有 shell 特殊字元或引號的指令列只重播程式名稱 |
| `@persist_revamped_scrollback` | `0` | 窗格儲存時保留畫面上方多少行歷史 |
| `@persist_revamped_track` | 全部 | 以空格分隔的 shell 萬用字元。只儲存與其中之一相符的工作階段 |
| `@persist_revamped_ignore` | 無 | 以空格分隔的 shell 萬用字元。與其中之一相符的工作階段永不儲存 |
| `@persist_revamped_ai_resume` | `on` | `on` 還原窗格執行過的 AI 編程工作階段：Claude Code 按工作階段 ID，Codex 按它開啟中的工作階段檔案，OpenCode 按窗格標題顯示的工作階段，Copilot、Crush、Gemini、Qwen、Amp 和 Aider 按最近的工作階段。找不到對應工作階段時，Codex 窗格開啟 Codex 的工作階段選擇器；OpenCode 窗格找不到工作階段或查找超過五秒時，開啟最近的工作階段。`capture_args` 為 on 時，以 `--model` 或 `-m` 選定的模型和以 `-p` 選定的 Codex 設定檔亦會一併帶上 |
| `@persist_revamped_redact` | 無 | 不儲存窗格文字的額外程式，加入 `ssh sudo su vault gpg pass op ssh-add openssl` 中 |
| `@persist_revamped_restore_on_start` | `off` | `on` 在伺服器啟動時還原最近一次儲存 |
| `@persist_revamped_halt_file` | `<save folder>/no-restore` | 此檔案存在時，略過啟動時的還原 |
| `@persist_revamped_boot` | `off` | `on` 安裝登入代理程式，在登入時啟動 tmux 伺服器 |
| `@persist_revamped_boot_command` | `new-session -d` | 登入代理程式傳給 tmux 的參數 |
| `@persist_revamped_boot_label` | `tmux-persist-revamped` | launchd 標籤或 systemd 單元名稱 |
| `@persist_revamped_boot_grace` | `60` | 啟動時還原之後，不進行計時儲存和事件儲存的秒數 |
| `@persist_revamped_backups` | `5` | 每個槽位的歷史中保留的最新儲存數量，包括目前的一份；另外保留一天內每小時的最後一次儲存和一週內每天的最後一次儲存。下限為 `1` |
| `@persist_revamped_event_debounce` | `0` | 秒數。大於 `0` 時，關閉工作階段或視窗最多每個週期儲存一次 |
| `@persist_revamped_loss_grace` | `15` | 秒數。只減少視窗或窗格的定時儲存和事件儲存，要等這種狀態持續這麼久才寫入，所以關機過程不會覆蓋完整的儲存。`0` 即時儲存 |
| `@persist_revamped_stale_secs` | `0` | `verify` 對早於此秒數的儲存發出警告。`0` 關閉檢查 |
| `@persist_revamped_notify` | `0` | `1` 在儲存失敗時發送標題為 "Save failed" 並附上原因的桌面通知；之後儲存成功不再發送。Linux 上需要 `notify-send`，macOS 上需要 `osascript` |
| `@persist_revamped_vim_sessions` | `off` | `on` 在窗格的資料夾中有 `Session.vim` 時，用 `-S` 重新開啟 vim、nvim、vi、gvim 或 mvim |
| `@persist_revamped_rewrite_home` | `off` | `on` 把儲存的主目錄改寫為目前的主目錄，用於在電腦之間移動的儲存 |
| `@persist_revamped_save_key` | `C-s` | 用於儲存的 prefix 鍵。`off` 不綁定任何鍵 |
| `@persist_revamped_restore_key` | `C-r` | 用於還原的 prefix 鍵。`off` 不綁定任何鍵 |
| `@persist_revamped_pick_key` | 無 | 在彈出視窗中開啟槽位選擇器的 prefix 鍵 |
| `@persist_revamped_pre_save_hook` | 無 | 每次儲存之前執行的 shell 指令 |
| `@persist_revamped_post_save_hook` | 無 | 每次儲存成功之後執行的 shell 指令 |
| `@persist_revamped_pre_restore_hook` | 無 | 每次還原之前執行的 shell 指令 |
| `@persist_revamped_post_restore_hook` | 無 | 每次還原之後執行的 shell 指令 |

內建檢視器是 `vi vim nvim view gvim mvim emacs nano hx less more man tail top htop btop tig lazygit irssi weechat mutt claude codex`。檢視器會重新啟動，除非儲存的指令行帶有執行指令或寫入檔案的選項，例如 `vim -c`、`less -o` 或 `man -P`；這時指令行只輸入到提示符，不會執行。執行其他程式的窗格，包括 `ssh`、`mosh` 和 `watch`，會還原為位於正確資料夾的 shell，並把程式的指令行輸入到提示符，按 Enter 即可再次執行。把程式加入 `@persist_revamped_processes` 即可不經確認直接啟動。把 `@persist_revamped_enable_logging` 設為 `1` 會把錯誤寫入 `~/.tmux/persist-revamped-logs`。`@revamped_theme` 決定家族中所有工具的外觀。

## 快速鍵

| 按鍵 | 作用 | 選項 |
| :--- | :--- | :--- |
| `prefix + C-s` | 儲存 | `@persist_revamped_save_key` |
| `prefix + C-r` | 還原最近一次儲存 | `@persist_revamped_restore_key` |
| 未綁定 | 在彈出視窗中選擇槽位 | `@persist_revamped_pick_key` |

`C-s` 和 `C-r` 是 tmux-revamped 家族分配給這個插件的按鍵。它們使用 `C-`，這樣儲存和還原無需放開修飾鍵。已被其他綁定佔用的預設按鍵會保持原樣，`persist-revamped doctor` 會指出。設為 `off` 的按鍵不綁定任何內容。

<a id="how-it-works"></a>

## 運作原理

**儲存。** 儲存用 `list-windows -a` 和 `list-panes -a` 讀取伺服器，為每個視窗和窗格向暫存檔寫一條跳脫後的記錄，再以帶時間戳記的名稱移入 `history/`。槽位 `last.txt` 或 `slots/NAME.txt` 是指向最新檔案的連結。被中斷的儲存不會留下殘缺的檔案。`capture_panes` 為 `on` 時，每個窗格最近一次的擷取保存在槽位旁的 `panes/` 中；自上次儲存以來視窗沒有任何輸出的窗格會直接沿用它，不再重新擷取。

**歷史。** 與上一次相同的儲存會被捨棄。歷史保留最新的 `@persist_revamped_backups` 份儲存、一天內每小時的最後一份和一週內每天的最後一份，其餘刪除。`history` 列出它們，`rewind ID` 還原其中一份，或只還原其中一個工作階段，使用原名或另一個名稱。沒有視窗的儲存絕不會取代有視窗的儲存，因為伺服器在啟動時和關閉最後一個工作階段時沒有工作階段。只減少視窗或窗格的定時儲存和事件儲存，要等這種狀態持續 `@persist_revamped_loss_grace` 秒才寫入，因為關機會逐個關閉它們，不會持續那麼久；有任何增加的儲存會即時寫入，`save` 總是寫入。同一時間只執行一次儲存，由鎖檔保護，被終止的儲存最多佔用它兩分鐘。在上一次儲存之後以已儲存工作階段的名稱開啟、視窗少於其已儲存記錄的工作階段，在計時儲存和事件儲存中不會取代那些記錄：在該工作階段的視窗數目達到儲存時的數量之前，這些儲存都保留已儲存的記錄，`restore` 之後即可達到。`save` 按工作階段目前的樣子寫入。

**還原。** 還原會重建每個工作階段，並把每個視窗放回儲存的編號；該編號已被佔用時放到空閒編號。每個視窗和窗格都在儲存的資料夾中建立。檢視器、你清單中的程式，以及指令行只登入一部主機的 `ssh` 和 `mosh`，在窗格的 shell 啟動之後重新啟動；其他程式的指令行輸入時不按 Enter。版面配置、使用中的視窗、使用中的窗格和縮放最後套用。bash 版本寫下的檔案可以還原，檔案格式和結構版本沒有變化。啟動時還原會關閉 tmux 啟動時開啟的工作階段，前提是其名稱是數字、不在儲存中，而且仍只有一個未動過的窗格，然後把它的用戶端移到第一個還原的工作階段。

**計時儲存。** `apply` 為每個伺服器啟動一個常駐程式。它佔用計時器，略過第一次觸發，然後每 `@persist_revamped_watch` 秒把工作階段、視窗、窗格、資料夾和程式與上一次檢查比較，有不同就儲存，並每分鐘執行一次 `auto`；當另一個行程佔用計時器或伺服器消失時結束。間隔和監察都為 `0` 時不啟動。在有 10 個視窗、19 個窗格的 Mac 上，一次檢查約用 34 ms 處理器時間，所以預設的 10 秒約佔一個核心的 0.3%。

**多個伺服器。** 只有預設通訊端儲存在儲存資料夾的頂層。用 `-L name` 啟動的伺服器儲存在 `servers/name/` 下，用 `-S path` 啟動的儲存在以該路徑命名的資料夾下。

**登入代理程式。** `@persist_revamped_boot` 為 on 時，插件在 macOS 上把 launchd 代理程式寫入 `~/Library/LaunchAgents/`，在 Linux 上把 systemd 使用者單元寫入 `~/.config/systemd/user/`。它在登入時啟動 tmux 伺服器，因此啟動時還原在任何終端機開啟之前執行。在 macOS 上，代理程式把 `ProcessType` 設為 `Interactive`：launchd 會限制沒有這一項的代理程式使用 CPU 和磁碟，而在 tmux 中啟動的每個程式都會繼承這個限制。正在運行的伺服器保持啟動時的限制，因此改動在 tmux 重新啟動後生效。launchd 和 systemd 啟動程式時使用很短的 `PATH`，可能找不到 tmux 和插件呼叫的工具，因此代理程式會帶上安裝時的 `PATH`。每次啟動時的同步會保留這個 `PATH`，只要它仍能找到 tmux；要記錄新的 `PATH`，請在 shell 中執行 `boot-install`。被取代的檔案會保留為 `NAME.bak`。

**停止檔案。** 還原帶回了有問題的內容時，建立停止檔案並啟動一個乾淨的伺服器。在檔案被刪除之前，啟動時還原保持關閉。工作階段群組不會重建：分組的工作階段會作為獨立的工作階段回來。

<a id="screens"></a>

## 截圖

<details>
<summary>在真實的 tmux 中用 <code>make screens</code> 錄製的全部畫面，每個按鍵都顯示在狀態列上</summary>
<br>

<table>
<tr>
<td width="50%" valign="top"><img src="screens/before.png" alt="persist-revamped: 還原之前的工作階段"><br><sub>還原之前的工作階段, 來自 <code>hero.tape</code></sub></td>
<td width="50%" valign="top"><img src="screens/restored.png" alt="persist-revamped: prefix C-r 還原已儲存的工作階段"><br><sub>prefix C-r 還原已儲存的工作階段, 來自 <code>hero.tape</code></sub></td>
</tr>
<tr>
<td width="50%" valign="top"><img src="screens/saved.png" alt="persist-revamped: prefix C-s 儲存，preview 讀取儲存"><br><sub>prefix C-s 儲存，preview 讀取儲存, 來自 <code>hero.tape</code></sub></td>
<td width="50%" valign="top"><img src="screens/picker.png" alt="persist-revamped: prefix P 開啟槽位選擇器"><br><sub>prefix P 開啟槽位選擇器, 來自 <code>hero.tape</code></sub></td>
</tr>
<tr>
<td width="50%" valign="top"><img src="screens/menu.png" alt="persist-revamped: 選單"><br><sub>選單, 來自 <code>hero.tape</code></sub></td>
<td width="50%" valign="top"><img src="screens/doctor.png" alt="persist-revamped: doctor 檢查每個工具和設定"><br><sub>doctor 檢查每個工具和設定, 來自 <code>hero.tape</code></sub></td>
</tr>
<tr>
<td width="50%" valign="top"><img src="screens/save.png" alt="persist-revamped: save 寫入命名槽位"><br><sub>save 寫入命名槽位, 來自 <code>features.tape</code></sub></td>
<td width="50%" valign="top"><img src="screens/slots.png" alt="persist-revamped: slots 列出命名槽位"><br><sub>slots 列出命名槽位, 來自 <code>features.tape</code></sub></td>
</tr>
<tr>
<td width="50%" valign="top"><img src="screens/preview.png" alt="persist-revamped: preview 讀取槽位"><br><sub>preview 讀取槽位, 來自 <code>features.tape</code></sub></td>
<td width="50%" valign="top"><img src="screens/verify.png" alt="persist-revamped: verify 檢查槽位"><br><sub>verify 檢查槽位, 來自 <code>features.tape</code></sub></td>
</tr>
<tr>
<td width="50%" valign="top"><img src="screens/capture.png" alt="persist-revamped: --capture-panes on 儲存每個窗格顯示的內容"><br><sub>--capture-panes on 儲存每個窗格顯示的內容, 來自 <code>features.tape</code></sub></td>
<td width="50%" valign="top"><img src="screens/agent.png" alt="persist-revamped: boot-install 寫入登入代理程式"><br><sub>boot-install 寫入登入代理程式, 來自 <code>features.tape</code></sub></td>
</tr>
<tr>
<td width="50%" valign="top"><img src="screens/agent-removed.png" alt="persist-revamped: boot-uninstall 將其移除"><br><sub>boot-uninstall 將其移除, 來自 <code>features.tape</code></sub></td>
<td width="50%" valign="top"><img src="screens/apply.png" alt="persist-revamped: apply 綁定按鍵"><br><sub>apply 綁定按鍵, 來自 <code>features.tape</code></sub></td>
</tr>
<tr>
<td width="50%" valign="top"><img src="screens/plain-menu.png" alt="persist-revamped: 沒有 gum 的選單"><br><sub>沒有 gum 的選單, 來自 <code>stills.tape</code></sub></td>
<td width="50%" valign="top"><img src="screens/plain-doctor.png" alt="persist-revamped: 沒有 gum 的 doctor，使用 macOS 內建的工具"><br><sub>沒有 gum 的 doctor，使用 macOS 內建的工具, 來自 <code>stills.tape</code></sub></td>
</tr>
<tr>
<td width="50%" valign="top"><img src="screens/version.png" alt="persist-revamped: 版本"><br><sub>版本, 來自 <code>stills.tape</code></sub></td>
<td width="50%" valign="top"><img src="screens/error.png" alt="persist-revamped: 未知指令"><br><sub>未知指令, 來自 <code>stills.tape</code></sub></td>
</tr>
<tr>
<td width="50%" valign="top"><img src="screens/accent.png" alt="persist-revamped: 來自 PERSIST_REVAMPED_ACCENT 的強調色"><br><sub>來自 <code>PERSIST_REVAMPED_ACCENT</code> 的強調色, 來自 <code>stills.tape</code></sub></td>
<td width="50%" valign="top"><img src="screens/themes.png" alt="persist-revamped: 六種主題下的標題"><br><sub>六種主題下的標題, 來自 <code>themes.tape</code></sub></td>
</tr>
<tr>
<td width="50%" valign="top"><img src="screens/help.png" alt="persist-revamped: 說明頁"><br><sub>說明頁, 來自 <code>help.tape</code></sub></td>
<td width="50%" valign="top"></td>
</tr>
</table>

</details>

## 可攜性

插件是 POSIX `sh`。CI 在下面每一行上執行全部測試套件。

| Shell | 狀態 |
| :--- | :--- |
| `dash`、macOS 上的 `/bin/sh` | 支援 |
| `bash` 3.2 和 5.x、系統內建的 `zsh` 和 Homebrew 的 `zsh` | 支援 |

| 系統 | 狀態 |
| :--- | :--- |
| macOS | Apple Silicon 上的 Tahoe，使用系統內建工具、Homebrew 的 GNU 工具和 Homebrew 的 uutils |
| Linux | x86_64 和 arm64 上的 Ubuntu 26.04，使用 GNU coreutils、uutils 和 BusyBox |

## 開發

| 指令 | 執行內容 |
| :--- | :--- |
| `make fmt` | 對每個指令碼執行 shfmt `-i 2` |
| `make lint` | shfmt、ShellCheck、mandoc、yamllint、actionlint、ruff、ruby、jq、gawk 和 vhs，零發現 |
| `make test` | 在系統 `sh` 下執行 bats 測試套件 |
| `make test-all` | 在每個已安裝的 shell 下執行套件，macOS 上包含 bash 和 zsh 的兩種建置 |
| `make test-linux` | 在 Ubuntu 容器中執行套件 |
| `make coverage` | 在這部 Mac 和 Ubuntu 容器中執行 bashcov，合併後要求達到 100% |
| `make screens` | 在 macOS 上用 VHS 在 tmux 中從真實插件錄製上面的畫面 |
| `make install` | 把指令、說明頁和自動完成安裝到 `PREFIX` 下 |

在 macOS 上，`brew bundle` 會按 [`Brewfile`](Brewfile) 安裝這些目標呼叫的所有工具。

提交遵循約定式提交格式，並直接推送到 `main`。`main` 上的 `ci` 執行成功後，`release.yml` 會執行 semantic-release：自上一個標籤以來的每個 `feat` 或 `fix` 都會發佈一個版本，更新版本常數，並把說明加入 [`CHANGELOG.md`](CHANGELOG.md)。

## 授權

[MIT](LICENSE)，copyright Gustavo Franco。

<!-- family:begin -->

## tmux-revamped 插件家族

這個插件是 tmux-revamped 插件家族的一員。每個成員都帶有 [`FAMILY.md`](FAMILY.md) 中相同的約定和相同的共用程式庫，並且設計為一起安裝：沒有成員佔用另一個成員佔用的按鍵或 tmux 選項。

在一個成員中發現的缺陷，要在全部成員中排查後才算修正完成。

| 成員 | 功能 |
| --- | --- |
| [`tmux-autoreload-revamped`](https://github.com/tmux-revamped/tmux-autoreload-revamped) | 編輯並儲存 tmux 設定後，它會自動重新載入，毋須按鍵，也毋須指令 |
| [`tmux-battery-revamped`](https://github.com/tmux-revamped/tmux-battery-revamped) | 在 tmux 狀態列顯示電池狀態，從不阻塞狀態列繪製 |
| [`tmux-bluetooth-revamped`](https://github.com/tmux-revamped/tmux-bluetooth-revamped) | 在 tmux 狀態列顯示每部已連接的藍牙裝置及其電量，不阻塞繪製 |
| [`tmux-cpu-revamped`](https://github.com/tmux-revamped/tmux-cpu-revamped) | 在 tmux 狀態列顯示 CPU 負載、溫度及頻率，從不阻塞繪製 |
| [`tmux-disk-revamped`](https://github.com/tmux-revamped/tmux-disk-revamped) | 在 tmux 狀態列顯示磁碟用量，從不阻塞狀態列繪製 |
| [`tmux-extract-revamped`](https://github.com/tmux-revamped/tmux-extract-revamped) | 用 fzf 從畫面上揀選 URL、路徑、雜湊值或任何其他字詞，並輸入到游標位置，全部以純 shell 實現 |
| [`tmux-fzf-revamped`](https://github.com/tmux-revamped/tmux-fzf-revamped) | 在彈出視窗的 fzf 選擇器中切換、關閉、重新命名或建立 tmux 工作階段、視窗和窗格 |
| [`tmux-git-revamped`](https://github.com/tmux-revamped/tmux-git-revamped) | 在 tmux 狀態列顯示當前窗格的 git 分支、改動和託管平台數目，而不會阻塞顯示 |
| [`tmux-gpu-revamped`](https://github.com/tmux-revamped/tmux-gpu-revamped) | 在 tmux 狀態列顯示 NVIDIA、AMD、Intel 及 Apple GPU 的負載、溫度、時脈、功耗及記憶體 |
| [`tmux-kube-revamped`](https://github.com/tmux-revamped/tmux-kube-revamped) | 在 tmux 狀態列顯示目前的 Kubernetes 上下文及命名空間，毋須 kubectl，直接解析 kubeconfig |
| [`tmux-launcher-revamped`](https://github.com/tmux-revamped/tmux-launcher-revamped) | 在彈出視窗或新視窗中啟動任何 TUI 應用程式，從目前窗格的目錄開始，每個應用程式可設定一個按鍵 |
| [`tmux-logging-revamped`](https://github.com/tmux-revamped/tmux-logging-revamped) | 將任何窗格儲存到檔案：即時記錄、完整捲動緩衝區或一次性截圖 |
| [`tmux-music-revamped`](https://github.com/tmux-revamped/tmux-music-revamped) | 在 tmux 狀態列顯示正在播放的歌曲，從不阻塞狀態列的繪製 |
| [`tmux-network-revamped`](https://github.com/tmux-revamped/tmux-network-revamped) | 在 tmux 狀態列顯示網絡傳輸量，從不阻塞繪製 |
| [`tmux-pain-control-revamped`](https://github.com/tmux-revamped/tmux-pain-control-revamped) | tmux 的窗格和視窗管理按鍵，配合 tmux 版本，與 vim 相容，每個 prefix 按鍵都可停用 |
| [`tmux-persist-revamped`](https://github.com/tmux-revamped/tmux-persist-revamped) | **本插件**，儲存 tmux 的所有工作階段、視窗及窗格，按計時器自動儲存，並在重新開機後全部還原 |
| [`tmux-plugin-template`](https://github.com/tmux-revamped/tmux-plugin-template) | tmux-revamped 插件的起點：共用程式庫、bats 測試框架和 CI |
| [`tmux-pomodoro-revamped`](https://github.com/tmux-revamped/tmux-pomodoro-revamped) | tmux 狀態列中的番茄鐘計時器，所有狀態都儲存在 tmux 選項中，不使用暫存檔 |
| [`tmux-ram-revamped`](https://github.com/tmux-revamped/tmux-ram-revamped) | 在 tmux 狀態列顯示記憶體、交換空間及記憶體壓力，在背景取樣，繪製從不等待 |
| [`tmux-reorder-revamped`](https://github.com/tmux-revamped/tmux-reorder-revamped) | 用滑鼠在 tmux 狀態列上拖動視窗標籤來移動該視窗 |
| [`tmux-scroll-revamped`](https://github.com/tmux-revamped/tmux-scroll-revamped) | 將滑鼠滾輪交給能自行捲動的應用程式，其他情況下進入 tmux 複製模式 |
| [`tmux-sensible-revamped`](https://github.com/tmux-revamped/tmux-sensible-revamped) | 按 tmux 版本和終端機區分的合理預設設定，不會改動你自己設定的選項 |
| [`tmux-tiling-revamped`](https://github.com/tmux-revamped/tmux-tiling-revamped) | tmux 的平鋪視窗管理：八種版面，包括 BSP dwindle 和 spiral，並支援復原版面 |
| [`tmux-time-revamped`](https://github.com/tmux-revamped/tmux-time-revamped) | 狀態列中的本地時鐘和世界時鐘，按一天中的時段著色，並提供倒數和夏令時間提示 |
| [`tmux-weather-revamped`](https://github.com/tmux-revamped/tmux-weather-revamped) | 在背景從 wttr.in 取得天氣並顯示在狀態列，狀態列毋須等待 |

<!-- family:end -->
