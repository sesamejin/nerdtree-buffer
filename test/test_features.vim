" Feature test driver — run: cd test/data && vim -Nu NONE -N -n --not-a-term -S ../test_features.vim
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
func! TreeLine(pat) abort
  let lines = getbufline(bufnr('%'), 1, '$')
  for i in range(len(lines))
    if lines[i] =~# a:pat
      return i + 1
    endif
  endfor
  return 0
endfunc
func! FocusTree() abort
  call NERDTreeFocus()
endfunc
func! ToFileWin() abort
  for w in range(1, winnr('$'))
    if getwinvar(w, '&filetype') !=# 'nerdtree'
      execute w . 'wincmd w'
      return
    endif
  endfor
endfunc
func! FindBufLine(nr) abort
  return TreeLine('^\s*\[' . a:nr . '\] ')
endfunc
func! OnFindBufLine(nr) abort
  call NERDTreeFocus()
  let ln = FindBufLine(a:nr)
  if ln > 0
    call cursor(ln, 1)
  endif
  return ln
endfunc

try
  " --- setup ---
  edit a.txt
  call setline(1, 'dirty')
  let s:bufa = bufnr('%')
  edit b.txt
  let s:bufb = bufnr('%')
  NERDTree
  call Check('setup: nerdtree open', g:NERDTree.IsOpen())
  call Check('setup: keymaps registered', !empty(g:NERDTreeKeyMap.FindFor('go', 'all')) && !empty(g:NERDTreeKeyMap.FindFor('gi', 'all')) && !empty(g:NERDTreeKeyMap.FindFor('gs', 'all')) && !empty(g:NERDTreeKeyMap.FindFor('T', 'all')) && !empty(g:NERDTreeKeyMap.FindFor('m', 'all')))
  call Check('layout: section above updir', TreeLine('^>----------Buffers') > 0 && TreeLine('^>----------Buffers') < TreeLine('^\.\. (up a dir)'))
  call Check('layout: updir above root', TreeLine('^\.\. (up a dir)') < TreeLine('^\(/\|<\)'))

  " --- flags: [+] [%] [#] ---
  call FocusTree()
  call Check('flag [+] on modified a', TreeLine('^\s*\[' . s:bufa . '\] a.txt \[+\]') > 0)
  call Check('flag [%] on current b', TreeLine('^\s*\[' . s:bufb . '\] b.txt \[%\]') > 0)
  call Check('flag [#] on alternate (tree window alt = b)', TreeLine('^\s*\[' . s:bufb . '\] b.txt \[%\] \[#\]') > 0)
  call ToFileWin()
  execute 'buffer' s:bufa
  setlocal readonly
  NERDTreeBufferRefresh
  call FocusTree()
  call Check('flag [=] on readonly a', TreeLine('^\s*\[' . s:bufa . '\] a.txt .* \[=\]') > 0)
  call ToFileWin()
  execute 'buffer' s:bufa
  setlocal noreadonly
  execute 'buffer' s:bufb
catch
  call add(s:results, 'ERROR flags: ' . v:exception . ' @ ' . v:throwpoint)
endtry

try
  " --- ignore buftypes (quickfix/help) + unlisted option ---
  let g:NERDTreeBufferShowUnlisted = 1
  copen
  help
  sleep 50m
  call FocusTree()
  call Check('ignore: quickfix not listed', TreeLine('\[Quickfix') == 0)
  call Check('ignore: help not listed', TreeLine('^\s*\[\d\+\] help.txt') == 0)
  helpclose
  cclose
  call ToFileWin()
  edit u.txt
  setlocal nobuflisted
  let s:bufu = bufnr('%')
  NERDTreeBufferRefresh
  call FocusTree()
  call Check('showUnlisted=1 shows unlisted', FindBufLine(s:bufu) > 0)
  let g:NERDTreeBufferShowUnlisted = 0
  NERDTreeBufferRefresh
  call FocusTree()
  call Check('showUnlisted=0 hides unlisted', FindBufLine(s:bufu) == 0)
  call ToFileWin()
  execute 'buffer' s:bufb
  execute 'bwipeout' s:bufu
  sleep 50m
catch
  call add(s:results, 'ERROR ignore: ' . v:exception . ' @ ' . v:throwpoint)
endtry

try
  " --- name style + sort ---
  execute 'badd /tmp/ntbuf_z_' . getpid() . '.txt'
  let s:bufz = bufnr('/tmp/ntbuf_z_' . getpid() . '.txt')
  execute 'badd /tmp/ntbuf_a_' . getpid() . '.txt'
  let s:bufa2 = bufnr('/tmp/ntbuf_a_' . getpid() . '.txt')
  let g:NERDTreeBufferNameStyle = 'full'
  NERDTreeBufferRefresh
  call FocusTree()
  call Check('nameStyle=full shows full name', TreeLine('^\s*\[' . s:bufz . '\] /tmp/ntbuf_z_') > 0)
  let g:NERDTreeBufferSort = 'name'
  NERDTreeBufferRefresh
  call FocusTree()
  call Check('sort=name orders a before z', FindBufLine(s:bufa2) < FindBufLine(s:bufz))
  let g:NERDTreeBufferSort = 'bufnr'
  let g:NERDTreeBufferNameStyle = 'tail'
  NERDTreeBufferRefresh
  call FocusTree()
  call Check('sort=bufnr orders z before a', FindBufLine(s:bufz) < FindBufLine(s:bufa2))
  execute 'bwipeout' s:bufz
  execute 'bwipeout' s:bufa2
  sleep 50m
catch
  call add(s:results, 'ERROR name/sort: ' . v:exception . ' @ ' . v:throwpoint)
endtry

try
  " --- group by window ---
  badd c.txt
  let s:bufc = bufnr('c.txt')
  call FocusTree()
  wincmd p
  split a.txt
  let g:NERDTreeBufferGroupByWindow = 1
  NERDTreeBufferRefresh
  sleep 50m
  call FocusTree()
  let s:g2 = TreeLine('^  --- window 2 ---$')
  let s:g3 = TreeLine('^  --- window 3 ---$')
  let s:gn = TreeLine('^  --- no window ---$')
  call Check('group: window headers present', s:g2 > 0 && s:g3 > 0)
  call Check('group: window 2 shows a.txt', s:g2 > 0 && getline(s:g2 + 1) =~# '\] a.txt')
  call Check('group: window 3 shows b.txt', s:g3 > 0 && getline(s:g3 + 1) =~# '\] b.txt')
  call Check('group: no-window group has c.txt', s:gn > 0 && getline(s:gn + 1) =~# '\] c.txt')
  let g:NERDTreeBufferGroupByWindow = 0
  NERDTreeBufferRefresh
  call FocusTree()
  wincmd p
  close
  call FocusTree()
  call Check('group: off removes headers', TreeLine('^  --- ') == 0)
catch
  call add(s:results, 'ERROR group: ' . v:exception . ' @ ' . v:throwpoint)
endtry

try
  " --- scope=tab + multi-tab refresh ---
  tabnew
  edit d.txt
  let s:bufd = bufnr('%')
  NERDTree
  NERDTreeBufferScope tab
  sleep 50m
  call FocusTree()
  call Check('scope=tab: tab2 lists its d.txt', FindBufLine(s:bufd) > 0)
  call Check('scope=tab: tab2 hides unshown c.txt', FindBufLine(s:bufc) == 0)
  tabnext 1
  call FocusTree()
  call Check('scope=tab: tab1 hides tab2-only d.txt', FindBufLine(s:bufd) == 0)
  NERDTreeBufferScope all
  badd e.txt
  let s:bufe = bufnr('e.txt')
  sleep 50m
  call FocusTree()
  call Check('multitab: tab1 refreshed after badd', FindBufLine(s:bufe) > 0)
  tabnext 2
  let s:wbefore = win_getid()
  call FocusTree()
  call Check('multitab: tab2 tree refreshed after badd', FindBufLine(s:bufe) > 0)
  call Check('multitab: refresh keeps current window', win_getid() == s:wbefore)
  tabclose
  tabnext 1
  execute 'bwipeout' s:bufd
  sleep 50m
catch
  call add(s:results, 'ERROR scope/multitab: ' . v:exception . ' @ ' . v:throwpoint)
endtry

try
  " --- open keys: go / gi / gs / t / T / <CR> / mouse ---
  call OnFindBufLine(s:bufc)
  let s:nwin = winnr('$')
  call nerdtree#ui_glue#invokeKeyMap('go')
  call Check('go: stays in tree', &filetype ==# 'nerdtree' && winnr('$') == s:nwin)
  wincmd p
  call Check('go: opened c in prev window', bufnr('%') == s:bufc)
  wincmd p

  call OnFindBufLine(s:bufc)
  call nerdtree#ui_glue#invokeKeyMap('gi')
  call Check('gi: split created, cursor in tree', winnr('$') == s:nwin + 1 && &filetype ==# 'nerdtree')
  wincmd p
  call Check('gi: split shows c', bufnr('%') == s:bufc)
  close

  call OnFindBufLine(s:bufc)
  call nerdtree#ui_glue#invokeKeyMap('gs')
  call Check('gs: vsplit created, cursor in tree', winnr('$') == s:nwin + 1 && &filetype ==# 'nerdtree')
  wincmd p
  call Check('gs: vsplit shows c', bufnr('%') == s:bufc)
  close

  call OnFindBufLine(s:bufc)
  let s:tab = tabpagenr()
  call nerdtree#ui_glue#invokeKeyMap('t')
  call Check('t: new tab focused with c', tabpagenr() == s:tab + 1 && bufnr('%') == s:bufc)
  tabclose

  call OnFindBufLine(s:bufc)
  let s:tab = tabpagenr()
  call nerdtree#ui_glue#invokeKeyMap('T')
  call Check('T: focus stays in original tab', tabpagenr() == s:tab && tabpagenr('$') == s:tab + 1)
  tabnext
  call Check('T: background tab shows c', bufnr('%') == s:bufc)
  tabclose
  tabnext 1

  call OnFindBufLine(s:bufc)
  call nerdtree#ui_glue#invokeKeyMap('<CR>')
  call Check('<CR> opens c in prev window', bufnr('%') == s:bufc && &filetype !=# 'nerdtree')

  call OnFindBufLine(s:bufc)
  call nerdtree#ui_glue#invokeKeyMap('<2-LeftMouse>')
  call Check('<2-LeftMouse> opens c', bufnr('%') == s:bufc && &filetype !=# 'nerdtree')

  let g:NERDTreeMouseMode = 3
  call OnFindBufLine(s:bufc)
  call nerdtree#ui_glue#invokeKeyMap('<LeftRelease>')
  call Check('<LeftRelease> mode3 opens c', bufnr('%') == s:bufc && &filetype !=# 'nerdtree')
  let g:NERDTreeMouseMode = 1
  call OnFindBufLine(s:bufc)
  call nerdtree#ui_glue#invokeKeyMap('<LeftRelease>')
  call Check('<LeftRelease> mode1 no-op on buffer line', &filetype ==# 'nerdtree')
  let g:NERDTreeMouseMode = 3
  call FocusTree()
  call cursor(b:NERDTree.ui.getRootLineNum(), 1)
  let s:fline = search('b\.txt', 'Wn')
  call cursor(s:fline, 1)
  call nerdtree#ui_glue#invokeKeyMap('<LeftRelease>')
  call Check('<LeftRelease> mode3 file node uses original handler', bufnr('%') == s:bufb && &filetype !=# 'nerdtree')
  let g:NERDTreeMouseMode = 1

  let g:NERDTreeQuitOnOpen = 1
  call OnFindBufLine(s:bufc)
  call nerdtree#ui_glue#invokeKeyMap('o')
  call Check('QuitOnOpen closes tree on open', !g:NERDTree.IsOpen() && bufnr('%') == s:bufc)
  let g:NERDTreeQuitOnOpen = 0
  NERDTree
catch
  call add(s:results, 'ERROR openkeys: ' . v:exception . ' @ ' . v:throwpoint)
endtry

try
  " --- updir fallback + help-line no-op ---
  call FocusTree()
  let s:upline = TreeLine('^\.\. (up a dir)$')
  let s:rootbefore = b:NERDTree.root.path.str({'format': 'Edit'})
  call cursor(s:upline, 1)
  call nerdtree#ui_glue#invokeKeyMap('o')
  call Check('o on updir line goes up', b:NERDTree.root.path.str({'format': 'Edit'}) !=# s:rootbefore)
  call nerdtree#ui_glue#chRootCwd()
  call Check('updir restored via chRootCwd', b:NERDTree.root.path.str({'format': 'Edit'}) ==# s:rootbefore)
  call cursor(1, 1)
  let s:nwin = winnr('$')
  call nerdtree#ui_glue#invokeKeyMap('go')
  call nerdtree#ui_glue#invokeKeyMap('o')
  call Check('help line no-op for go/o', &filetype ==# 'nerdtree' && winnr('$') == s:nwin && line('.') == 1)
catch
  call add(s:results, 'ERROR updir: ' . v:exception . ' @ ' . v:throwpoint)
endtry

try
  " --- cursor anchoring on in-place refresh ---
  call OnFindBufLine(s:bufc)
  execute 'bdelete!' s:bufa
  sleep 50m
  call Check('anchor: cursor stays on c after delete above', getline('.') =~# '^\s*\[' . s:bufc . '\] c.txt')
  call FocusTree()
  call cursor(b:NERDTree.ui.getRootLineNum(), 1)
  badd f.txt
  sleep 50m
  call Check('anchor: tree cursor follows root shift', getline('.') =~# '^\(/\|<\)')
  call Check('layout: updir survives in-place refresh', TreeLine('^\.\. (up a dir)') > TreeLine('^>----------Buffers') && TreeLine('^\.\. (up a dir)') < TreeLine('^\(/\|<\)'))
catch
  call add(s:results, 'ERROR anchor: ' . v:exception . ' @ ' . v:throwpoint)
endtry

try
  " --- buffer ops: d / D / rename / gb ---
  call ToFileWin()
  edit victim.txt
  call setline(1, 'x')
  let s:bufv = bufnr('%')
  let g:NERDTreeBufferDeleteConfirm = 0
  sleep 50m
  call OnFindBufLine(s:bufv)
  call nerdtree#ui_glue#invokeKeyMap('d')
  sleep 50m
  call Check('d with confirm=0 force-deletes modified', !buflisted(s:bufv))
  let g:NERDTreeBufferDeleteConfirm = 1

  badd wipe.txt
  let s:bufw = bufnr('wipe.txt')
  sleep 50m
  call OnFindBufLine(s:bufw)
  call nerdtree#ui_glue#invokeKeyMap('D')
  sleep 50m
  call Check('D wipes out buffer', !bufexists(s:bufw))

  badd clean.txt
  let s:bufcl = bufnr('clean.txt')
  sleep 50m
  call OnFindBufLine(s:bufcl)
  call nerdtree#ui_glue#invokeKeyMap('d')
  sleep 50m
  call Check('d deletes clean buffer', !buflisted(s:bufcl))

  badd ren_orig.txt
  let s:bufr = bufnr('ren_orig.txt')
  sleep 50m
  call OnFindBufLine(s:bufr)
  call feedkeys("\<C-U>ren_new.txt\<CR>", 't')
  call nerdtree#ui_glue#invokeKeyMap('r')
  call Check('rename changes buffer name', bufname(s:bufr) ==# 'ren_new.txt')
  sleep 50m
  call FocusTree()
  call Check('rename refreshed section', TreeLine('^\s*\[' . s:bufr . '\] ren_new.txt') > 0)

  badd ren2.txt
  let s:bufr2 = bufnr('ren2.txt')
  sleep 50m
  call OnFindBufLine(s:bufr2)
  let s:wbefore_e95 = winnr('$')
  call feedkeys("\<C-U>ren_new.txt\<CR>", 't')
  call nerdtree#ui_glue#invokeKeyMap('r')
  call Check('rename E95 caught, name unchanged', bufname(s:bufr2) ==# 'ren2.txt')
  call Check('rename E95 leaves tree intact', &filetype ==# 'nerdtree' && winnr('$') == s:wbefore_e95)
  execute 'bwipeout' s:bufr
  execute 'bwipeout' s:bufr2
  sleep 50m

  call FocusTree()
  call cursor(b:NERDTree.ui.getRootLineNum(), 1)
  call nerdtree#ui_glue#invokeKeyMap('gb')
  call Check('gb on tree line keeps core jumpToBookmarks', b:NERDTree.ui.getShowBookmarks() == 1 && g:NERDTreeBufferShowSection == 1)
  call OnFindBufLine(s:bufc)
  call nerdtree#ui_glue#invokeKeyMap('gb')
  sleep 50m
  call Check('gb hides section', TreeLine('^>----------Buffers----------') == 0)
  call nerdtree#ui_glue#invokeKeyMap('gb')
  sleep 50m
  call Check('gb shows section again', TreeLine('^>----------Buffers----------') > 0)
  NERDTreeBufferToggle
  sleep 50m
  call Check('command toggle hides', TreeLine('^>----------Buffers----------') == 0)
  NERDTreeBufferToggle
  sleep 50m
  call Check('command toggle shows', TreeLine('^>----------Buffers----------') > 0)
catch
  call add(s:results, 'ERROR bufops: ' . v:exception . ' @ ' . v:throwpoint)
endtry

try
  " --- menu integration ---
  let s:submenu = {}
  for s:it in g:NERDTreeMenuItem.All()
    if s:it.text ==# '(b)uffer operations'
      let s:submenu = s:it
    endif
  endfor
  call Check('menu: submenu registered with children', !empty(s:submenu) && len(s:submenu.children) == 7)
  call OnFindBufLine(s:bufc)
  call Check('menu: active on buffer line', call(s:submenu.enabled, [], s:submenu) == 1)
  call cursor(1, 1)
  call Check('menu: inactive on help line', call(s:submenu.enabled, [], s:submenu) == 0)
  call FocusTree()
  call cursor(b:NERDTree.ui.getRootLineNum(), 1)
  let s:fline = search('b\.txt', 'Wn')
  call cursor(s:fline, 1)
  call Check('menu: active on file node with buffer', call(s:submenu.enabled, [], s:submenu) == 1)
  let s:enabled = g:NERDTreeMenuItem.AllEnabled()
  call Check('menu: submenu in default menu on file node', index(s:enabled, s:submenu) >= 0)

  call OnFindBufLine(s:bufc)
  call feedkeys('o', 't')
  call nerdtree#ui_glue#invokeKeyMap('m')
  call Check('menu-driven open on buffer line', bufnr('%') == s:bufc && &filetype !=# 'nerdtree')

  badd menudel.txt
  let s:bufmd = bufnr('menudel.txt')
  sleep 50m
  call OnFindBufLine(s:bufmd)
  call feedkeys('d', 't')
  call nerdtree#ui_glue#invokeKeyMap('m')
  sleep 50m
  call Check('menu-driven delete on buffer line', !buflisted(s:bufmd))

  call FocusTree()
  call cursor(b:NERDTree.ui.getRootLineNum(), 1)
  let s:fline = search('b\.txt', 'Wn')
  call cursor(s:fline, 1)
  call feedkeys('bo', 't')
  call nerdtree#ui_glue#invokeKeyMap('m')
  call Check('menu-driven open via submenu on file node', bufnr('%') == s:bufb && &filetype !=# 'nerdtree')
catch
  call add(s:results, 'ERROR menu: ' . v:exception . ' @ ' . v:throwpoint)
endtry

try
  " --- scope command cycling + refresh command ---
  NERDTreeBufferScope all
  NERDTreeBufferScope
  call Check('scope command cycles to tab', g:NERDTreeBufferScope ==# 'tab')
  NERDTreeBufferScope
  call Check('scope command cycles back to all', g:NERDTreeBufferScope ==# 'all')
  NERDTreeBufferScope bogus
  call Check('scope command rejects invalid arg', g:NERDTreeBufferScope ==# 'all')
  NERDTreeBufferRefresh
  call FocusTree()
  call Check('refresh command keeps section', TreeLine('^>----------Buffers----------') > 0)
catch
  call add(s:results, 'ERROR commands: ' . v:exception . ' @ ' . v:throwpoint)
endtry

try
  " W10 is warned once per buffer, so scan the whole message history
  redir => s:msgs
  silent messages
  redir END
  call Check('no W10 readonly warning on in-place refresh', s:msgs !~# 'W10')
catch
  call add(s:results, 'ERROR W10: ' . v:exception . ' @ ' . v:throwpoint)
endtry

call writefile(s:results, '/home/jinguandu/codespace/nerdtree-buffer/test/result_features.txt')
call writefile(['dirty'], 'a.txt')
call writefile(['changed again'], 'b.txt')
qa!