<h1 align="center">tmux-persist-revamped</h1>

<div align="center">

<strong>保存 tmux 的所有会话、窗口和窗格，按定时器自动保存，并在重启后全部恢复。</strong>

[English](README.md) &nbsp;|&nbsp; [日本語](README.ja.md) &nbsp;|&nbsp; 简体中文 &nbsp;|&nbsp; [繁體中文（香港）](README.zh-HK.md)

[![ci](https://img.shields.io/github/actions/workflow/status/tmux-revamped/tmux-persist-revamped/ci.yml?branch=main&style=flat-square&label=ci)](https://github.com/tmux-revamped/tmux-persist-revamped/actions/workflows/ci.yml)
[![release](https://img.shields.io/github/v/release/tmux-revamped/tmux-persist-revamped?style=flat-square&label=release)](https://github.com/tmux-revamped/tmux-persist-revamped/releases/latest)
[![openssf scorecard](https://img.shields.io/ossf-scorecard/github.com/tmux-revamped/tmux-persist-revamped?style=flat-square&label=openssf%20scorecard)](https://scorecard.dev/viewer/?uri=github.com/tmux-revamped/tmux-persist-revamped)
[![license](https://img.shields.io/github/license/tmux-revamped/tmux-persist-revamped?style=flat-square&label=license)](LICENSE)

<p align="center">
  <a href="#快速开始"><strong>快速开始</strong></a> &nbsp;|&nbsp;
  <a href="#用法">用法</a> &nbsp;|&nbsp;
  <a href="#how-it-works">工作原理</a> &nbsp;|&nbsp;
  <a href="#screens">截图</a>
</p>

</div>

<p align="center">
  <img src="screens/hero.gif" alt="persist-revamped 恢复已保存服务器的会话，用 prefix C-s 保存，选择槽位并打开菜单" width="800">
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

**19** 个命令、**29** 项设置、**1** 个定时保存守护进程，支持 macOS 和 Linux，需要 tmux **3.2** 或更高版本。

---

## 快速开始

### 前提条件

| 工具 | 版本 | 用途 |
| :--- | :--- | :--- |
| tmux | 3.2 或更高 | 家族的最低版本 |
| gum | 可选 | `persist-revamped` 的菜单、表格和颜色；没有它时所有命令都输出纯文本 |
| fzf | 可选 | 没有 gum 时的槽位选择器 |
| launchctl 或 systemctl | 可选 | macOS 或 Linux 上的登录代理 |
| bash | 可选 | 钩子在安装了 bash 时用 bash 运行，否则用 sh |

它在 Linux 和 macOS 上运行，可使用 BSD、GNU、uutils 或 BusyBox 工具。`persist-revamped doctor` 会列出每个工具，并指出缺少哪一个。

### 安装

使用 [TPM](https://github.com/tmux-plugins/tpm)，把插件加入 `~/.tmux.conf` 并按 `prefix + I`：

```tmux
set -g @plugin 'tmux-revamped/tmux-persist-revamped'
```

手动安装时，克隆仓库，并在 `~/.tmux.conf` 中运行入口脚本：

```bash
git clone https://github.com/tmux-revamped/tmux-persist-revamped ~/.tmux/plugins/tmux-persist-revamped
```

```tmux
run-shell ~/.tmux/plugins/tmux-persist-revamped/persist-revamped.tmux
```

在克隆目录中运行 `make install`，还会把 `persist-revamped` 放到 `~/.local/bin`，手册页和补全放到 `~/.local/share`。

### 验证

```bash
~/.tmux/plugins/tmux-persist-revamped/bin/persist-revamped doctor
```

## 用法

按 `prefix + C-s` 保存，按 `prefix + C-r` 恢复最近一次保存。插件加载时会启动一个守护进程，会话、窗口、窗格、文件夹或程序一有变化就在 10 秒内保存，另外每 15 分钟也保存一次。保存会记录每个会话、窗口和窗格：名称、序号、布局、缩放、活动窗口和窗格、每个窗格的文件夹以及它运行的程序。恢复会重建这棵树，在保存的文件夹中打开每个窗格，程序是查看器或在你的列表中时重新启动它；其他程序的命令行会输入到提示符，由你决定是否运行。

要在服务器启动时恢复，并更频繁地保存：

```tmux
set -g @persist_revamped_restore_on_start 'on'
set -g @persist_revamped_interval '5'
set -g @persist_revamped_processes 'lazygit k9s'
```

每个操作也是一个命令，所以按键、弹出窗口和脚本都走同一份代码。

| 命令 | 作用 |
| :--- | :--- |
| `apply` | 绑定按键，设置事件钩子，并启动定时保存。入口脚本会运行它 |
| `save [slot]` | 立即保存；给出名称时保存到该槽位 |
| `restore [slot]` | 恢复最近一次保存或指定槽位。没有保存时会用 tmux 消息说明 |
| `merge session [slot]` | 仅在没有同名会话时恢复该会话 |
| `slots` | 列出命名槽位 |
| `pick` | 用 gum 或 fzf 选择槽位并恢复 |
| `history [slot]` | 按从新到旧列出最近保存或某个槽位的历史，附带编号、距今时间和数量 |
| `rewind ID [SESSION [NAME]]` | 恢复历史中的保存 `ID`；给出 `SESSION` 时只恢复该会话，给出 `NAME` 时使用该名字 |
| `import [FILE]` | 把 tmux-resurrect 的保存转换为槽位 `resurrect`，用 `restore resurrect` 恢复。`FILE` 默认是 tmux-resurrect 的 `last` |
| `closed` | 按从新到旧列出此服务器中关闭的窗口和窗格，附带距今时间和文件夹 |
| `reopen [N]` | 把关闭的第 `N` 项放回：窗口回到原序号，窗格回到相邻窗格旁，各自在原文件夹中。不给 `N` 时进行选择 |
| `preview [slot]` | 输出文件、模式、来源主目录以及窗口数和窗格数 |
| `verify [slot]` | 检查文件头、记录数和保存的时间 |
| `auto` | 距上次定时保存超过间隔时保存 |
| `event` | 每个防抖周期保存一次，供关闭钩子使用 |
| `daemon` | 在前台运行定时保存 |
| `boot` | 服务器启动后恢复一次 |
| `boot-install` | 写入并加载登录代理 |
| `boot-uninstall` | 卸载并删除登录代理 |
| `boot-sync` | 按 `@persist_revamped_boot` 安装或移除登录代理 |
| `doctor` | 检查这台机器 |
| `version` | 输出版本 |
| `help` | 输出帮助页 |

## 配置

在插件加载之前，在 `~/.tmux.conf` 中设置选项。工具以带连字符的长选项接收每一项，例如 `--scope-socket`，也从环境变量接收，例如 `PERSIST_REVAMPED_SCOPE_SOCKET`。命令行优先于环境变量，环境变量优先于 tmux 选项，tmux 选项优先于默认值。在 tmux 中设为空的选项表示使用默认值。

| 选项 | 默认值 | 含义 |
| :--- | :--- | :--- |
| `@persist_revamped_interval` | `15` | 定时保存的间隔，单位为分钟。`0` 关闭定时保存 |
| `@persist_revamped_watch` | `10` | 检查会话、窗口或窗格的新增、关闭、移动、改名，以及文件夹或程序变化的间隔，单位为秒。发现变化立即保存。`0` 关闭检查 |
| `@persist_revamped_dir` | 无 | 保存文件夹，默认为 `$XDG_STATE_HOME/tmux/persist`。开头的 `~` 会展开，`$HOME` 和 `$HOSTNAME` 也会 |
| `@persist_revamped_scope_socket` | `on` | 让默认套接字以外的每个服务器使用自己的文件夹 |
| `@persist_revamped_processes` | 无 | 除内置查看器外，用保存的命令行重新启动的程序。每一项都是 shell 通配符 |
| `@persist_revamped_capture_panes` | `off` | `on` 保存每个窗格的可见文本，并在恢复时重新绘制 |
| `@persist_revamped_capture_args` | `off` | `on` 保存每个程序的完整命令行并重放。含有 shell 元字符或引号的命令行只重放程序名 |
| `@persist_revamped_scrollback` | `0` | 窗格保存时保留屏幕上方多少行历史 |
| `@persist_revamped_track` | 全部 | 以空格分隔的 shell 通配符。只保存与其中之一匹配的会话 |
| `@persist_revamped_ignore` | 无 | 以空格分隔的 shell 通配符。与其中之一匹配的会话永不保存 |
| `@persist_revamped_ai_resume` | `on` | `on` 恢复窗格运行过的 AI 编程会话：Claude Code 按会话 ID，Codex 按它打开着的会话文件，OpenCode 按窗格标题显示的会话，Copilot、Crush、Gemini、Qwen、Amp 和 Aider 按最近的会话。找不到对应会话时，Codex 窗格打开 Codex 的会话选择器；OpenCode 窗格找不到会话或查找超过五秒时，打开最近的会话。`capture_args` 为 on 时，用 `--model` 或 `-m` 选定的模型和用 `-p` 选定的 Codex 配置也会带上 |
| `@persist_revamped_redact` | 无 | 不保存窗格文本的额外程序，添加到 `ssh sudo su vault gpg pass op ssh-add openssl` 中 |
| `@persist_revamped_restore_on_start` | `off` | `on` 在服务器启动时恢复最近一次保存 |
| `@persist_revamped_halt_file` | `<save folder>/no-restore` | 此文件存在时，跳过启动时的恢复 |
| `@persist_revamped_boot` | `off` | `on` 安装登录代理，在登录时启动 tmux 服务器 |
| `@persist_revamped_boot_command` | `new-session -d` | 登录代理传给 tmux 的参数 |
| `@persist_revamped_boot_label` | `tmux-persist-revamped` | launchd 标签或 systemd 单元名称 |
| `@persist_revamped_boot_grace` | `60` | 启动时恢复之后，不进行定时保存和事件保存的秒数 |
| `@persist_revamped_backups` | `5` | 每个槽位的历史中保留的最新保存数量，包括当前的一份；另外保留一天内每小时的最后一次保存和一周内每天的最后一次保存。下限为 `1` |
| `@persist_revamped_event_debounce` | `0` | 秒数。大于 `0` 时，关闭会话或窗口最多每个周期保存一次 |
| `@persist_revamped_loss_grace` | `15` | 秒数。只减少窗口或窗格的定时保存和事件保存，要等这种状态持续这么久才写入，所以关机过程不会覆盖完整的保存。`0` 立即保存 |
| `@persist_revamped_stale_secs` | `0` | `verify` 对早于此秒数的保存给出警告。`0` 关闭检查 |
| `@persist_revamped_notify` | `0` | `1` 在保存失败时发送标题为 "Save failed" 并附上原因的桌面通知；之后保存成功不再发送。Linux 上需要 `notify-send`，macOS 上需要 `osascript` |
| `@persist_revamped_vim_sessions` | `off` | `on` 在窗格的文件夹中有 `Session.vim` 时，用 `-S` 重新打开 vim、nvim、vi、gvim 或 mvim |
| `@persist_revamped_rewrite_home` | `off` | `on` 把保存的主目录改写为当前主目录，用于在机器之间移动的保存 |
| `@persist_revamped_save_key` | `C-s` | 用于保存的 prefix 键。`off` 不绑定任何键 |
| `@persist_revamped_restore_key` | `C-r` | 用于恢复的 prefix 键。`off` 不绑定任何键 |
| `@persist_revamped_pick_key` | 无 | 在弹出窗口中打开槽位选择器的 prefix 键 |
| `@persist_revamped_pre_save_hook` | 无 | 每次保存之前运行的 shell 命令 |
| `@persist_revamped_post_save_hook` | 无 | 每次保存成功之后运行的 shell 命令 |
| `@persist_revamped_pre_restore_hook` | 无 | 每次恢复之前运行的 shell 命令 |
| `@persist_revamped_post_restore_hook` | 无 | 每次恢复之后运行的 shell 命令 |

内置查看器是 `vi vim nvim view gvim mvim emacs nano hx less more man tail top htop btop tig lazygit irssi weechat mutt claude codex`。查看器会重新启动，除非保存的命令行带有运行命令或写入文件的选项，例如 `vim -c`、`less -o` 或 `man -P`；这时命令行只输入到提示符，不会运行。运行其他程序的窗格，包括 `ssh`、`mosh` 和 `watch`，会恢复为位于正确文件夹的 shell，并把程序的命令行输入到提示符，按 Enter 即可再次运行。把程序加入 `@persist_revamped_processes` 即可不经确认直接启动。把 `@persist_revamped_enable_logging` 设为 `1` 会把错误写入 `~/.tmux/persist-revamped-logs`。`@revamped_theme` 决定家族中所有工具的外观。

## 快捷键

| 按键 | 作用 | 选项 |
| :--- | :--- | :--- |
| `prefix + C-s` | 保存 | `@persist_revamped_save_key` |
| `prefix + C-r` | 恢复最近一次保存 | `@persist_revamped_restore_key` |
| 未绑定 | 在弹出窗口中选择槽位 | `@persist_revamped_pick_key` |

`C-s` 和 `C-r` 是 tmux-revamped 家族分配给这个插件的按键。它们使用 `C-`，这样保存和恢复无需松开修饰键。已被其他绑定占用的默认按键会保持原样，`persist-revamped doctor` 会指出。设为 `off` 的按键不绑定任何内容。

<a id="how-it-works"></a>

## 工作原理

**保存。** 保存用 `list-windows -a` 和 `list-panes -a` 读取服务器，为每个窗口和窗格向临时文件写一条转义后的记录，再以带时间戳的名称移入 `history/`。槽位 `last.txt` 或 `slots/NAME.txt` 是指向最新文件的链接。被中断的保存不会留下残缺的文件。`capture_panes` 为 `on` 时，每个窗格最近一次的截取保存在槽位旁的 `panes/` 中；自上次保存以来窗口没有任何输出的窗格会直接沿用它，不再重新截取。

**历史。** 与上一次相同的保存会被丢弃。历史保留最新的 `@persist_revamped_backups` 份保存、一天内每小时的最后一份和一周内每天的最后一份，其余删除。`history` 列出它们，`rewind ID` 恢复其中一份，或只恢复其中一个会话，使用原名或另一个名字。没有窗口的保存绝不会替换有窗口的保存，因为服务器在启动时和关闭最后一个会话时没有会话。只减少窗口或窗格的定时保存和事件保存，要等这种状态持续 `@persist_revamped_loss_grace` 秒才写入，因为关机会逐个关闭它们，不会持续那么久；有任何增加的保存会立即写入，`save` 总是写入。同一时间只运行一次保存，由锁文件保护，被终止的保存最多占用它两分钟。在上一次保存之后以已保存会话的名称打开、窗口少于其已保存记录的会话，在定时保存和事件保存中不会替换那些记录：在该会话的窗口数达到保存时的数量之前，这些保存都保留已保存的记录，`restore` 之后即可达到。`save` 按会话当前的样子写入。

**恢复。** 恢复会重建每个会话，并把每个窗口放回保存的序号；该序号已被占用时放到空闲序号。每个窗口和窗格都在保存的文件夹中创建。查看器、你列表中的程序，以及命令行只登录一台主机的 `ssh` 和 `mosh`，在窗格的 shell 启动之后重新启动；其他程序的命令行输入时不按 Enter。布局、活动窗口、活动窗格和缩放最后应用。bash 版本写下的文件可以恢复，文件格式和模式版本没有变化。启动时恢复会关闭 tmux 启动时打开的会话，前提是其名称是数字、不在保存中，并且仍只有一个未动过的窗格，然后把它的客户端移到第一个恢复的会话。

**定时保存。** `apply` 为每个服务器启动一个守护进程。它占用定时器，跳过第一次触发，然后每 `@persist_revamped_watch` 秒把会话、窗口、窗格、文件夹和程序与上一次检查比较，有不同就保存，并每分钟运行一次 `auto`；当另一个进程占用定时器或服务器消失时结束。间隔和监视都为 `0` 时不启动。在有 10 个窗口、19 个窗格的 Mac 上，一次检查约用 34 ms 处理器时间，所以默认的 10 秒约占一个核心的 0.3%。

**多个服务器。** 只有默认套接字保存在保存文件夹的顶层。用 `-L name` 启动的服务器保存在 `servers/name/` 下，用 `-S path` 启动的保存在以该路径命名的文件夹下。

**登录代理。** `@persist_revamped_boot` 为 on 时，插件在 macOS 上把 launchd 代理写入 `~/Library/LaunchAgents/`，在 Linux 上把 systemd 用户单元写入 `~/.config/systemd/user/`。它在登录时启动 tmux 服务器，因此启动时恢复在任何终端打开之前运行。在 macOS 上，代理把 `ProcessType` 设为 `Interactive`：launchd 会限制没有这一项的代理使用 CPU 和磁盘，而在 tmux 中启动的每个程序都会继承这个限制。正在运行的服务器保持启动时的限制，因此改动在 tmux 重启后生效。launchd 和 systemd 启动程序时使用很短的 `PATH`，可能找不到 tmux 和插件调用的工具，因此代理会带上安装时的 `PATH`。每次启动时的同步会保留这个 `PATH`，只要它仍能找到 tmux；要记录新的 `PATH`，请在 shell 中运行 `boot-install`。被替换的文件会保留为 `NAME.bak`。

**停止文件。** 恢复带回了有问题的内容时，创建停止文件并启动一个干净的服务器。在文件被删除之前，启动时恢复保持关闭。会话组不会重建：分组的会话会作为独立会话回来。

<a id="screens"></a>

## 截图

<details>
<summary>在真实的 tmux 中用 <code>make screens</code> 录制的全部画面，每个按键都显示在状态栏上</summary>
<br>

<table>
<tr>
<td width="50%" valign="top"><img src="screens/before.png" alt="persist-revamped: 恢复之前的会话"><br><sub>恢复之前的会话, 来自 <code>hero.tape</code></sub></td>
<td width="50%" valign="top"><img src="screens/restored.png" alt="persist-revamped: prefix C-r 恢复已保存的会话"><br><sub>prefix C-r 恢复已保存的会话, 来自 <code>hero.tape</code></sub></td>
</tr>
<tr>
<td width="50%" valign="top"><img src="screens/saved.png" alt="persist-revamped: prefix C-s 保存，preview 读取保存"><br><sub>prefix C-s 保存，preview 读取保存, 来自 <code>hero.tape</code></sub></td>
<td width="50%" valign="top"><img src="screens/picker.png" alt="persist-revamped: prefix P 打开槽位选择器"><br><sub>prefix P 打开槽位选择器, 来自 <code>hero.tape</code></sub></td>
</tr>
<tr>
<td width="50%" valign="top"><img src="screens/menu.png" alt="persist-revamped: 菜单"><br><sub>菜单, 来自 <code>hero.tape</code></sub></td>
<td width="50%" valign="top"><img src="screens/doctor.png" alt="persist-revamped: doctor 检查每个工具和设置"><br><sub>doctor 检查每个工具和设置, 来自 <code>hero.tape</code></sub></td>
</tr>
<tr>
<td width="50%" valign="top"><img src="screens/save.png" alt="persist-revamped: save 写入命名槽位"><br><sub>save 写入命名槽位, 来自 <code>features.tape</code></sub></td>
<td width="50%" valign="top"><img src="screens/slots.png" alt="persist-revamped: slots 列出命名槽位"><br><sub>slots 列出命名槽位, 来自 <code>features.tape</code></sub></td>
</tr>
<tr>
<td width="50%" valign="top"><img src="screens/preview.png" alt="persist-revamped: preview 读取槽位"><br><sub>preview 读取槽位, 来自 <code>features.tape</code></sub></td>
<td width="50%" valign="top"><img src="screens/verify.png" alt="persist-revamped: verify 检查槽位"><br><sub>verify 检查槽位, 来自 <code>features.tape</code></sub></td>
</tr>
<tr>
<td width="50%" valign="top"><img src="screens/capture.png" alt="persist-revamped: --capture-panes on 保存每个窗格显示的内容"><br><sub>--capture-panes on 保存每个窗格显示的内容, 来自 <code>features.tape</code></sub></td>
<td width="50%" valign="top"><img src="screens/agent.png" alt="persist-revamped: boot-install 写入登录代理"><br><sub>boot-install 写入登录代理, 来自 <code>features.tape</code></sub></td>
</tr>
<tr>
<td width="50%" valign="top"><img src="screens/agent-removed.png" alt="persist-revamped: boot-uninstall 将其移除"><br><sub>boot-uninstall 将其移除, 来自 <code>features.tape</code></sub></td>
<td width="50%" valign="top"><img src="screens/apply.png" alt="persist-revamped: apply 绑定按键"><br><sub>apply 绑定按键, 来自 <code>features.tape</code></sub></td>
</tr>
<tr>
<td width="50%" valign="top"><img src="screens/plain-menu.png" alt="persist-revamped: 没有 gum 的菜单"><br><sub>没有 gum 的菜单, 来自 <code>stills.tape</code></sub></td>
<td width="50%" valign="top"><img src="screens/plain-doctor.png" alt="persist-revamped: 没有 gum 的 doctor，使用 macOS 自带的工具"><br><sub>没有 gum 的 doctor，使用 macOS 自带的工具, 来自 <code>stills.tape</code></sub></td>
</tr>
<tr>
<td width="50%" valign="top"><img src="screens/version.png" alt="persist-revamped: 版本"><br><sub>版本, 来自 <code>stills.tape</code></sub></td>
<td width="50%" valign="top"><img src="screens/error.png" alt="persist-revamped: 未知命令"><br><sub>未知命令, 来自 <code>stills.tape</code></sub></td>
</tr>
<tr>
<td width="50%" valign="top"><img src="screens/accent.png" alt="persist-revamped: 来自 PERSIST_REVAMPED_ACCENT 的强调色"><br><sub>来自 <code>PERSIST_REVAMPED_ACCENT</code> 的强调色, 来自 <code>stills.tape</code></sub></td>
<td width="50%" valign="top"><img src="screens/themes.png" alt="persist-revamped: 六种主题下的标题"><br><sub>六种主题下的标题, 来自 <code>themes.tape</code></sub></td>
</tr>
<tr>
<td width="50%" valign="top"><img src="screens/help.png" alt="persist-revamped: 帮助页"><br><sub>帮助页, 来自 <code>help.tape</code></sub></td>
<td width="50%" valign="top"></td>
</tr>
</table>

</details>

## 可移植性

插件是 POSIX `sh`。CI 在下面每一行上运行全部测试套件。

| Shell | 状态 |
| :--- | :--- |
| `dash`、macOS 上的 `/bin/sh` | 支持 |
| `bash` 3.2 和 5.x、系统自带的 `zsh` 和 Homebrew 的 `zsh` | 支持 |

| 系统 | 状态 |
| :--- | :--- |
| macOS | Apple Silicon 上的 Tahoe，使用系统自带工具、Homebrew 的 GNU 工具和 Homebrew 的 uutils |
| Linux | x86_64 和 arm64 上的 Ubuntu 26.04，使用 GNU coreutils、uutils 和 BusyBox |

## 开发

| 命令 | 运行内容 |
| :--- | :--- |
| `make fmt` | 对每个脚本运行 shfmt `-i 2` |
| `make lint` | shfmt、ShellCheck、mandoc、yamllint、actionlint、ruff、ruby、jq、gawk 和 vhs，零发现 |
| `make test` | 在系统 `sh` 下运行 bats 测试套件 |
| `make test-all` | 在每个已安装的 shell 下运行套件，macOS 上包含 bash 和 zsh 的两种构建 |
| `make test-linux` | 在 Ubuntu 容器中运行套件 |
| `make coverage` | 在这台 Mac 和 Ubuntu 容器中运行 bashcov，合并后要求达到 100% |
| `make screens` | 在 macOS 上用 VHS 在 tmux 中从真实插件录制上面的画面 |
| `make install` | 把命令、手册页和补全安装到 `PREFIX` 下 |

在 macOS 上，`brew bundle` 会按 [`Brewfile`](Brewfile) 安装这些目标调用的所有工具。

提交遵循约定式提交格式，并直接推送到 `main`。`main` 上的 `ci` 运行成功后，`release.yml` 会运行 semantic-release：自上一个标签以来的每个 `feat` 或 `fix` 都会发布一个版本，更新版本常量，并把说明加入 [`CHANGELOG.md`](CHANGELOG.md)。

## 许可证

[MIT](LICENSE)，copyright Gustavo Franco。

<!-- family:begin -->

## tmux-revamped 插件家族

这个插件是 tmux-revamped 插件家族的一员。每个成员都带有 [`FAMILY.md`](FAMILY.md) 中相同的约定和相同的共享库，并且设计为一起安装：没有成员占用另一个成员占用的按键或 tmux 选项。

在一个成员中发现的缺陷，要在全部成员中排查之后才算修复完成。

| 成员 | 功能 |
| --- | --- |
| [`tmux-autoreload-revamped`](https://github.com/tmux-revamped/tmux-autoreload-revamped) | 编辑并保存 tmux 配置后，它会自动重新加载，无需按键，也无需命令 |
| [`tmux-battery-revamped`](https://github.com/tmux-revamped/tmux-battery-revamped) | 在 tmux 状态栏显示电池状态，从不阻塞状态栏渲染 |
| [`tmux-bluetooth-revamped`](https://github.com/tmux-revamped/tmux-bluetooth-revamped) | 在 tmux 状态栏显示每个已连接的蓝牙设备及其电量，不阻塞渲染 |
| [`tmux-cpu-revamped`](https://github.com/tmux-revamped/tmux-cpu-revamped) | 在 tmux 状态栏显示 CPU 负载、温度和频率，从不阻塞渲染 |
| [`tmux-disk-revamped`](https://github.com/tmux-revamped/tmux-disk-revamped) | 在 tmux 状态栏显示磁盘用量，从不阻塞状态栏渲染 |
| [`tmux-extract-revamped`](https://github.com/tmux-revamped/tmux-extract-revamped) | 用 fzf 从屏幕上挑选 URL、路径、哈希或任意其他词元，并输入到光标处，全部用纯 shell 实现 |
| [`tmux-fzf-revamped`](https://github.com/tmux-revamped/tmux-fzf-revamped) | 在弹出窗口中的 fzf 选择器里切换、关闭、重命名或创建 tmux 会话、窗口和窗格 |
| [`tmux-git-revamped`](https://github.com/tmux-revamped/tmux-git-revamped) | 在 tmux 状态栏中显示活动窗格的 git 分支、改动和托管平台计数，且不阻塞渲染 |
| [`tmux-gpu-revamped`](https://github.com/tmux-revamped/tmux-gpu-revamped) | 在 tmux 状态栏中显示 NVIDIA、AMD、Intel 和 Apple GPU 的负载、温度、频率、功耗和显存 |
| [`tmux-kube-revamped`](https://github.com/tmux-revamped/tmux-kube-revamped) | 在 tmux 状态栏中显示当前的 Kubernetes 上下文和命名空间，不依赖 kubectl，直接解析 kubeconfig |
| [`tmux-launcher-revamped`](https://github.com/tmux-revamped/tmux-launcher-revamped) | 在弹出窗口或新窗口中启动任意 TUI 应用，从当前窗格的目录开始，每个应用可配置一个按键 |
| [`tmux-logging-revamped`](https://github.com/tmux-revamped/tmux-logging-revamped) | 将任意窗格保存到文件：实时日志、完整回滚缓冲区或一次性截图 |
| [`tmux-music-revamped`](https://github.com/tmux-revamped/tmux-music-revamped) | 在 tmux 状态栏显示正在播放的曲目，从不阻塞状态栏渲染 |
| [`tmux-network-revamped`](https://github.com/tmux-revamped/tmux-network-revamped) | 在 tmux 状态栏显示网络吞吐量，从不阻塞渲染 |
| [`tmux-pain-control-revamped`](https://github.com/tmux-revamped/tmux-pain-control-revamped) | tmux 的窗格和窗口管理按键，适配 tmux 版本，兼容 vim，每个 prefix 按键都可禁用 |
| [`tmux-persist-revamped`](https://github.com/tmux-revamped/tmux-persist-revamped) | **本插件**，保存 tmux 的所有会话、窗口和窗格，按定时器自动保存，并在重启后全部恢复 |
| [`tmux-plugin-template`](https://github.com/tmux-revamped/tmux-plugin-template) | tmux-revamped 插件的起点：共享库、bats 测试框架和 CI |
| [`tmux-pomodoro-revamped`](https://github.com/tmux-revamped/tmux-pomodoro-revamped) | tmux 状态栏中的番茄钟计时器，所有状态都保存在 tmux 选项中，不使用临时文件 |
| [`tmux-ram-revamped`](https://github.com/tmux-revamped/tmux-ram-revamped) | 在 tmux 状态栏显示内存、交换空间和内存压力，在后台采样，渲染从不等待 |
| [`tmux-reorder-revamped`](https://github.com/tmux-revamped/tmux-reorder-revamped) | 用鼠标在 tmux 状态栏上拖动窗口标签来移动该窗口 |
| [`tmux-scroll-revamped`](https://github.com/tmux-revamped/tmux-scroll-revamped) | 将鼠标滚轮交给能自行滚动的应用，其他情况下进入 tmux 复制模式 |
| [`tmux-sensible-revamped`](https://github.com/tmux-revamped/tmux-sensible-revamped) | 按 tmux 版本和终端区分的合理默认设置，不改动你自己设置的选项 |
| [`tmux-tiling-revamped`](https://github.com/tmux-revamped/tmux-tiling-revamped) | tmux 的平铺窗口管理：八种布局，包括 BSP dwindle 和 spiral，并支持撤销布局 |
| [`tmux-time-revamped`](https://github.com/tmux-revamped/tmux-time-revamped) | 状态栏中的本地时钟和世界时钟，按一天中的时段着色，并提供倒计时和夏令时提醒 |
| [`tmux-weather-revamped`](https://github.com/tmux-revamped/tmux-weather-revamped) | 在后台从 wttr.in 获取天气并显示在状态栏，状态栏无需等待 |

<!-- family:end -->
