defmodule LensWeb.RawBodyReader do
  @doc """
  Custom body reader via `Plug.Conn.read_body/2` and caches them in `conn.private[:raw_body]`.
  """
  def read_body(conn, opts) do
    case Plug.Conn.read_body(conn, opts) do
      {:ok, body, conn} ->
        {:ok, body, cache_body(conn, body)}

      # if payload is larger than chunk lengths (8MB default)
      # Plug.Parsers calls read_body repeatedly if receives :more
      {:more, body, conn} ->
        {:more, body, cache_body(conn, body)}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp cache_body(conn, body) do
    existing = conn.private[:reversed_raw_body] || []
    # saves large payloads in reverse using fast list prepending
    # will need to reverse to read raw body later/
    updated_conn = Plug.Conn.put_private(conn, :reversed_raw_body, [body | existing])
    updated_conn
  end
end
