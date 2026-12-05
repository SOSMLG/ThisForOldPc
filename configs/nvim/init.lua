-- ThisForOldPc Neovim setup.
--
-- One file, no plugin manager UI beyond lazy.nvim, no Mason, no Node.
-- Language servers come from the distro so an old laptop does not download
-- a second toolchain:
--
--   Debian/Devuan: apt install clangd python3-pylsp
--   Fedora:        dnf install clangd python3-lsp-server
--
-- Plugins download once on the first launch. Everything is lazy-loaded, so a
-- plain `nvim file` does not pay for the IDE features it does not use.
--
-- Palette: darkmatter red. st here has no truecolor patch, so highlights set
-- cterm values as well as gui values.

vim.g.mapleader = " "
vim.g.maplocalleader = "\\"

local opt = vim.opt

opt.number = true
opt.relativenumber = false
opt.cursorline = true
opt.termguicolors = false
opt.background = "dark"
opt.mouse = "a"
opt.clipboard = "unnamedplus"
opt.ignorecase = true
opt.smartcase = true
opt.hlsearch = true
opt.incsearch = true
opt.splitright = true
opt.splitbelow = true
opt.laststatus = 2
opt.ruler = true
opt.showcmd = true
opt.wildmenu = true
opt.undofile = true
opt.swapfile = false
opt.backup = false
opt.signcolumn = "auto"
opt.updatetime = 250
opt.scrolloff = 4
opt.expandtab = true
opt.shiftwidth = 4
opt.tabstop = 4
opt.softtabstop = 4
opt.wrap = false
opt.list = true
opt.listchars = { tab = "> ", trail = ".", nbsp = "+" }
opt.statusline = "%f %m %= %l:%c %p%%"
opt.fillchars = { eob = " " }

vim.g.netrw_banner = 0
vim.g.netrw_liststyle = 3
vim.g.netrw_winsize = 25

-- Highlights. Same hexes as dwm, st, GTK and dunst.
local function hl(group, spec)
    vim.api.nvim_command("highlight " .. group .. " " .. spec)
end

hl("Normal", "ctermfg=253 ctermbg=234 guifg=#E8E3D9 guibg=#0B0D10")
hl("NormalFloat", "ctermfg=253 ctermbg=235 guifg=#E8E3D9 guibg=#14171C")
hl("FloatBorder", "ctermfg=240 ctermbg=235 guifg=#2C313A guibg=#14171C")
hl("NonText", "ctermfg=237 guifg=#2C313A")
hl("Comment", "ctermfg=245 guifg=#8A8F98")
hl("LineNr", "ctermfg=240 guifg=#2C313A")
hl("CursorLineNr", "ctermfg=214 cterm=bold guifg=#E5484D gui=bold")
hl("CursorLine", "ctermbg=235 guibg=#14171C")
hl("Visual", "ctermbg=237 ctermfg=253 guibg=#2C313A guifg=#E8E3D9")
hl("Search", "ctermbg=214 ctermfg=234 guibg=#E5484D guifg=#0B0D10")
hl("IncSearch", "ctermbg=167 ctermfg=234 guibg=#B3383D guifg=#0B0D10")
hl("StatusLine", "ctermbg=236 ctermfg=253 guibg=#1D2127 guifg=#E8E3D9")
hl("StatusLineNC", "ctermbg=235 ctermfg=245 guibg=#14171C guifg=#8A8F98")
hl("VertSplit", "ctermfg=237 guifg=#2C313A")
hl("WinSeparator", "ctermfg=237 guifg=#2C313A")
hl("Pmenu", "ctermbg=235 ctermfg=253 guibg=#14171C guifg=#E8E3D9")
hl("PmenuSel", "ctermbg=214 ctermfg=234 guibg=#E5484D guifg=#0B0D10")
hl("PmenuSbar", "ctermbg=236 guibg=#1D2127")
hl("PmenuThumb", "ctermbg=240 guibg=#2C313A")
hl("ErrorMsg", "ctermfg=167 guifg=#C05F55")
hl("WarningMsg", "ctermfg=208 guifg=#E8833A")
hl("Directory", "ctermfg=67 guifg=#6E90B8")
hl("String", "ctermfg=71 guifg=#7FA86B")
hl("Title", "ctermfg=214 cterm=bold guifg=#E5484D gui=bold")
hl("MatchParen", "ctermbg=237 ctermfg=214 cterm=bold guibg=#2C313A guifg=#E5484D gui=bold")
hl("DiffAdd", "ctermfg=71 guifg=#7FA86B")
hl("DiffChange", "ctermfg=208 guifg=#E8833A")
hl("DiffDelete", "ctermfg=167 guifg=#C05F55")
hl("DiagnosticError", "ctermfg=167 guifg=#C05F55")
hl("DiagnosticWarn", "ctermfg=208 guifg=#E8833A")
hl("DiagnosticInfo", "ctermfg=67 guifg=#6E90B8")
hl("DiagnosticHint", "ctermfg=245 guifg=#8A8F98")

-- Plugin highlights that would otherwise fall back to defaults.
hl("TelescopeNormal", "ctermfg=253 ctermbg=235 guifg=#E8E3D9 guibg=#14171C")
hl("TelescopeBorder", "ctermfg=240 ctermbg=235 guifg=#2C313A guibg=#14171C")
hl("TelescopeSelection", "ctermbg=237 ctermfg=253 guibg=#2C313A guifg=#E8E3D9")
hl("TelescopeSelectionCaret", "ctermfg=214 guifg=#E5484D")
hl("TelescopeMatching", "ctermfg=214 cterm=bold guifg=#E5484D gui=bold")
hl("TelescopePromptPrefix", "ctermfg=214 guifg=#E5484D")
hl("CmpItemAbbr", "ctermfg=253 guifg=#E8E3D9")
hl("CmpItemAbbrMatch", "ctermfg=214 cterm=bold guifg=#E5484D gui=bold")
hl("CmpItemKind", "ctermfg=67 guifg=#6E90B8")
hl("CmpItemMenu", "ctermfg=245 guifg=#8A8F98")
hl("GitSignsAdd", "ctermfg=71 guifg=#7FA86B")
hl("GitSignsChange", "ctermfg=208 guifg=#E8833A")
hl("GitSignsDelete", "ctermfg=167 guifg=#C05F55")

-- Keymaps that do not need a plugin.
local map = vim.keymap.set
map("n", "<leader>w", ":write<CR>", { desc = "write" })
map("n", "<leader>q", ":quit<CR>", { desc = "quit" })
map("n", "<leader>h", ":nohlsearch<CR>", { desc = "clear search" })
map("n", "<leader>e", ":Explore<CR>", { desc = "file explorer" })
map("n", "<leader>s", ":split<CR>", { desc = "split" })
map("n", "<leader>v", ":vsplit<CR>", { desc = "vsplit" })
map("n", "<C-h>", "<C-w>h", { desc = "window left" })
map("n", "<C-j>", "<C-w>j", { desc = "window down" })
map("n", "<C-k>", "<C-w>k", { desc = "window up" })
map("n", "<C-l>", "<C-w>l", { desc = "window right" })
map("n", "<Esc>", ":nohlsearch<CR>", { desc = "clear search" })

-- lazy.nvim bootstrap. Cloned once, then it manages the rest.
local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not vim.loop.fs_stat(lazypath) then
    vim.fn.system({
        "git", "clone", "--filter=blob:none", "--branch=stable",
        "https://github.com/folke/lazy.nvim.git", lazypath,
    })
end
vim.opt.rtp:prepend(lazypath)

require("lazy").setup({
    -- LSP. Servers are distro packages; a missing one is skipped quietly.
    {
        "neovim/nvim-lspconfig",
        event = { "BufReadPre", "BufNewFile" },
        config = function()
            local servers = {
                clangd = {},
                pylsp = {},
                bashls = {},
                lua_ls = {
                    settings = {
                        Lua = {
                            diagnostics = { globals = { "vim" } },
                            workspace = { checkThirdParty = false },
                        },
                    },
                },
            }
            for name, cfg in pairs(servers) do
                if vim.fn.executable(name) == 1 then
                    require("lspconfig")[name].setup(cfg)
                end
            end

            vim.api.nvim_create_autocmd("LspAttach", {
                callback = function(ev)
                    local b = { buffer = ev.buf }
                    map("n", "gd", vim.lsp.buf.definition, b)
                    map("n", "gD", vim.lsp.buf.declaration, b)
                    map("n", "gr", vim.lsp.buf.references, b)
                    map("n", "K", vim.lsp.buf.hover, b)
                    map("n", "<leader>rn", vim.lsp.buf.rename, b)
                    map("n", "<leader>ca", vim.lsp.buf.code_action, b)
                    map("n", "[d", vim.diagnostic.goto_prev, b)
                    map("n", "]d", vim.diagnostic.goto_next, b)
                    map("n", "<leader>d", vim.diagnostic.open_float, b)
                end,
            })
        end,
    },

    -- Completion.
    {
        "hrsh7th/nvim-cmp",
        event = "InsertEnter",
        dependencies = {
            "hrsh7th/cmp-nvim-lsp",
            "hrsh7th/cmp-buffer",
            "hrsh7th/cmp-path",
        },
        config = function()
            local cmp = require("cmp")
            cmp.setup({
                mapping = cmp.mapping.preset.insert({
                    ["<C-Space>"] = cmp.mapping.complete(),
                    ["<C-e>"] = cmp.mapping.abort(),
                    ["<CR>"] = cmp.mapping.confirm({ select = false }),
                    ["<Tab>"] = cmp.mapping.select_next_item(),
                    ["<S-Tab>"] = cmp.mapping.select_prev_item(),
                }),
                sources = cmp.config.sources({
                    { name = "nvim_lsp" },
                    { name = "path" },
                }, {
                    { name = "buffer" },
                }),
            })
        end,
    },

    -- Treesitter. Highlight only: indent and folding cost more than they give
    -- on a slow machine. Parsers compile once with the system compiler.
    {
        "nvim-treesitter/nvim-treesitter",
        branch = "master",
        build = false,
        event = { "BufReadPost", "BufNewFile" },
        config = function()
            require("nvim-treesitter.configs").setup({
                ensure_installed = { "c", "lua", "bash", "python", "json", "markdown" },
                highlight = { enable = true },
                indent = { enable = false },
                incremental_selection = { enable = false },
                textobjects = { enable = false },
            })
        end,
    },

    -- Fuzzy finding.
    {
        "nvim-telescope/telescope.nvim",
        cmd = "Telescope",
        dependencies = { "nvim-lua/plenary.nvim" },
        config = function()
            require("telescope").setup({
                defaults = {
                    prompt_prefix = "> ",
                    selection_caret = "> ",
                    layout_strategy = "horizontal",
                    sorting_strategy = "ascending",
                    layout_config = { prompt_position = "top" },
                },
            })
            local t = function(args)
                return function()
                    require("telescope.builtin")[args]()
                end
            end
            map("n", "<leader>ff", t("find_files"), { desc = "find files" })
            map("n", "<leader>fg", t("live_grep"), { desc = "grep" })
            map("n", "<leader>fb", t("buffers"), { desc = "buffers" })
            map("n", "<leader>fh", t("help_tags"), { desc = "help" })
        end,
    },

    -- Git signs in the gutter.
    {
        "lewis6991/gitsigns.nvim",
        event = { "BufReadPre", "BufNewFile" },
        config = function()
            require("gitsigns").setup({
                signs = {
                    add = { text = "+" },
                    change = { text = "~" },
                    delete = { text = "_" },
                },
            })
        end,
    },

    -- gc / gcc comments.
    {
        "numToStr/Comment.nvim",
        event = { "BufReadPre", "BufNewFile" },
        config = function()
            require("Comment").setup()
        end,
    },

    -- Key discovery. Small, and it makes the setup feel finished.
    {
        "folke/which-key.nvim",
        event = "VeryLazy",
        config = function()
            require("which-key").setup({})
        end,
    },
}, {
    install = { missing = true },
    checker = { enabled = false },
    change_detection = { notify = false },
})

-- Start screen. A scratch buffer with the palette and the keys worth knowing.
-- Only for an interactive launch with no file argument: a headless run has no
-- UI, so `nvim --headless` and CI never see it.
local function start_screen()
    if vim.fn.argc() > 0 or #vim.api.nvim_list_uis() == 0 then
        return
    end

    local lines = {
        "",
        "  t f o p   this for old pc",
        "",
        "  space f f   find files        space f g   grep",
        "  space e     file explorer     space w     write",
        "  space b b   buffers           space q     quit",
        "",
        "  g d  definition   K  hover   space c a  code action",
        "",
        "  nvim <file> to edit, q to close this screen",
    }

    local buf = vim.api.nvim_create_buf(false, true)
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
    vim.bo[buf].modifiable = false
    vim.bo[buf].bufhidden = "wipe"
    vim.api.nvim_win_set_buf(0, buf)
    vim.api.nvim_buf_add_highlight(buf, -1, "Title", 1, 0, -1)
    for i = 3, 6 do
        vim.api.nvim_buf_add_highlight(buf, -1, "Comment", i, 0, -1)
    end
    vim.api.nvim_buf_add_highlight(buf, -1, "Comment", 8, 0, -1)
    vim.keymap.set("n", "q", ":quit<CR>", { buffer = buf, desc = "close start screen" })
end

vim.api.nvim_create_autocmd("VimEnter", { callback = start_screen })
