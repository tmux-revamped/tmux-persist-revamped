Source common.tape
Output scratch.gif
Hide
Type "tmux -L revamped-screens attach -t demo"
Enter
Sleep 1.5s
Type "clear"
Enter
Sleep 300ms
Type "persist-revamped save >/dev/null && tmux new-window -d -t demo -n scratch -c /Users/Shared/demo/work/notes && clear"
Enter
Sleep 12s
Show
Sleep 800ms
Type "persist-revamped history"
Sleep 400ms
Enter
Sleep 2s
Screenshot history.png
Sleep 1s
Hide
Type "tmux kill-window -t demo:scratch && persist-revamped save >/dev/null && clear"
Enter
Sleep 2s
Show
Sleep 800ms
Type "persist-revamped closed"
Sleep 400ms
Enter
Sleep 2s
Screenshot closed.png
Sleep 1s
Hide
Type "clear"
Enter
Sleep 300ms
Show
Type "persist-revamped reopen 1"
Sleep 400ms
Enter
Sleep 3s
Screenshot reopen.png
Sleep 1s
Hide
Type "id=$(persist-revamped history | awk 'NR == 2 { print $1 }') && clear"
Enter
Sleep 1s
Show
Sleep 800ms
Type 'persist-revamped rewind "${id}" demo before'
Sleep 400ms
Enter
Sleep 3s
Screenshot rewind.png
Sleep 1s
Hide
Type "clear"
Enter
Sleep 300ms
Show
Type "persist-revamped import"
Sleep 400ms
Enter
Sleep 2s
Screenshot import.png
Sleep 1s
