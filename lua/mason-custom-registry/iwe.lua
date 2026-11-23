return {
  name = "iwe",
  description = "Integrated Writing Environment LSP (iwes)",
  homepage = "https://github.com/iwe-org/iwe",
  licenses = { "Apache-2.0" },
  languages = { "Markdown" },
  categories = { "LSP" },
  source = {
    id = "pkg:cargo/iwe@0.35.0",
  },
  bin = {
    iwe = "cargo:iwe",
  },
}
