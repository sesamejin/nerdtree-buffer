# nerdtree-buffer

以独立扩展形式为 [NERDTree](https://github.com/preservim/nerdtree) 增加**缓冲区列表与管理**功能。
主体使用 vim9script 编写，**不修改 NERDTree 任何源码**。

```
>----------Buffers----------
  [1] main.vim [+]
  [3] utils.vim [%]
  [7] [No Name]
.. (up a dir)
/home/you/project
▸ autoload/
▾ plugin/
    init.vim
```

## 功能

- 在 NERDTree 窗口内列出当前 Vim 实例的缓冲区：编号、名字、关联文件，
  以及状态标记 `[+]` 未保存、`[%]` 当前、`[#]` 轮换、`[=]` 只读。
- 打开类键位与 NERDTree 默认完全一致（`o` `go` `t` `T` `i` `gi` `s` `gs` `<CR>` 鼠标）。
- 缓冲区管理：删除（`d`）、彻底清除（`D`）、重命名（`r`），均带未保存确认。
- 打开/关闭/保存/修改缓冲区后自动刷新，支持多 tab、多树窗口。
- **忽略指定类型缓冲区**（quickfix/help/terminal 等，可配置）。
- **按窗口分组**显示缓冲区。
- **跨 tab 过滤**：只显示当前 tab 使用的缓冲区。
- **NERDTree 菜单（`m`）集成**：文件节点菜单中出现 "(b)uffer operations" 子菜单；
  缓冲区行上按 `m` 直接打开缓冲区操作菜单。

## 依赖

- Vim ≥ 9.0（需要 `+vim9script`；`:echo has('vim9script')` 应为 1）
- [NERDTree](https://github.com/preservim/nerdtree)（已在 commit `690d061` 上验证）

不支持 Neovim（NERDTree 的 vim9 扩展机制依赖 Vim 9）。

## 安装

[vim-plug](https://github.com/junegunn/vim-plug)：

```vim
Plug 'preservim/nerdtree'
Plug 'sesamejin/nerdtree-buffer'
```

本地开发可直接加入 runtimepath：

```vim
set rtp+=/home/you/codespace/nerdtree-buffer
```

pack 方式：克隆到 `~/.vim/pack/plugins/start/nerdtree-buffer`。

安装后重启 Vim，打开 `:NERDTree` 即可看到缓冲区区块。无需其他配置。

## 使用

### 缓冲区行键位（与 NERDTree 默认语义一致）

| 键 | 行为 |
|----|------|
| `o` / `<CR>` / 双击 | 在上一窗口打开缓冲区，光标移过去 |
| `go` | 打开但光标留在树中 |
| `i` / `gi` | 水平分屏打开（`i` 光标移入新窗口，`gi` 留在树） |
| `s` / `gs` | 垂直分屏打开（同上区别） |
| `t` / `T` | 新标签页打开（`T` 焦点留在原标签） |

键名跟随你的 `g:NERDTreeMap*` 重映射设置。文件/目录节点上的默认行为不受影响。

### 缓冲区管理键位

| 键 | 行为 | 配置变量 |
|----|------|----------|
| `d` | 删除缓冲区（`:bdelete`）；有未保存修改时询问 保存/放弃/取消 | `g:NERDTreeBufferMapDelete` |
| `D` | 彻底清除（`:bwipeout`），同样确认 | `g:NERDTreeBufferMapWipeout` |
| `r` | 重命名缓冲区（修改其关联文件名，`:file`） | `g:NERDTreeBufferMapRename` |
| `gb` | 显示/隐藏缓冲区区块。注意：`gb` 默认是 NERDTree 的"跳到书签表"键——在缓冲区行上或区块隐藏时按 `gb` 切换显隐，其余位置保留原"跳到书签"行为 | `g:NERDTreeBufferMapToggle` |
| `m` | 打开缓冲区操作菜单 | 跟随 `g:NERDTreeMapMenu` |

### 命令

| 命令 | 行为 |
|------|------|
| `:NERDTreeBufferToggle` | 显示/隐藏缓冲区区块 |
| `:NERDTreeBufferScope [all\|tab]` | 切换缓冲区范围；无参数时在 all/tab 间循环 |
| `:NERDTreeBufferRefresh` | 立即刷新所有树窗口的缓冲区区块 |

### 菜单集成

- 光标在**文件节点**上按 `m`：若该文件已有缓冲区，菜单中出现
  `(b)uffer operations` 子菜单（open/split/vsplit/tab/delete/wipeout/rename）。
- 光标在**缓冲区行**上按 `m`：直接打开缓冲区操作菜单。

## 配置

所有选项在 vimrc 中设置（示例为默认值）：

```vim
let g:NERDTreeBufferShowSection   = 1          " 启动时显示区块
let g:NERDTreeBufferShowUnlisted  = 0          " 是否包含 unlisted 缓冲区
let g:NERDTreeBufferIgnore        = ['quickfix', 'help', 'terminal']
                                             " 按 'buftype' 忽略的缓冲区类型
                                             " 可选值: nofile, nowrite, acwrite, prompt, popup 等
let g:NERDTreeBufferNameStyle     = 'tail'     " 'tail' 只显示文件名, 'full' 全路径
let g:NERDTreeBufferSort          = 'bufnr'    " 'bufnr' 或 'name'
let g:NERDTreeBufferGroupByWindow = 0          " 1 = 按窗口分组显示
let g:NERDTreeBufferScope         = 'all'      " 'all' 全部缓冲区, 'tab' 仅当前 tab
let g:NERDTreeBufferDeleteConfirm = 1          " 删除已修改缓冲区前确认
```

### 示例：按窗口分组 + 只看当前 tab + 忽略更多类型

```vim
let g:NERDTreeBufferGroupByWindow = 1
let g:NERDTreeBufferScope = 'tab'
let g:NERDTreeBufferIgnore = ['quickfix', 'help', 'terminal', 'nofile', 'prompt', 'popup']
```

分组效果：

```
>----------Buffers----------
  --- window 1 ---
  [3] utils.vim [%]
  --- window 2 ---
  [1] main.vim [+]
  --- no window ---
  [7] notes.md
```

## 高亮

| 组 | 默认链接 | 内容 |
|----|----------|------|
| `NERDTreeBufferHeader` | `NERDTreeBookmarksHeader` | 区块标题 |
| `NERDTreeBufferGroup` | `NERDTreeBookmarksHeader` | 分组标题 |
| `NERDTreeBufferNr` | `NERDTreeFileNode` | 缓冲区编号 |
| `NERDTreeBufferModified` | `DiffAdd` | `[+]` |
| `NERDTreeBufferCurrent` | `NERDTreeFileNode` | `[%]` |
| `NERDTreeBufferAlternate` | `NERDTreeFileNode` | `[#]` |
| `NERDTreeBufferReadOnly` | `NERDTreeRO` | `[=]` |

自定义示例：`hi link NERDTreeBufferModified ErrorMsg`

## 测试

```bash
cd test/data
vim -Nu NONE -N -n --not-a-term -S ../poc_test.vim </dev/null >/dev/null 2>&1
cat ../result_poc.txt        # 应全部 PASS
vim -Nu NONE -N -n --not-a-term -S ../test_features.vim </dev/null >/dev/null 2>&1
cat ../result_features.txt   # 应全部 PASS
```

## 已知限制

- 依赖 NERDTree 内部渲染接口（`UI.render` 原型），NERDTree 大版本升级后建议重跑测试。
- 与其他插件的 `all` scope 键位冲突时，本插件会跳过注册并给出 `:messages` 警告。
- 缓冲区重命名只改变缓冲区名字（`:file`），不移动磁盘文件。
- 同一缓冲区在多个窗口显示时，分组模式下会在每个窗口组中各出现一次。

## 许可

与 NERDTree 一致（WTFPL）。
