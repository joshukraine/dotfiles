-- Extend neotest with minitest adapter for Rails projects.
-- LazyVim's lang.ruby extra already provides neotest-rspec.
-- LazyVim's lang.python extra already provides neotest-python.

return {
  {
    "nvim-neotest/neotest",
    dependencies = {
      "zidhuss/neotest-minitest",
    },
    opts = {
      adapters = {
        ["neotest-minitest"] = {
          test_cmd = function()
            return {
              "bundle",
              "exec",
              "rails",
              "test",
            }
          end,
        },
      },
    },
  },
}
