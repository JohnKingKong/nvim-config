-- Keymaps are automatically loaded on the VeryLazy event
-- Default keymaps that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/keymaps.lua
-- Add any additional keymaps here

-- Diff between unsaved buffer and saved file
vim.api.nvim_create_user_command("DiffOrig", function()
  -- 1. Get the current buffer and its absolute file path
  local start_buf = vim.api.nvim_get_current_buf()
  local filepath = vim.api.nvim_buf_get_name(start_buf)

  -- 2. Prevent errors if it's a brand new file that hasn't been saved yet
  if filepath == "" or vim.fn.filereadable(filepath) == 0 then
    vim.notify("No saved file on disk to compare against.", vim.log.levels.WARN)
    return
  end

  -- 3. Create a scratch buffer for the disk version
  local scratch_buf = vim.api.nvim_create_buf(false, true)

  -- 4. Open it in a vertical split
  vim.cmd("vertical sbuffer " .. scratch_buf)
  vim.bo[scratch_buf].filetype = vim.bo[start_buf].filetype

  -- 5. Read the file explicitly using its path (fixes E499)
  vim.cmd("read ++edit " .. vim.fn.fnameescape(filepath))

  -- 6. Clean up the empty first line and start diffing
  vim.cmd("0d_")
  vim.cmd("diffthis")
  vim.cmd("wincmd p")
  vim.cmd("diffthis")
end, { desc = "Diff current unsaved buffer with saved file" })

-- Keep your shortcut!
vim.keymap.set("n", "<leader>cd", "<cmd>DiffOrig<cr>", { desc = "Diff Unsaved Changes" })

-- Reliable way out of terminal mode. A single <Esc> is left alone -- it's
-- needed by whatever's actually running in the terminal (e.g. vim-in-a-
-- terminal, a REPL) -- but terminal mode otherwise swallows <leader>
-- (space) and nearly every other key, sending it straight to the
-- shell/TUI instead of Neovim, which looks exactly like "the leader key
-- stopped working." Double-tap Escape to actually leave.
vim.keymap.set("t", "<Esc><Esc>", [[<C-\><C-n>]], { desc = "Exit terminal mode" })

-- System clipboard paste that works in every mode. Neovide passes Cmd+V
-- through to Neovim but does nothing with it unless mapped, and plain `p`
-- only works in normal/visual mode -- in insert mode, the : command line,
-- picker prompts (insert-mode buffers), and terminal buffers it just types
-- a "p". Each mode needs its own mechanism (all verified):
--   normal/visual/insert: nvim_paste (visual replaces the selection)
--   command line:         <C-r>+ (nvim_paste misbehaves there)
--   terminal:             send straight to the job, like a terminal paste
local function paste()
  vim.api.nvim_paste(vim.fn.getreg("+"), true, -1)
end
local function paste_to_terminal()
  vim.api.nvim_chan_send(vim.b.terminal_job_id, vim.fn.getreg("+"))
end

vim.keymap.set({ "n", "v", "i" }, "<D-v>", paste, { desc = "Paste from system clipboard" })
vim.keymap.set("c", "<D-v>", "<C-r>+", { desc = "Paste from system clipboard" })
vim.keymap.set("t", "<D-v>", paste_to_terminal, { desc = "Paste from system clipboard" })
vim.keymap.set("v", "<D-c>", '"+y', { desc = "Copy to system clipboard" })

-- Ctrl+V too, but only where its built-in meaning is rarely needed: insert
-- mode (literal-character insert stays on <C-q>) and the command line.
-- Normal-mode Ctrl+V stays visual-block, and terminal mode is left alone
-- because TUIs use it themselves (Claude Code pastes images with Ctrl+V).
vim.keymap.set("i", "<C-v>", paste, { desc = "Paste from system clipboard" })
vim.keymap.set("c", "<C-v>", "<C-r>+", { desc = "Paste from system clipboard" })
