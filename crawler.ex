defmodule Parser do
  def parseHTML(html) do
    html
    |> String.split()
  end
end

defmodule MetaData do
  defstruct title: "", description: "", links: []
end

defmodule Cache do
  def new() do
    :ets.new(:crawler_cache, [:set, :public, :named_table])
  end

  def visited?(url) do
    case :ets.lookup(:crawler_cache, url) do
      [] -> false
      _ -> true
    end
  end

  def mark_visited(url) do
    :ets.insert(:crawler_cache, {url, true})
  end

  def clear() do
    :ets.delete_all_objects(:crawler_cache)
  end
end

defmodule Crawler do
  require Logger

  def normalize_url(base_url, href) do
    uri = URI.parse(href)
    base = URI.parse(base_url)

    cond do
      uri.scheme in ["http", "https"] ->
        href

      String.starts_with?(href, "//") ->
        "https:#{href}"

      String.starts_with?(href, "/") ->
        "#{base.scheme}://#{base.host}#{href}"

      true ->
        nil
    end
  end

  def allowed?(_url), do: true

  def crawl(url) do
    case Req.get(url, retry: false, receive_timeout: 5000) do
      {:ok, response} ->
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

        Logger.info("Crawled #{url} - title: #{title_}")
        {:ok, meta}

      {:error, reason} ->
        Logger.error("Failed to fetch #{url}: #{inspect(reason)}")
        {:error, reason}
    end
  end

  def crawl_links(links, base_url) do
    links
    |> Enum.map(&normalize_url(base_url, &1))
    |> Enum.reject(&is_nil/1)
    |> Enum.filter(&String.starts_with?(&1, ["https://www.", "http://www."]))
    |> Enum.reject(&Cache.visited?/1)
    |> Task.async_stream(
      fn x ->
        if Cache.visited?(x) do
          nil
        else
          Cache.mark_visited(x)
          Process.sleep(500)

          case Crawler.crawl(x) do
            {:ok, info} -> info
            {:error, _} -> nil
          end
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

  def crawl_recursively(url, depth \\ 3) do
    if depth == 0 or Cache.visited?(url) do
      []
    else
      if not allowed?(url) do
        Logger.info("Skipping #{url} - disallowed by robots.txt")
        []
      else
        Cache.mark_visited(url)

        case crawl(url) do
          {:ok, data} ->
            results = crawl_links(data.links, url)

            deeper =
              data.links
              |> Enum.map(&normalize_url(url, &1))
              |> Enum.reject(&is_nil/1)
              |> Enum.filter(&String.starts_with?(&1, ["https://www.", "http://www."]))
              |> Enum.reject(&Cache.visited?/1)
              |> Enum.flat_map(&crawl_recursively(&1, depth - 1))

            results ++ deeper

          {:error, _} ->
            []
        end
      end
    end
  end

  def save_results(results, filename \\ "crawl_results.json") do
    json =
      results
      |> Enum.map(&Map.from_struct/1)
      |> Jason.encode!(pretty: true)

    File.write!(filename, json)
    Logger.info("Saved #{length(results)} results to #{filename}")
  end

  def run(url, depth \\ 3) do
    Cache.new()
    Logger.info("Starting crawl at #{url} with depth #{depth}")
    results = crawl_recursively(url, depth)
    save_results(results)
    Logger.info("Crawl complete. Total pages: #{length(results)}")
    Cache.clear()
    results
  end
end
