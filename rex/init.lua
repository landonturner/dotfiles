-- Migrated from ~/.tmux.conf (prefix ^a) and Ghostty config.

-- Toggle back to where you were, like screen/tmux's `bind ^a last-window`
-- (.tmux.conf:52). ctrl+a>a still sends a literal ctrl+a (see below).
rex.bind("ctrl+a>ctrl+a", "client.navigate.back")

-- Splits (.tmux.conf:3-11)
rex.bind("ctrl+a>s", "pane.split", { direction = "down" })
rex.bind("ctrl+a>v", "pane.split", { direction = "right" })
rex.bind("ctrl+a>ctrl+s", "pane.split", { direction = "down" })
rex.bind("ctrl+a>ctrl+v", "pane.split", { direction = "right" })
rex.bind("ctrl+a>shift+'", "pane.split", { direction = "down" })
rex.bind("ctrl+a>shift+5", "pane.split", { direction = "right" })

-- Pane focus (.tmux.conf:14-22)
rex.bind("ctrl+a>h", "pane.focus", { direction = "left" })
rex.bind("ctrl+a>j", "pane.focus", { direction = "down" })
rex.bind("ctrl+a>k", "pane.focus", { direction = "up" })
rex.bind("ctrl+a>l", "pane.focus", { direction = "right" })
rex.bind("ctrl+a>ctrl+h", "pane.focus", { direction = "left" })
rex.bind("ctrl+a>ctrl+j", "pane.focus", { direction = "down" })
rex.bind("ctrl+a>ctrl+k", "pane.focus", { direction = "up" })
rex.bind("ctrl+a>ctrl+l", "pane.focus", { direction = "right" })

-- Repeat mode for tmux `bind -r` bindings
rex.mode("repeat", { exclusive = true })
rex.bind("ctrl+a>ctrl+r", "client.mode.enter", { name = "repeat" })
rex.bind("repeat/enter", "client.mode.exit")
rex.bind("repeat/escape", "client.mode.exit")

-- Resize (.tmux.conf:27-30)
rex.bind("ctrl+a>shift+,", "pane.resize", { amount = 10, direction = "left" })
rex.bind("repeat/shift+,", "pane.resize", { amount = 10, direction = "left" })
rex.bind("ctrl+a>shift+.", "pane.resize", { amount = 10, direction = "right" })
rex.bind("repeat/shift+.", "pane.resize", { amount = 10, direction = "right" })
rex.bind("ctrl+a>-", "pane.resize", { amount = 10, direction = "down" })
rex.bind("repeat/-", "pane.resize", { amount = 10, direction = "down" })
rex.bind("ctrl+a>shift+=", "pane.resize", { amount = 10, direction = "up" })
rex.bind("repeat/shift+=", "pane.resize", { amount = 10, direction = "up" })

-- Sessions (.tmux.conf:37-38)
rex.bind("ctrl+a>shift+c", "session.new")
rex.bind("ctrl+a>shift+l", "session.switch")

-- Send prefix (.tmux.conf:46)
rex.bind("ctrl+a>a", "pane.send_key", { key = "ctrl+a" })

-- Tabs (.tmux.conf:110-114)
rex.bind("ctrl+a>r", "client.tab.rename")
rex.bind("ctrl+a>shift+r", "session.rename")
rex.bind("ctrl+a>shift+n", "client.tab.new")
rex.bind("ctrl+a>c", "client.tab.new")

-- Search
rex.bind("ctrl+a>[", "pane.copy_mode.enter")
rex.bind("ctrl+a>/", "client.find.open")

-- Zoom (tmux prefix z)
rex.bind("ctrl+a>z", "pane.zoom")

-- Balance splits (tmux `select-layout -E`)
rex.bind("ctrl+a>=", "pane.balance")

-- gh-dash in a floating pane, started in the focused pane's directory.
-- Loaded only on machines where the gh-dash extension is installed.
local function gh_dash_installed()
  local ok, found = pcall(function()
    local data = os.getenv("XDG_DATA_HOME") or (os.getenv("HOME") .. "/.local/share")
    local dir = data .. "/gh/extensions/gh-dash/"
    for _, f in ipairs({ "manifest.yml", "gh-dash" }) do
      local h = io.open(dir .. f, "r")
      if h then h:close() return true end
    end
    return false
  end)
  return ok and found
end
if gh_dash_installed() then
  rex.action{
    name  = "gh_dash",
    title = "GitHub Dashboard (gh-dash)",
    run   = function(ctx, args)
      local cwd
      if ctx.block_id then
        local ok, b = pcall(rex.block, ctx.block_id)
        if ok and b then
          local r = b:pwd{}
          if type(r) == "table" then cwd = r.pwd or r.path or r.cwd end
        end
      end
      local _, err = rex.session.new_layer{
        bounds = { 0.05, 0.05, 0.9, 0.9 },
        focus  = true,
        layout = rex.layout.block{
          flavor  = "com.superlogical.terminal.shell",
          label   = "gh-dash",
          options = {
            command = { "gh", "dash" },
            cwd     = cwd,
            env     = { GH_HOST = "git.corp.tanium.com" },
          },
        },
      }
      if err ~= nil then error(err, 0) end
    end,
  }
  rex.bind("ctrl+a>g", "gh_dash")
end
require("rexdiff")

-- rexdiff, guarded: rexdiff stuck on an error (such as outside a git repo)
-- ignores its own quit keys, so this closes any pane labelled "rexdiff"
-- first, and refuses to open one outside a git repo. rexdiff_toggle.lua is
-- rewritten by rexdiff, so the guard lives here.
rex.action{
  name  = "rexdiff_guarded",
  title = "Toggle rexdiff",
  description = "Review the agent's changes; refuses outside a git repo",
  category = "rexdiff",
  run   = function(ctx, args)
    local list, err = rex.session.list_blocks{}
    if err ~= nil then error(err, 0) end
    local open = {}
    for _, b in ipairs(list.blocks or {}) do
      if b.label == "rexdiff" then table.insert(open, b.block_id) end
    end
    if #open > 0 then
      for _, id in ipairs(open) do
        rex.call("block.close", { session_id = ctx.session_id, block_id = id })
      end
      return { closed = open }
    end

    local p = rex.block.call("com.superlogical.terminal", "process", { block_id = ctx.block_id }) or {}
    local cwd = (p.foreground or {}).cwd or (p.child or {}).cwd
    local r = cwd and rex.exec({ "git", "rev-parse", "--is-inside-work-tree" }, { cwd = cwd, timeout = 5 })
    if not (r and r.ok) then
      -- Kept short: Rex's error toast cuts off after about 65 characters.
      error("Not a git repo", 0)
    end
    local res, ierr = rex.invoke("rexdiff_toggle", args)
    if ierr ~= nil then error(ierr, 0) end
    return res
  end,
}
rex.bind("ctrl+a>d", "rexdiff_guarded")
rex.bind("shift+cmd+r", "rexdiff_guarded")
