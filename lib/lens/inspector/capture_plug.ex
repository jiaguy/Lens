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
      |> Map.new()
      |> PayloadParser.sanitize_headers()

    content_type =
      conn
      |> get_req_header("content-type")
      |> List.first()

    {raw_body, truncated?} = extract_raw_body(conn.private[:reversed_raw_body])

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

  defp extract_raw_body(nil), do: {"", false}

  defp extract_raw_body(chunks) when is_list(chunks) do
    full_binary = chunks |> Enum.reverse() |> IO.iodata_to_binary()

    if byte_size(full_binary) > @max_payload_size do
      {binary_part(full_binary, 0, @max_payload_size), true}
    else
      {full_binary, false}
    end
  end
end
