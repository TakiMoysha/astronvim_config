return {
  name = "iwes",
  description = "Integrated Writing Environment LSP (iwes)",
  homepage = "https://github.com/iwe-org/iwe",
  licenses = { "Apache-2.0" },
  languages = { "Markdown" },
  categories = { "LSP" },
  source = {
    id = "pkg:cargo/iwes@0.35.0",
  },
  bin = {
    iwes = "cargo:iwes",
  },
}
