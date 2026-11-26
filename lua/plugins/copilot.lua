-- ~/.config/nvim/lua/plugins/copilot.lua
--
-- GitHub Copilot (Copilot Business seat) through two LazyVim extras enabled
-- in lazyvim.json:
--   ai.copilot-native  inline ghost-text suggestions, via Neovim 0.12's
--                      built-in vim.lsp.inline_completion
--   ai.sidekick        Copilot "next edit suggestions": proposes the next
--                      change anywhere in the file (Cursor Tab-style)
-- Sign in once with :LspCopilotSignIn.
--
-- Accept keys: <Tab> (LazyVim default: jumps to/applies a next edit, else
-- accepts the suggestion), plus the keys kept from Supermaven below.

local ic = vim.lsp.inline_completion

local function feed(keys)
  vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes(keys, true, false, true), "n", false)
end

-- The next chunk of `text` to accept as "one word": leading spaces plus a
-- run of word characters, or plus a run of punctuation, or a line break
-- plus the next line's indentation.
local function next_word(text)
  return text:match("^[^%S\n]*[%w_]+")
    or text:match("^[^%S\n]*[^%w_%s]+")
    or text:match("^\n[^%S\n]*")
end

-- Native inline completion only accepts whole suggestions; on_accept lets
-- us insert part of it instead. A suggestion replaces item.range with
-- item.insert_text, and that range can start before the cursor (re-typing
-- what's already on the line), so skip that already-typed part first.
local function accept_word_from(item)
  local text = item.insert_text
  if type(text) ~= "string" then
    return item -- snippet suggestion: accept it whole
  end
  local row, col = unpack(vim.api.nvim_win_get_cursor(0))
  row = row - 1
  local rest = text
  if item.range then
    local srow, scol = item.range:to_extmark()
    if srow ~= row or scol > col then
      return item -- unusual shape: accept it whole rather than guess
    end
    local typed = vim.api.nvim_buf_get_text(0, row, scol, row, col, {})[1]
    if text:sub(1, #typed) ~= typed then
      return item
    end
    rest = text:sub(#typed + 1)
  end
  local chunk = next_word(rest)
  if chunk then
    local lines = vim.split(chunk, "\n")
    vim.api.nvim_buf_set_text(0, row, col, row, col, lines)
    vim.api.nvim_win_set_cursor(0, { row + #lines, (#lines == 1 and col or 0) + #lines[#lines] })
  end
  return nil -- we inserted it ourselves
end

local function accept()
  if not ic.get() then
    feed("<C-a>")
  end
end

local function accept_word()
  if not ic.get({ on_accept = accept_word_from }) then
    feed("<C-j>")
  end
end

-- No built-in dismiss: switch suggestions off for this buffer until you
-- type again or leave insert mode.
local function dismiss()
  local buf = vim.api.nvim_get_current_buf()
  if not ic.is_enabled({ bufnr = buf }) then
    return feed("<C-]>")
  end
  ic.enable(false, { bufnr = buf })
  -- Re-enable on InsertCharPre (before a typed character lands, so that
  -- same keystroke's TextChangedI requests a fresh suggestion), or on any
  -- other edit (backspace, paste) or leaving insert mode. TextChangedI can
  -- fire right away for an edit made just before (e.g. a Ctrl+J), so only
  -- count it once the text has changed since dismissing.
  local tick = vim.b[buf].changedtick
  vim.api.nvim_create_autocmd({ "InsertCharPre", "TextChangedI", "InsertLeave" }, {
    buffer = buf,
    callback = function(ev)
      if ev.event == "TextChangedI" and vim.b[buf].changedtick == tick then
        return
      end
      ic.enable(true, { bufnr = buf })
      return true -- delete this autocmd
    end,
  })
end

return {
  {
    "neovim/nvim-lspconfig",
    -- A function, so these are appended to the extra's own keys
    -- (<M-]>/<M-[> cycle suggestions) instead of replacing them.
    opts = function(_, opts)
      opts.servers = opts.servers or {}
      opts.servers.copilot = opts.servers.copilot or {}
      local keys = opts.servers.copilot.keys or {}
      vim.list_extend(keys, {
        { "<C-a>", accept, mode = "i", desc = "Accept Copilot suggestion" },
        { "<C-j>", accept_word, mode = "i", desc = "Accept next word of Copilot suggestion" },
        { "<C-]>", dismiss, mode = "i", desc = "Dismiss Copilot suggestion" },
      })
      opts.servers.copilot.keys = keys
    end,
  },
  {
    "folke/sidekick.nvim",
    keys = {
      -- The extra binds this to sidekick's AI-terminal picker; keep it as
      -- claudecode.nvim's "send context to Claude Code".
      { "<leader>as", false },
    },
  },
}
