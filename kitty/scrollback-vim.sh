#!/usr/bin/env bash
set -euo pipefail

input_line="${1:-0}"
cursor_line="${2:-0}"
cursor_col="${3:-0}"

tmpfile="$(mktemp /tmp/kitty-scrollback.XXXXXX)"
copyfile="$(mktemp /tmp/kitty-scrollback-copy.XXXXXX)"
vimscript="$(mktemp /tmp/kitty-scrollback-vim.XXXXXX.vim)"

cleanup() {
  rm -f -- "$tmpfile" "$copyfile" "$vimscript"
}
trap cleanup EXIT

# Strip ANSI/OSC/DCS escape sequences so scrollback renders cleanly for keyboard selection
python3 -c '
import re, sys

raw = sys.stdin.buffer.read().decode("utf-8", errors="replace")
ansi_re = re.compile(
    r"\x1b\][^\x07\x1b]*(?:\x07|\x1b\\)"
    r"|\x1b[PX^_][^\x1b]*\x1b\\"
    r"|\x1b\[[0-9;?]*[ -/]*[@-~]"
    r"|\x1b[@-Z\\-_]"
)
clean = ansi_re.sub("", raw).replace("\r", "")
with open(sys.argv[1], "w", encoding="utf-8") as f:
    f.write(clean)
' "$tmpfile"

target_line=1
target_col=1
if (( input_line > 0 && cursor_line > 0 )); then
  target_line=$(( input_line + cursor_line - 1 ))
  target_col=$(( cursor_col > 0 ? cursor_col : 1 ))
elif (( input_line > 0 )); then
  target_line=$input_line
elif (( cursor_line > 0 )); then
  target_line=$cursor_line
  target_col=$(( cursor_col > 0 ? cursor_col : 1 ))
fi

cat > "$vimscript" <<'VIM'
set nocompatible
set encoding=utf-8
set fileencoding=utf-8
set background=dark
syntax off
set readonly nomodifiable
set buftype=nofile bufhidden=wipe nobuflisted noswapfile
set nonumber norelativenumber nocursorline
set scrolloff=3
set mouse=a
set ignorecase smartcase hlsearch incsearch
set ttimeout ttimeoutlen=10
set keymodel=startsel,stopsel
set selectmode=key
set selection=exclusive
set virtualedit=onemore
set laststatus=2
set statusline=\ SCROLLBACK\ \ \|\ \ Shift+Arrows:\ Highlight\ \|\ Enter/Ctrl+C/y:\ Copy\ \|\ /:\ Search\ \|\ q:\ Quit

" Ensure Shift+Up and Shift+Down work under TERM=xterm-kitty
execute "set <S-Up>=\<Esc>[1;2A"
execute "set <S-Down>=\<Esc>[1;2B"

function! s:SendOsc52(text) abort
  let l:b64 = substitute(system('base64', a:text), '\n', '', 'g')
  call writefile(["\x1b]52;c;" . l:b64 . "\x07"], '/dev/tty', 'b')
endfunction

function! s:CopyAndMaybeQuit(quit) abort
  let l:text = @"
  if a:quit
    call writefile(split(l:text, "\n", 1), $KITTY_SCROLLBACK_COPYFILE, 'b')
    qa!
  else
    call s:SendOsc52(l:text)
    echom printf('Copied %d bytes to clipboard', strlen(l:text))
  endif
endfunction

" Select mode (entered automatically by Shift+Arrows / Shift+Home / Shift+End)
snoremap <silent> y <C-g>y:<C-u>call <SID>CopyAndMaybeQuit(0)<CR>
snoremap <silent> <CR> <C-g>y:<C-u>call <SID>CopyAndMaybeQuit(1)<CR>
snoremap <silent> <C-c> <C-g>y:<C-u>call <SID>CopyAndMaybeQuit(1)<CR>
snoremap <silent> <Esc> <C-g><Esc>

" Visual mode (v / V / Ctrl-V)
xnoremap <silent> y y:<C-u>call <SID>CopyAndMaybeQuit(0)<CR>
xnoremap <silent> <CR> y:<C-u>call <SID>CopyAndMaybeQuit(1)<CR>
xnoremap <silent> <C-c> y:<C-u>call <SID>CopyAndMaybeQuit(1)<CR>

" Normal mode exit
nnoremap <silent> q :qa!<CR>
nnoremap <silent> Q :qa!<CR>
VIM

pos_cmd="call cursor(${target_line}, ${target_col})"
if (( input_line > 0 )); then
  pos_cmd="execute 'normal! ${input_line}Gzt' | call cursor(${target_line}, ${target_col})"
fi

KITTY_SCROLLBACK_COPYFILE="$copyfile" \
  vim -Nu NONE -n -i NONE -S "$vimscript" "+${pos_cmd}" "$tmpfile" </dev/tty

if [[ -s "$copyfile" ]]; then
  kitten clipboard --wait-for-completion < "$copyfile"
fi
