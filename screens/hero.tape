Source common.tape
Output hero.gif
Hide
Type "tmux -L revamped-screens attach -t demo"
Enter
Sleep 1.5s
Show
Sleep 800ms
Hide
Type "tmux list-sessions -F '#S: #{session_windows} windows'"
Enter
Sleep 600ms
Show
Sleep 1s
Screenshot before.png
Sleep 1s
Hide
Ctrl+]
Sleep 300ms
Type@5ms "prefix C-r"
Enter
Show
Ctrl+B
Ctrl+R
Sleep 3s
Hide
Type "clear"
Enter
Type "tmux list-sessions -F '#S: #{session_windows} windows'"
Enter
Sleep 600ms
Show
Sleep 2s
Screenshot restored.png
Sleep 1s
Hide
Ctrl+]
Sleep 300ms
Type@5ms "prefix C-s"
Enter
Show
Ctrl+B
Ctrl+S
Sleep 2s
Hide
Type "clear"
Enter
Sleep 300ms
Show
Type "persist-revamped preview"
Sleep 400ms
Enter
Sleep 2s
Screenshot saved.png
Sleep 1s
Hide
Ctrl+]
Sleep 300ms
Type@5ms "prefix P"
Enter
Show
Ctrl+B
Type@1ms "P"
Sleep 2s
Screenshot picker.png
Sleep 1s
Escape
Sleep 1500ms
Hide
Type "clear"
Enter
Type "persist-revamped"
Enter
Show
Sleep 2s
Screenshot menu.png
Sleep 1s
Hide
Ctrl+]
Sleep 300ms
Type@5ms "Down, Down, Down, Enter"
Enter
Show
Down
Down
Down
Enter
Sleep 8s
Screenshot doctor.png
Sleep 2s
