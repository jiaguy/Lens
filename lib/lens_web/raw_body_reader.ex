defmodule LensWeb.RawBodyReader do
  @doc """
  Custom body reader for `Plug.Parsers` and `CapturePlug` that caches raw chunks
  in reverse order while enforcing a single payload size cap.
  """

  @max_payload_size 1_048_576

  @spec read_body(Plug.Conn.t(), keyword()) ::
          {:ok, binary(), Plug.Conn.t()}
          | {:more, binary(), Plug.Conn.t()}
          | {:error, term()}
  def read_body(conn, opts) do
    bytes_read = conn.private[:raw_body_bytes_read] || 0
    remaining = max(@max_payload_size - bytes_read, 0)

    # Read up to remaining + 1 so a 1 byte overflow triggers truncation detection
    read_opts =
      opts
      |> Keyword.put_new(:length, remaining + 1)
      |> Keyword.put_new(:read_length, min(remaining + 1, 1_048_576))

    case Plug.Conn.read_body(conn, read_opts) do
      {:ok, body, conn} ->
        {:ok, body, cache_body(conn, body, bytes_read)}

      # if payload is larger than chunk lengths (8MB default)
      # Plug.Parsers calls read_body repeatedly if receives :more
      {:more, body, conn} ->
        new_total = bytes_read + byte_size(body)
        truncated? = new_total > @max_payload_size

        updated_conn =
          conn
          |> cache_body(body, bytes_read)
          |> maybe_mark_truncated(truncated?)

        {:more, body, updated_conn}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp cache_body(conn, body, prev_bytes) do
    existing = conn.private[:reversed_raw_body] || []

    conn
    |> Plug.Conn.put_private(:reversed_raw_body, [body | existing])
    |> Plug.Conn.put_private(:raw_body_bytes_read, prev_bytes + byte_size(body))
  end

  defp maybe_mark_truncated(conn, true),
    do: Plug.Conn.put_private(conn, :raw_body_truncated, true)

  defp maybe_mark_truncated(conn, false), do: conn
end
