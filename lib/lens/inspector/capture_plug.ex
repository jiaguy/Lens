defmodule Lens.Inspector.CapturePlug do
  @moduledoc """
  Custom plug used in Phoenix endpoint/router/pipeline for reading
  raw requests, parsing, and capturing to db
  """

  import Plug.Conn
  require Logger
  alias Lens.Inspector
  alias Lens.Inspector.PayloadParser


  @behaviour Plug

  @impl Plug
  @spec init(keyword()) :: any()
  def init(opts) do
    Keyword.get(opts, :tag, "default")
  end

  # assigns is for storing data to be accessed during the current request,
  # session is for storing data to be accessed in subsequent requests

  @impl Plug
  def call(conn, _opts) do
    headers =
      conn.req_headers
      |> Map.new()
      |> PayloadParser.sanitize_headers()

    content_type =
      conn
      |> get_req_header("content-type")
      |> List.first()

    raw_body=
      case conn.private[:reversed_raw_body] do
        nil -> ""
        value ->
          value
          |> Enum.reverse()
          |> IO.iodata_to_binary()
      end


    parsed_body =
      case PayloadParser.parse_body(raw_body, content_type) do
        {:ok, parsed_body} -> parsed_body
        {:error, reason} ->
          Logger.warning(
            "Failed to parse request body. Reason=#{reason} method=#{conn.method} path=#{conn.request_path} content_type=#{content_type}"
          )
          nil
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
          Logger.debug("Captured request id=#{captured.id} method=#{captured.method} path=#{captured.path}")

          captured
        {:error, changeset} ->
          Logger.error(
            "Failed to persist captured request method=#{conn.method} path=#{conn.request_path} errors=#{inspect(changeset.errors)}"
          )

          nil
      end

    conn
    |> assign(:captured_request, captured_request)
  end

end
