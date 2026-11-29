" nerdtree-buffer bootstrap (legacy): vim9script files fail to compile on Vim 8,
" so the entry must stay legacy and guard before touching the autoload body.
if exists('g:loaded_nerdtree_buffer')
  finish
endif
let g:loaded_nerdtree_buffer = 1

if has('vim9script') && exists('g:NERDTreeUI')
  call nerdtree_buffer#Init()
endif