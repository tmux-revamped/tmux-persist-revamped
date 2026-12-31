#!/bin/sh
set -eu

: "${SCREENS_REPO:?}"
demo=/Users/Shared/demo
rm -rf "${demo}"
mkdir -p "${demo}/home/.local/state/tmux/persist/servers/revamped-screens" "${demo}/bin" "${demo}/work/api" "${demo}/work/web" "${demo}/work/notes"
tmux_path=$(command -v tmux)
ln -s "${tmux_path}" "${demo}/bin/tmux"
for agent_tool in launchctl systemctl; do
  printf '#!/bin/sh\nexit 0\n' >"${demo}/bin/${agent_tool}"
  chmod +x "${demo}/bin/${agent_tool}"
done
tab=$(printf '\t')
{
  printf 'window%sapi%s0%seditor%s1%s%s0\n' "${tab}" "${tab}" "${tab}" "${tab}" "${tab}" "${tab}"
  printf 'window%sapi%s1%slogs%s0%s%s0\n' "${tab}" "${tab}" "${tab}" "${tab}" "${tab}" "${tab}"
  printf 'window%sweb%s0%sserver%s1%s%s0\n' "${tab}" "${tab}" "${tab}" "${tab}" "${tab}" "${tab}"
  printf 'window%snotes%s0%sdraft%s1%s%s0\n' "${tab}" "${tab}" "${tab}" "${tab}" "${tab}" "${tab}"
  printf 'pane%sapi%s0%s0%s1%s%s/work/api%ssh%s%s\n' "${tab}" "${tab}" "${tab}" "${tab}" "${tab}" "${demo}" "${tab}" "${tab}" "${tab}"
  printf 'pane%sapi%s1%s0%s1%s%s/work/api%ssh%s%s\n' "${tab}" "${tab}" "${tab}" "${tab}" "${tab}" "${demo}" "${tab}" "${tab}" "${tab}"
  printf 'pane%sweb%s0%s0%s1%s%s/work/web%ssh%s%s\n' "${tab}" "${tab}" "${tab}" "${tab}" "${tab}" "${demo}" "${tab}" "${tab}" "${tab}"
  printf 'pane%snotes%s0%s0%s1%s%s/work/notes%ssh%s%s\n' "${tab}" "${tab}" "${tab}" "${tab}" "${tab}" "${demo}" "${tab}" "${tab}" "${tab}"
  printf 'header%s1%s%s/home%s1700000000\n' "${tab}" "${tab}" "${demo}" "${tab}"
} >"${demo}/home/.local/state/tmux/persist/servers/revamped-screens/last.txt"
mkdir -p "${demo}/home/.local/share/tmux/resurrect"
{
  printf 'pane%sscratch%s1%s1%s:*%s0%sshell%s:%s/work/notes%s1%ssh%s:\n' "${tab}" "${tab}" "${tab}" "${tab}" "${tab}" "${tab}" "${tab}" "${demo}" "${tab}" "${tab}" "${tab}"
  printf 'window%sscratch%s1%s:shell%s1%s:*%sb25d,80x24,0,0,0%s:\n' "${tab}" "${tab}" "${tab}" "${tab}" "${tab}" "${tab}" "${tab}"
  printf 'state%sscratch%s\n' "${tab}" "${tab}"
} >"${demo}/home/.local/share/tmux/resurrect/last"
