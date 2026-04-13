Mix.install([
  {:req, "~> 0.4"},
  {:floki, "~> 0.36"}
])

info = Crawler.crawl_recursively("https://tailz.in")

IO.inspect(info)
# Crawler.crawl_links(links)
