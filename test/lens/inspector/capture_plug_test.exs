defmodule Lens.Inspector.CapturePlugTest do
  use Lens.DataCase

  import Plug.Conn

  alias Lens.Inspector.CapturePlug
  alias Lens.Inspector.CapturedRequest

  defp parser_opts do
    Plug.Parsers.init(
      parsers: [:json],
      json_decoder: Jason,
      body_reader: {LensWeb.RawBodyReader, :read_body, []}
    )
  end

  defp test_good_conn do
    conn =
      Plug.Test.conn(:post, "/webhooks/test", ~s({"event":"good"}))
      |> put_req_header("content-type", "application/json")
      |> put_req_header("x-signature", "abc123")
      |> Plug.Parsers.call(parser_opts())
  end

  defp test_bad_conn do
    conn =
      Plug.Test.conn(:post, "/webhooks/test", ~s({"event": bad}))
      |> put_req_header("content-type", "application/json")
      |> put_req_header("x-signature", "abc123")
      |> put_private(:reversed_raw_body, [~s({"event": bad})])
  end

  describe "call/2" do
    test "valid JSON is captured and CapturedRequest put in assigns" do
      result_conn = CapturePlug.call(test_good_conn(), [])

      assert %CapturedRequest{} = captured = result_conn.assigns[:captured_request]
      assert captured.method == "POST"
      assert captured.path == "/webhooks/test"
      assert captured.raw_body == ~s({"event":"good"})
      assert captured.parsed_body == %{"event" => "good"}
      assert captured.headers["x-signature"] == "abc123"
    end

    test "invalid JSON sets parsed_body to nil and preserves raw_body" do
      result_conn = CapturePlug.call(test_bad_conn(), [])
      assert %CapturedRequest{} = captured = result_conn.assigns[:captured_request]
      assert captured.raw_body == ~s({"event": bad})
      assert is_nil(captured.parsed_body)
    end
  end
end
