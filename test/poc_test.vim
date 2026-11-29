" Regression driver — run: vim -Nu NONE -N -n --not-a-term -S poc_test.vim
set nocompatible
set hidden
set noswapfile
set viminfo=
set rtp+=~/.vim/plugged/nerdtree
set rtp+=/home/jinguandu/codespace/nerdtree-buffer
runtime plugin/NERD_tree.vim

let s:results = []
func! Check(name, cond) abort
  call add(s:results, (a:cond ? 'PASS ' : 'FAIL ') . a:name)
endfunc

try
  " --- setup buffers: a.txt modified, b.txt clean ---
  edit a.txt
  call setline(1, 'dirty')
  let s:bufa = bufnr('%')
  edit b.txt
  let s:bufb = bufnr('%')

  NERDTree
  call Check('nerdtree opened', g:NERDTree.IsOpen())

  " --- 1. buffer section rendered ---
  let s:hline = search('^>----------Buffers----------', 'wn')
  call Check('buffer section header present', s:hline > 0)
  let s:aline = search('^\s*\[' . s:bufa . '\] a.txt \[+\]', 'wn')
  call Check('buffer a listed with [+] flag', s:aline > 0)
  let s:bline = search('^\s*\[' . s:bufb . '\] b.txt', 'wn')
  call Check('buffer b listed', s:bline > 0)
  call Check('section above root line', s:hline < b:NERDTree.ui.getRootLineNum())

  " --- 2. vim9 callback via default-style 'o' on a buffer line ---
  call cursor(s:bline, 1)
  call nerdtree#ui_glue#invokeKeyMap('o')
  call Check('o opens buffer b in prev window', bufnr('%') == s:bufb && &filetype !=# 'nerdtree')

  " --- 3. 'd' deletes buffer and auto-refreshes section ---
  execute 'buffer' s:bufa
  write
  call NERDTreeFocus()
  let s:aline = search('^\s*\[' . s:bufa . '\] a.txt', 'wn')
  call cursor(s:aline, 1)
  call nerdtree#ui_glue#invokeKeyMap('d')
  sleep 50m
  call Check('bdelete removed buffer a', !buflisted(s:bufa))
  call Check('section auto-refreshed after delete', search('^\s*\[' . s:bufa . '\] a.txt', 'wn') == 0)

  " --- 4. BufAdd auto-refresh ---
  badd c.txt
  sleep 50m
  call Check('section auto-refreshed after badd', search('^\s*\[\d\+\] c.txt', 'wn') > 0)

  " --- 5. BufWritePost clears [+] flag ---
  execute 'buffer' s:bufb
  call setline(1, 'changed again')
  write
  sleep 50m
  call NERDTreeFocus()
  call Check('[+] cleared after write', search('^\s*\[' . s:bufb . '\] b.txt \[+\]', 'wn') == 0)

  " --- 6. default FileNode 'o' still works on real tree nodes ---
  call cursor(b:NERDTree.ui.getRootLineNum(), 1)
  let s:fline = search('b\.txt', 'Wn')
  call Check('real file node found below root', s:fline > b:NERDTree.ui.getRootLineNum())
  call cursor(s:fline, 1)
  call nerdtree#ui_glue#invokeKeyMap('o')
  call Check('default o still opens file node', bufnr('%') == s:bufb && &filetype !=# 'nerdtree')

  " --- 7. 'i' split open from buffer line ---
  call NERDTreeFocus()
  let s:bline = search('^\s*\[' . s:bufb . '\] b.txt', 'wn')
  call cursor(s:bline, 1)
  let s:nwin = winnr('$')
  call nerdtree#ui_glue#invokeKeyMap('i')
  call Check('i opens split', winnr('$') == s:nwin + 1)
  call Check('i moves cursor into new split', &filetype !=# 'nerdtree' && bufnr('%') == s:bufb)
catch
  call add(s:results, 'ERROR ' . v:exception . ' @ ' . v:throwpoint)
endtry

call writefile(s:results, '/home/jinguandu/codespace/nerdtree-buffer/test/result_poc.txt')
qa!