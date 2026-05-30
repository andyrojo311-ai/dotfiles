-- ============================================
--  init.lua — config de nvim por andyeox
-- ============================================

-- ── opciones básicas ─────────────────────────
vim.opt.number = true           -- números de línea
vim.opt.relativenumber = true   -- números relativos (útil para saltar con 5j, 10k, etc)
vim.opt.mouse = "a"             -- mouse activado en todos los modos
vim.opt.tabstop = 2             -- tab = 2 espacios
vim.opt.shiftwidth = 2          -- indentación = 2 espacios
vim.opt.expandtab = true        -- convierte tabs en espacios
vim.opt.ignorecase = true       -- búsqueda ignora mayúsculas
vim.opt.smartcase = true        -- ...a menos que escribas una mayúscula
vim.opt.clipboard = "unnamedplus" -- comparte clipboard con el sistema (Ctrl+C afuera, p adentro)
vim.opt.wrap = false            -- líneas largas no se doblan
vim.opt.scrolloff = 8           -- mantiene 8 líneas de margen al hacer scroll
vim.opt.signcolumn = "yes"      -- columna para íconos de errores/git (evita que el texto brinque)
vim.opt.termguicolors = true    -- colores completos en terminal

-- ── leader key ───────────────────────────────
vim.g.mapleader = " "           -- Space como leader (tu tecla especial)

-- ── keymaps ──────────────────────────────────
local map = vim.keymap.set

-- salir de insert mode con jk (sin estirar el dedo al Escape)
map("i", "jk", "<Esc>", { desc = "salir de insert mode" })

-- guardar y salir rápido
map("n", "<leader>w", ":w<CR>",  { desc = "guardar" })
map("n", "<leader>wq", ":wq<CR>", { desc = "guardar y salir" })
map("n", "<leader>q", ":q<CR>",  { desc = "salir" })
map("n", "<leader>Q", ":q!<CR>", { desc = "salir sin guardar" })

-- abrir este archivo rápido
map("n", "<leader>e", ":e ~/.config/nvim/init.lua<CR>", { desc = "editar init.lua" })

-- navegar entre splits con Ctrl + hjkl
map("n", "<C-h>", "<C-w>h", { desc = "ir a split izquierda" })
map("n", "<C-j>", "<C-w>j", { desc = "ir a split abajo" })
map("n", "<C-k>", "<C-w>k", { desc = "ir a split arriba" })
map("n", "<C-l>", "<C-w>l", { desc = "ir a split derecha" })

-- mover líneas seleccionadas arriba/abajo en visual mode
map("v", "J", ":m '>+1<CR>gv=gv", { desc = "mover selección abajo" })
map("v", "K", ":m '<-2<CR>gv=gv", { desc = "mover selección arriba" })

-- limpiar el highlight de búsqueda con Escape
map("n", "<Esc>", ":nohlsearch<CR>", { desc = "limpiar búsqueda" })

-- ── plugin manager: lazy.nvim ────────────────
local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not vim.loop.fs_stat(lazypath) then
  vim.fn.system({
    "git", "clone", "--filter=blob:none",
    "https://github.com/folke/lazy.nvim.git",
    "--branch=stable",
    lazypath,
  })
end
vim.opt.rtp:prepend(lazypath)

vim.cmd.colorscheme("default")
vim.opt.background = "dark"

-- ── plugins ───────────────────────────────────
require("lazy").setup({

  

  -- file explorer lateral (como VSCode)
  {
    "nvim-neo-tree/neo-tree.nvim",
    branch = "v3.x",
    dependencies = {
      "nvim-lua/plenary.nvim",
      "nvim-tree/nvim-web-devicons",
      "MunifTanjim/nui.nvim",
    },
    config = function()
      -- abrir/cerrar el explorador con Space+t
      map("n", "<leader>t", ":Neotree toggle<CR>", { desc = "toggle file explorer" })
    end,
  },

  -- búsqueda de archivos y texto (muy poderoso)
  {
    "nvim-telescope/telescope.nvim",
    dependencies = { "nvim-lua/plenary.nvim" },
    config = function()
      local builtin = require("telescope.builtin")
      map("n", "<leader>ff", builtin.find_files,  { desc = "buscar archivos" })
      map("n", "<leader>fg", builtin.live_grep,   { desc = "buscar texto en proyecto" })
      map("n", "<leader>fb", builtin.buffers,     { desc = "ver buffers abiertos" })
    end,
  },

  -- statusline informativa abajo del editor
  {
    "nvim-lualine/lualine.nvim",
    dependencies = { "nvim-tree/nvim-web-devicons" },
    config = function()
        require("lualine").setup({ options = { theme = "auto" } })
    end,
  },

  })
