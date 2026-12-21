defmodule Lens.Inspector.CapturePlug do
  @moduledoc """
  Custom plug used in Phoenix endpoint/router/pipeline for reading
  raw requests, parsing, and capturing to db
  """

  import Plug.Conn
  require Logger

  alias Lens.Inspector
  alias Lens.Inspector.PayloadParser

  @max_payload_size 1_048_576

  @behaviour Plug

  @impl Plug
  @spec init(keyword()) :: any()
  def init(opts), do: Keyword.get(opts, :tag, "default")

  # assigns is for storing data to be accessed during the current request,
  # session is for storing data to be accessed in subsequent requests
  @impl Plug
  def call(conn, _opts) do
    start_time = System.monotonic_time()

    headers =
      conn.req_headers
      |> headers_to_map()
      |> PayloadParser.sanitize_headers()

    content_type =
      conn
      |> get_req_header("content-type")
      |> List.first()

    conn = ensure_raw_body_cached(conn)
    raw_body = extract_raw_body(conn.private[:reversed_raw_body])
    truncated? = conn.private[:raw_body_truncated] == true

    parsed_body =
      if truncated? do
        nil
      else
        case PayloadParser.parse_body(raw_body, content_type) do
          {:ok, parsed} ->
            parsed

          {:error, reason} ->
            Logger.warning(
              "Failed to parse request body",
              reason: inspect(reason),
              method: conn.method,
              path: conn.request_path,
              content_type: content_type
            )

            nil
        end
      end

    attrs = %{
      method: conn.method,
      path: conn.request_path,
      headers: headers,
      content_type: content_type,
      raw_body: raw_body,
      parsed_body: parsed_body
    }

    captured_request =
      case Inspector.create_captured_request(attrs) do
        {:ok, captured} ->
          Logger.debug(
            "Captured request",
            id: captured.id,
            method: captured.method,
            path: captured.path
          )

          captured

        {:error, changeset} ->
          Logger.error(
            "Failed to persist captured request",
            method: conn.method,
            path: conn.request_path,
            errors: inspect(changeset.errors)
          )

          nil
      end

    duration = System.monotonic_time() - start_time

    :telemetry.execute(
      [:lens, :capture_plug, :stop],
      %{duration: duration, byte_size: byte_size(raw_body)},
      %{
        method: conn.method,
        path: conn.request_path,
        truncated: truncated?,
        persisted: not is_nil(captured_request)
      }
    )

    assign(conn, :captured_request, captured_request)
  end

  # reduces duplicate headers
  defp headers_to_map(req_headers) do
    Enum.reduce(req_headers, %{}, fn {k, v}, acc ->
      Map.update(acc, k, v, &(&1 <> ", " <> v))
    end)
  end

  defp ensure_raw_body_cached(%{private: %{reversed_raw_body: list}} = conn) when is_list(list) do
    conn
  end

  defp ensure_raw_body_cached(conn) do
    drain_raw_body(conn, [], @max_payload_size)
  end

  defp drain_raw_body(conn, opts, max_bytes, bytes_read \\ 0) do
    remaining = max(max_bytes - bytes_read, 0)
    read_opts = Keyword.put_new(opts, :length, min(remaining, 1_048_576))

    case LensWeb.RawBodyReader.read_body(conn, read_opts) do
      {:ok, _chunk, conn} ->
        conn

      {:more, chunk, conn} ->
        new_total = bytes_read + byte_size(chunk)

        if new_total >= max_bytes do
          put_private(conn, :raw_body_truncated, true)
        else
          drain_raw_body(conn, opts, max_bytes, new_total)
        end

      {:error, reason} ->
        Logger.warning("Failed reading raw request body", reason: inspect(reason))
        conn
    end
  end

  defp extract_raw_body(nil), do: ""

  defp extract_raw_body(chunks) when is_list(chunks) do
    chunks |> Enum.reverse() |> IO.iodata_to_binary()
  end
end
