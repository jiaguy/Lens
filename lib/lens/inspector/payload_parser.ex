defmodule Lens.Inspector.PayloadParser do
  @moduledoc """
  Parses incoming request payloads and normalizes/redacts request headers
  using pattern matching, guard clauses, and pipe chains.
  """

  @sensitive_headers MapSet.new([
                       "authorization",
                       "cookie",
                       "set-cookie",
                       "x-api-key",
                       "x-auth-token"
                     ])

  @doc """
  Parses a request body binary based on `content_type`.

  Returns:
  - `{:ok, map}` for JSON objects, form-urlencoded data, or normalized values
  - `{:ok, nil}` when empty/missing or when no structured parser applies
  - `{:error, :invalid_json}` when JSON decoding fails
  """
  @spec parse_body(String.t() | nil, String.t() | nil) ::
          {:ok, map() | nil} | {:error, :invalid_json}
  def parse_body(body, _content_type) when body in [nil, ""], do: {:ok, nil}

  def parse_body(body, content_type) when is_binary(body) and is_binary(content_type) do
    media_type =
      content_type
      |> String.split(";", parts: 2)
      |> hd()
      |> String.trim()
      |> String.downcase()

    parse_by_media_type(body, media_type)
  end

  def parse_body(body, _content_type) when is_binary(body), do: {:ok, nil}

  defp parse_by_media_type(body, "application/json") do
    decode_json(body)
  end

  defp parse_by_media_type(body, "application/x-www-form-urlencoded") do
    {:ok, URI.decode_query(body)}
  end

  defp parse_by_media_type(body, "application/" <> subtype) do
    if String.ends_with?(subtype, "+json") do
      decode_json(body)
    else
      {:ok, nil}
    end
  end

  defp parse_by_media_type(_body, _other), do: {:ok, nil}

  defp decode_json(body) do
    # Jason.decode/1 already converts nested JSON objects and arrays recursively
    # into nested Elixir maps and lists
    # Need to check top level for consistency for later use
    case Jason.decode(body) do
      {:ok, %{} = decoded} -> {:ok, decoded}
      {:ok, decoded} when is_list(decoded) -> {:ok, %{"items" => decoded}}
      {:ok, scalar} -> {:ok, %{"value" => scalar}}
      {:error, _reason} -> {:error, :invalid_json}
    end
  end

  @doc """
  Normalizes header keys to lowercase and redacts sensitive header values.
  Accepts a map or a list of `{key, value}` pairs.
  """
  @spec sanitize_headers(map() | list()) :: map()
  def sanitize_headers(headers) when is_map(headers) do
    headers
    |> Enum.map(fn {key, value} -> {String.downcase(to_string(key)), value} end)
    |> sanitize_headers()
  end

  def sanitize_headers(headers) when is_list(headers) do
    Map.new(headers, fn {key, value} ->
      normalized_key = key |> to_string() |> String.downcase()

      redacted_value =
        if MapSet.member?(@sensitive_headers, normalized_key) do
          "[REDACTED]"
        else
          value
        end

      {normalized_key, redacted_value}
    end)
  end

  def sanitize_headers(_other), do: %{}
end
