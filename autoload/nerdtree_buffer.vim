vim9script

# nerdtree-buffer: buffer list section inside NERDTree (vim9script body).
# Interop rules (PoC-verified): legacy globals need g: prefix; legacy dict
# methods need call(obj.method, args, obj); the render wrapper must be a
# legacy dict shim because vim9 defs cannot receive implicit self.

const sectionHeader = '>----------Buffers----------'
var refreshPending = false
var origLeftClick = ''
var origJumpBookmarks = ''
var menuSubmenu: dict<any> = {}

# ---------------------------------------------------------------- rendering

def DisplayName(b: dict<any>): string
  if b.name == ''
    return '[No Name]'
  endif
  return get(g:, 'NERDTreeBufferNameStyle', 'tail') ==# 'full' ? b.name : fnamemodify(b.name, ':t')
enddef

def FilterBufs(tabnr: number): list<dict<any>>
  var ignore = get(g:, 'NERDTreeBufferIgnore', ['quickfix', 'help', 'terminal'])
  var showUnlisted = get(g:, 'NERDTreeBufferShowUnlisted', 0)
  var tabOnly = get(g:, 'NERDTreeBufferScope', 'all') ==# 'tab'
  var tabBufs: dict<number> = {}
  if tabOnly
    for w in getwininfo()
      if w.tabnr == tabnr
        tabBufs[w.bufnr] = 1
      endif
    endfor
  endif
  var res: list<dict<any>> = []
  for b in getbufinfo()
    if bufname(b.bufnr) =~# '^NERD_tree_'
      continue
    endif
    if !b.listed && !showUnlisted
      continue
    endif
    if index(ignore, getbufvar(b.bufnr, '&buftype')) >= 0
      continue
    endif
    if tabOnly && !has_key(tabBufs, b.bufnr)
      continue
    endif
    add(res, b)
  endfor
  if get(g:, 'NERDTreeBufferSort', 'bufnr') ==# 'name'
    sort(res, (x, y) => DisplayName(x) ==# DisplayName(y) ? 0 : (DisplayName(x) <? DisplayName(y) ? -1 : 1))
  endif
  return res
enddef

def BufLine(b: dict<any>, prevbuf: number): string
  var flags = ''
  if getbufvar(b.bufnr, '&modified')
    flags ..= ' [+]'
  endif
  if b.bufnr == prevbuf
    flags ..= ' [%]'
  endif
  if b.bufnr == bufnr('#')
    flags ..= ' [#]'
  endif
  if getbufvar(b.bufnr, '&readonly')
    flags ..= ' [=]'
  endif
  return printf('  [%d] %s%s', b.bufnr, DisplayName(b), flags)
enddef

def SectionLines(tabnr: number, prevbuf: number): list<string>
  var lines = [sectionHeader]
  var bufs = FilterBufs(tabnr)
  if !get(g:, 'NERDTreeBufferGroupByWindow', 0)
    for b in bufs
      add(lines, BufLine(b, prevbuf))
    endfor
    return lines
  endif
  var wins = filter(copy(getwininfo()), 'v:val.tabnr == ' .. tabnr .. ' && bufname(v:val.bufnr) !~# "^NERD_tree_"')
  sort(wins, (x, y) => x.winnr - y.winnr)
  var shown: dict<number> = {}
  for w in wins
    for b in bufs
      if b.bufnr == w.bufnr
        add(lines, '  --- window ' .. w.winnr .. ' ---')
        add(lines, BufLine(b, prevbuf))
        shown[b.bufnr] = 1
        break
      endif
    endfor
  endfor
  var rest = filter(copy(bufs), (_, b) => !has_key(shown, b.bufnr))
  if !empty(rest)
    add(lines, '  --- no window ---')
    for b in rest
      add(lines, BufLine(b, prevbuf))
    endfor
  endif
  return lines
enddef

def AddSyntax()
  if exists('b:ntbuf_syntax')
    return
  endif
  b:ntbuf_syntax = 1
  syn match NERDTreeBufferHeader /^>-\+Buffers-\+$/
  syn match NERDTreeBufferNr /^\s*\[\d\+\]/
  syn match NERDTreeBufferGroup /^  --- .\+ ---$/
  syn match NERDTreeBufferModified /\[+\]/
  syn match NERDTreeBufferCurrent /\[%\]/
  syn match NERDTreeBufferAlternate /\[#\]/
  syn match NERDTreeBufferReadOnly /\[=\]/
  hi def link NERDTreeBufferHeader NERDTreeBookmarksHeader
  hi def link NERDTreeBufferNr NERDTreeFileNode
  hi def link NERDTreeBufferGroup NERDTreeBookmarksHeader
  hi def link NERDTreeBufferModified DiffAdd
  hi def link NERDTreeBufferCurrent NERDTreeFileNode
  hi def link NERDTreeBufferAlternate NERDTreeFileNode
  hi def link NERDTreeBufferReadOnly NERDTreeRO
enddef

def g:NERDTreeBufferAppendSection(ui: dict<any>)
  if !get(g:, 'NERDTreeBufferShowSection', 1)
    return
  endif
  AddSyntax()
  var rootLine = call(ui.getRootLineNum, [], ui)
  var insertAfter = rootLine - 1
  if getline(insertAfter) ==# call(g:NERDTreeUI.UpDirLine, [], g:NERDTreeUI)
    insertAfter -= 1
  endif
  var ln = line('.')
  var m = matchlist(getline(ln), '^\s*\[\(\d\+\)\]')
  var lines = SectionLines(tabpagenr(), winbufnr(winnr('#')))
  setlocal noreadonly modifiable
  append(insertAfter, lines)
  setlocal readonly nomodifiable
  if !empty(m)
    var idx = match(lines, '^\s*\[' .. str2nr(m[1]) .. '\]')
    if idx >= 0
      cursor(insertAfter + 1 + idx, 1)
    endif
  elseif ln > insertAfter
    cursor(ln + len(lines), col('.'))
  endif
enddef

legacy function! g:NERDTreeBufferRenderWrap() dict
  call self._ntbuf_origRender()
  call g:NERDTreeBufferAppendSection(self)
endfunction

# ---------------------------------------------------------------- key helpers

def BufnrUnderCursor(): number
  var m = matchlist(getline('.'), '^\s*\[\(\d\+\)\]')
  return empty(m) ? 0 : str2nr(m[1])
enddef

def TargetBufnr(): number
  var nr = BufnrUnderCursor()
  if nr > 0
    return nr
  endif
  var node = call(g:NERDTreeFileNode.GetSelected, [], g:NERDTreeFileNode)
  if empty(node)
    return 0
  endif
  var bn = bufnr(call(node.path.str, [{'format': 'Edit'}], node.path))
  return bn > 0 ? bn : 0
enddef

def DoOpen(nr: number, where: string, stay: bool)
  var treeWin = win_getid()
  if where ==# 't'
    var origTab = tabpagenr()
    execute 'tabnew'
    execute 'buffer' nr
    if stay
      execute 'tabnext' origTab
    endif
  else
    if winnr('$') == 1
      leftabove split
    else
      wincmd p
    endif
    if where ==# 'i'
      leftabove split
    elseif where ==# 's'
      leftabove vsplit
    endif
    execute 'buffer' nr
    if stay
      win_gotoid(treeWin)
    endif
  endif
  if !stay && nerdtree#closeTreeOnOpen()
    win_execute(treeWin, 'silent! close')
  endif
enddef

def OpenBuffer(where: string, stay: bool)
  var nr = BufnrUnderCursor()
  if nr == 0
    # replicate nerdtree's activateAll() fallback for o/<CR>/<2-LeftMouse>
    if where ==# 'current' && !stay && getline('.') ==# call(g:NERDTreeUI.UpDirLine, [], g:NERDTreeUI)
      nerdtree#ui_glue#upDir(0)
    endif
    return
  endif
  DoOpen(nr, where, stay)
enddef

def g:NERDTreeBufferOpen()
  OpenBuffer('current', false)
enddef

def g:NERDTreeBufferOpenStay()
  OpenBuffer('current', true)
enddef

def g:NERDTreeBufferOpenSplit()
  OpenBuffer('i', false)
enddef

def g:NERDTreeBufferOpenSplitStay()
  OpenBuffer('i', true)
enddef

def g:NERDTreeBufferOpenVSplit()
  OpenBuffer('s', false)
enddef

def g:NERDTreeBufferOpenVSplitStay()
  OpenBuffer('s', true)
enddef

def g:NERDTreeBufferOpenTab()
  OpenBuffer('t', false)
enddef

def g:NERDTreeBufferOpenTabStay()
  OpenBuffer('t', true)
enddef

def g:NERDTreeBufferLeftClick()
  var nr = BufnrUnderCursor()
  if nr > 0
    if get(g:, 'NERDTreeMouseMode', 1) == 3
      DoOpen(nr, 'current', false)
    endif
    return
  endif
  if !empty(origLeftClick)
    call(origLeftClick, [])
  endif
enddef

# ---------------------------------------------------------------- buffer ops

def DeleteBufNr(nr: number, wipe: bool)
  if nr <= 0
    return
  endif
  var cmd = wipe ? 'bwipeout' : 'bdelete'
  if getbufvar(nr, '&modified')
    if !get(g:, 'NERDTreeBufferDeleteConfirm', 1)
      execute cmd .. '!' nr
      return
    endif
    var choice = confirm('Buffer ' .. nr .. ' has unsaved changes', "&Save\n&Discard\n&Cancel", 3)
    if choice == 1
      var curWin = win_getid()
      execute 'leftabove sbuffer' nr
      write
      execute cmd nr
      close
      win_gotoid(curWin)
    elseif choice == 2
      execute cmd .. '!' nr
    endif
  else
    execute cmd nr
  endif
enddef

def g:NERDTreeBufferDelete()
  DeleteBufNr(BufnrUnderCursor(), false)
enddef

def g:NERDTreeBufferWipeout()
  DeleteBufNr(BufnrUnderCursor(), true)
enddef

def RenameBuf(nr: number)
  if nr <= 0
    return
  endif
  var old = bufname(nr)
  var newname = input('Rename buffer ' .. nr .. ': ', old)
  if empty(newname) || newname ==# old
    return
  endif
  var curWin = win_getid()
  var opened = false
  try
    execute 'leftabove sbuffer' nr
    opened = true
    execute 'file' fnameescape(newname)
  catch
    echohl ErrorMsg
    echomsg 'nerdtree-buffer: rename failed: ' .. v:exception
    echohl None
  finally
    if opened
      close
    endif
    win_gotoid(curWin)
  endtry
  ScheduleRefresh()
enddef

def g:NERDTreeBufferRename()
  RenameBuf(BufnrUnderCursor())
enddef

def g:NERDTreeBufferToggle()
  g:NERDTreeBufferShowSection = get(g:, 'NERDTreeBufferShowSection', 1) ? 0 : 1
  ScheduleRefresh()
enddef

def g:NERDTreeBufferToggleKey()
  # 'gb' is core jumpToBookmarks; keep that behavior off buffer lines, but
  # always toggle while the section is hidden so it can be brought back
  if BufnrUnderCursor() > 0 || !get(g:, 'NERDTreeBufferShowSection', 1)
    g:NERDTreeBufferToggle()
  elseif !empty(origJumpBookmarks)
    call(origJumpBookmarks, [])
  endif
enddef

# ---------------------------------------------------------------- menu

def g:NERDTreeBufferMenuActive(): number
  return TargetBufnr() > 0 ? 1 : 0
enddef

def g:NERDTreeBufferMenuOpen()
  var nr = TargetBufnr()
  if nr > 0
    DoOpen(nr, 'current', false)
  endif
enddef

def g:NERDTreeBufferMenuSplit()
  var nr = TargetBufnr()
  if nr > 0
    DoOpen(nr, 'i', false)
  endif
enddef

def g:NERDTreeBufferMenuVSplit()
  var nr = TargetBufnr()
  if nr > 0
    DoOpen(nr, 's', false)
  endif
enddef

def g:NERDTreeBufferMenuTab()
  var nr = TargetBufnr()
  if nr > 0
    DoOpen(nr, 't', false)
  endif
enddef

def g:NERDTreeBufferMenuDelete()
  DeleteBufNr(TargetBufnr(), false)
enddef

def g:NERDTreeBufferMenuWipeout()
  DeleteBufNr(TargetBufnr(), true)
enddef

def g:NERDTreeBufferMenuRename()
  RenameBuf(TargetBufnr())
enddef

def g:NERDTreeBufferMenu()
  # buffer lines have no node, so fs_menu's Node-scope 'm' never fires here;
  # show only our submenu to avoid fs items operating on an empty selection
  if BufnrUnderCursor() <= 0
    return
  endif
  var children = get(menuSubmenu, 'children', [])
  if empty(children)
    return
  endif
  var mc = call(g:NERDTreeMenuController.New, [children], g:NERDTreeMenuController)
  call(mc.showMenu, [], mc)
enddef

def RegisterMenu()
  # callbacks must be Funcrefs: MenuItem.execute() uses legacy :call {name}(),
  # which rejects the 'g:' prefix required to reach vim9 global defs (E884)
  menuSubmenu = g:NERDTreeAddSubmenu({
    'text': '(b)uffer operations',
    'shortcut': 'b',
    'isActiveCallback': function('g:NERDTreeBufferMenuActive')
  })
  var items = [
    {'text': '(o)pen', 'shortcut': 'o', 'callback': function('g:NERDTreeBufferMenuOpen')},
    {'text': '(s)plit', 'shortcut': 's', 'callback': function('g:NERDTreeBufferMenuSplit')},
    {'text': '(v)split', 'shortcut': 'v', 'callback': function('g:NERDTreeBufferMenuVSplit')},
    {'text': '(t)ab', 'shortcut': 't', 'callback': function('g:NERDTreeBufferMenuTab')},
    {'text': '(d)elete', 'shortcut': 'd', 'callback': function('g:NERDTreeBufferMenuDelete')},
    {'text': '(w)ipeout', 'shortcut': 'w', 'callback': function('g:NERDTreeBufferMenuWipeout')},
    {'text': '(r)ename', 'shortcut': 'r', 'callback': function('g:NERDTreeBufferMenuRename')}
  ]
  for it in items
    g:NERDTreeAddMenuItem({
      'text': it.text,
      'shortcut': it.shortcut,
      'callback': it.callback,
      'parent': menuSubmenu,
      'isActiveCallback': function('g:NERDTreeBufferMenuActive')
    })
  endfor
enddef

# ---------------------------------------------------------------- refresh

def FullRefreshWin(w: dict<any>)
  var pos = getcurpos(w.winid)
  var m = matchlist(get(getbufline(w.bufnr, pos[1]), 0, ''), '^\s*\[\(\d\+\)\]')
  win_gotoid(w.winid)
  if !exists('b:NERDTree')
    return
  endif
  g:NERDTreeRender()
  if !empty(m)
    var idx = match(getbufline(w.bufnr, 1, '$'), '^\s*\[' .. str2nr(m[1]) .. '\]')
    if idx >= 0
      cursor(idx + 1, 1)
    endif
  endif
enddef

def RefreshTreeWin(w: dict<any>)
  var show = get(g:, 'NERDTreeBufferShowSection', 1)
  var blines = getbufline(w.bufnr, 1, '$')
  var hidx = index(blines, sectionHeader)
  var ridx = -1
  for i in range(len(blines))
    if blines[i] =~# '^\(/\|<\)'
      ridx = i
      break
    endif
  endfor
  if hidx >= 0 && ridx > hidx
    # in-place block replacement: leaves the file tree and its cursor untouched.
    # the section ends at the last buffer/group line (the updir line sits
    # between section and root, so root-1 is NOT the section end)
    var headerLn = hidx + 1
    var endLn = headerLn
    for i in range(hidx + 1, len(blines) - 1)
      if blines[i] =~# '^\s*\[\d\+\]' || blines[i] =~# '^  --- .\+ ---$'
        endLn = i + 1
      else
        break
      endif
    endfor
    var pos = getcurpos(w.winid)
    var anchorNr = 0
    var below = pos[1] > endLn
    if pos[1] >= headerLn && pos[1] <= endLn
      var m = matchlist(getbufline(w.bufnr, pos[1])[0], '^\s*\[\(\d\+\)\]')
      if !empty(m)
        anchorNr = str2nr(m[1])
      endif
    endif
    var prevnr = str2nr(trim(win_execute(w.winid, 'echo winnr("#")')))
    var newlines = show ? SectionLines(w.tabnr, prevnr > 0 ? winbufnr(prevnr) : -1) : []
    var oldlen = endLn - headerLn + 1
    # tree buffer is 'readonly nomodifiable'; both must be lifted or the
    # bufline edits raise W10 (Changing a readonly file)
    var ro = getbufvar(w.bufnr, '&readonly')
    setbufvar(w.bufnr, '&readonly', 0)
    setbufvar(w.bufnr, '&modifiable', 1)
    deletebufline(w.bufnr, headerLn, endLn)
    if !empty(newlines)
      appendbufline(w.bufnr, headerLn - 1, newlines)
    endif
    setbufvar(w.bufnr, '&modifiable', 0)
    setbufvar(w.bufnr, '&readonly', ro)
    var delta = len(newlines) - oldlen
    if anchorNr > 0
      var idx = match(newlines, '^\s*\[' .. anchorNr .. '\]')
      if idx >= 0
        win_execute(w.winid, 'cursor(' .. (headerLn + idx) .. ', 1)')
      endif
    elseif below && delta != 0
      win_execute(w.winid, 'cursor(' .. (pos[1] + delta) .. ', ' .. pos[2] .. ')')
    endif
  elseif show || hidx >= 0
    FullRefreshWin(w)
  endif
enddef

def DoRefresh()
  refreshPending = false
  var curWin = win_getid()
  var ei = &eventignore
  &eventignore = 'all'
  try
    for w in getwininfo()
      if bufname(w.bufnr) =~# '^NERD_tree_'
        RefreshTreeWin(w)
      endif
    endfor
  finally
    &eventignore = ei
    win_gotoid(curWin)
  endtry
enddef

# Deferred + coalesced: buffer events may fire while the tree or the affected
# buffer is in a transient state (e.g. during :bdelete).
def ScheduleRefresh()
  if refreshPending
    return
  endif
  refreshPending = true
  timer_start(0, (_) => DoRefresh())
enddef

def g:NERDTreeBufferRefreshNow()
  DoRefresh()
enddef

def g:NERDTreeBufferSetScope(arg: string)
  if empty(arg)
    g:NERDTreeBufferScope = get(g:, 'NERDTreeBufferScope', 'all') ==# 'tab' ? 'all' : 'tab'
  elseif arg ==# 'all' || arg ==# 'tab'
    g:NERDTreeBufferScope = arg
  else
    echohl ErrorMsg
    echomsg 'NERDTreeBufferScope: expected all or tab'
    echohl None
    return
  endif
  ScheduleRefresh()
enddef

# ---------------------------------------------------------------- registration

def AddKey(key: string, cb: string, help: string, override: bool = false)
  var existing = call(g:NERDTreeKeyMap.FindFor, [key, 'all'], g:NERDTreeKeyMap)
  if !empty(existing)
    var cbs = get(existing, 'callback', '')
    if !override
      return
    endif
    if type(cbs) != v:t_string || cbs !~# 'activateAll\|handleLeftClick'
      echomsg 'nerdtree-buffer: key "' .. key .. '" already mapped by another plugin; skipping'
      return
    endif
  endif
  g:NERDTreeAddKeyMap({'key': key, 'callback': cb, 'quickhelpText': help, 'scope': 'all', 'override': override ? 1 : 0})
enddef

def RegisterKeys()
  AddKey(get(g:, 'NERDTreeMapActivateNode', 'o'), 'g:NERDTreeBufferOpen', 'open buffer / (fallback) up a dir', true)
  AddKey(get(g:, 'NERDTreeMapCustomOpen', '<CR>'), 'g:NERDTreeBufferOpen', 'open buffer / (fallback) up a dir', true)
  AddKey('<2-LeftMouse>', 'g:NERDTreeBufferOpen', 'open buffer / (fallback) up a dir', true)
  AddKey(get(g:, 'NERDTreeMapPreview', 'go'), 'g:NERDTreeBufferOpenStay', 'open buffer, stay in tree')
  AddKey(get(g:, 'NERDTreeMapOpenInTab', 't'), 'g:NERDTreeBufferOpenTab', 'open buffer in new tab')
  AddKey(get(g:, 'NERDTreeMapOpenInTabSilent', 'T'), 'g:NERDTreeBufferOpenTabStay', 'open buffer in new tab, stay here')
  AddKey(get(g:, 'NERDTreeMapOpenSplit', 'i'), 'g:NERDTreeBufferOpenSplit', 'open buffer in split')
  AddKey(get(g:, 'NERDTreeMapPreviewSplit', 'gi'), 'g:NERDTreeBufferOpenSplitStay', 'open buffer in split, stay in tree')
  AddKey(get(g:, 'NERDTreeMapOpenVSplit', 's'), 'g:NERDTreeBufferOpenVSplit', 'open buffer in vsplit')
  AddKey(get(g:, 'NERDTreeMapPreviewVSplit', 'gs'), 'g:NERDTreeBufferOpenVSplitStay', 'open buffer in vsplit, stay in tree')
  var km = call(g:NERDTreeKeyMap.FindFor, ['<LeftRelease>', 'all'], g:NERDTreeKeyMap)
  var cb = get(km, 'callback', '')
  if type(cb) == v:t_string && cb =~# 'handleLeftClick'
    origLeftClick = cb
    g:NERDTreeAddKeyMap({'key': '<LeftRelease>', 'callback': 'g:NERDTreeBufferLeftClick', 'quickhelpText': 'open buffer / single click', 'scope': 'all', 'override': 1})
  elseif !empty(km)
    echomsg 'nerdtree-buffer: <LeftRelease> already mapped by another plugin; skipping'
  endif
  AddKey(get(g:, 'NERDTreeBufferMapDelete', 'd'), 'g:NERDTreeBufferDelete', 'delete buffer')
  AddKey(get(g:, 'NERDTreeBufferMapWipeout', 'D'), 'g:NERDTreeBufferWipeout', 'wipeout buffer')
  AddKey(get(g:, 'NERDTreeBufferMapRename', 'r'), 'g:NERDTreeBufferRename', 'rename buffer')
  var toggleKey = get(g:, 'NERDTreeBufferMapToggle', 'gb')
  var tkm = call(g:NERDTreeKeyMap.FindFor, [toggleKey, 'all'], g:NERDTreeKeyMap)
  var tcb = get(tkm, 'callback', '')
  if empty(tkm)
    AddKey(toggleKey, 'g:NERDTreeBufferToggle', 'toggle buffer section')
  elseif type(tcb) == v:t_string && tcb =~# 'jumpToBookmarks'
    origJumpBookmarks = tcb
    g:NERDTreeAddKeyMap({'key': toggleKey, 'callback': 'g:NERDTreeBufferToggleKey', 'quickhelpText': 'toggle buffer section / jump to bookmarks', 'scope': 'all', 'override': 1})
  else
    echomsg 'nerdtree-buffer: key "' .. toggleKey .. '" already mapped by another plugin; skipping'
  endif
  AddKey(get(g:, 'NERDTreeMapMenu', 'm'), 'g:NERDTreeBufferMenu', 'buffer operations menu')
enddef

export def Init()
  if exists('g:nerdtree_buffer_initialized')
    return
  endif
  g:nerdtree_buffer_initialized = 1
  if !has_key(g:NERDTreeUI, 'render') || !has_key(g:NERDTreeUI, 'getRootLineNum') || !has_key(g:NERDTreeKeyMap, 'FindFor')
    echomsg 'nerdtree-buffer: unsupported nerdtree version; disabled'
    return
  endif
  g:NERDTreeBufferShowSection = get(g:, 'NERDTreeBufferShowSection', 1)
  g:NERDTreeBufferDeleteConfirm = get(g:, 'NERDTreeBufferDeleteConfirm', 1)
  g:NERDTreeBufferIgnore = get(g:, 'NERDTreeBufferIgnore', ['quickfix', 'help', 'terminal'])
  g:NERDTreeBufferGroupByWindow = get(g:, 'NERDTreeBufferGroupByWindow', 0)
  g:NERDTreeBufferScope = get(g:, 'NERDTreeBufferScope', 'all')
  g:NERDTreeBufferShowUnlisted = get(g:, 'NERDTreeBufferShowUnlisted', 0)
  g:NERDTreeBufferNameStyle = get(g:, 'NERDTreeBufferNameStyle', 'tail')
  g:NERDTreeBufferSort = get(g:, 'NERDTreeBufferSort', 'bufnr')
  g:NERDTreeBufferMapDelete = get(g:, 'NERDTreeBufferMapDelete', 'd')
  g:NERDTreeBufferMapWipeout = get(g:, 'NERDTreeBufferMapWipeout', 'D')
  g:NERDTreeBufferMapRename = get(g:, 'NERDTreeBufferMapRename', 'r')
  g:NERDTreeBufferMapToggle = get(g:, 'NERDTreeBufferMapToggle', 'gb')

  if !has_key(g:NERDTreeUI, '_ntbuf_origRender')
    g:NERDTreeUI._ntbuf_origRender = g:NERDTreeUI.render
    g:NERDTreeUI.render = function('g:NERDTreeBufferRenderWrap')
  endif

  RegisterKeys()
  RegisterMenu()

  augroup NERDTreeBufferList
    autocmd!
    autocmd BufAdd,BufDelete,BufWritePost * ScheduleRefresh()
    if exists('##BufModifiedSet')
      autocmd BufModifiedSet * ScheduleRefresh()
    else
      autocmd TextChanged,InsertLeave * ScheduleRefresh()
    endif
    autocmd FileType nerdtree AddSyntax()
  augroup END

  command! -nargs=0 NERDTreeBufferToggle call g:NERDTreeBufferToggle()
  command! -nargs=? NERDTreeBufferScope call g:NERDTreeBufferSetScope(<q-args>)
  command! -nargs=0 NERDTreeBufferRefresh call g:NERDTreeBufferRefreshNow()
enddef