{output, exit_code} =
  System.cmd(
    "elixir",
    ["-r", "crawler.ex", "main.ex"],
    into: ""   # capture output
  )

IO.puts("---- OUTPUT ----")
IO.puts(output)

IO.puts("---- EXIT CODE ----")
IO.inspect(exit_code)
