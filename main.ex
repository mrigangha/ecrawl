Mix.install([
  {:req, "~> 0.4"},
  {:floki, "~> 0.36"},
  {:jason, "~> 1.4"}
])

Crawler.run("https://tailz.in", 2)
