
defmodule Parser do
  def parseHTML(html) do
    html
    |>String.split()
  end

end

defmodule MetaData do
    defstruct title: "" , description: "", links: []
end


defmodule Crawler do

  def crawl(url) do

    {:ok, response} = Req.get(url)

    html = response.body


    {:ok, document} = Floki.parse_document(html)

    title_ =
      Floki.find(document, "title")
      |> Floki.text()

    description_ =
      Floki.find(document, "meta[name='description']")
      |> Floki.attribute("content")


    links_ =
      Floki.find(document, "a")
      |> Floki.attribute("href")

    meta = %MetaData{
      title: title_,
      description: description_,
      links: links_
    }

    meta
  end

  def crawl_links(links) do
    links
    |> Task.async_stream(fn x ->
      if String.starts_with?(x, ["https://www.", "http://www."]) do
        n_links = Crawler.crawl(x)
        IO.inspect(n_links)
        n_links
      else
        nil
      end
    end,
      max_concurrency: 5,
      timeout: 10_000,
      on_timeout: :kill_task
    )
    |> Enum.map(fn
      {:ok, result} -> result
      {:exit, _} -> nil
    end)
    |> Enum.reject(&is_nil/1)
  end

  def crawl_recursively(url) do

    {:ok, response} = Req.get(url)

    html = response.body


    {:ok, document} = Floki.parse_document(html)

    title_ =
      Floki.find(document, "title")
      |> Floki.text()

    description_ =
      Floki.find(document, "meta[name='description']")
      |> Floki.attribute("content")


    links_ =
      Floki.find(document, "a")
      |> Floki.attribute("href")

    meta = %MetaData{
      title: title_,
      description: description_,
      links: links_
    }

    crawl_links(links_)
  end
end
