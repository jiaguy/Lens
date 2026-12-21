defmodule RawBodyReaderTest do
  use ExUnit.Case, async: true
  import Plug.Conn
  alias LensWeb.RawBodyReader

  describe "read_body/2" do
    test "valid body saves reversed raw body in conn.private" do
      conn =
        Plug.Test.conn(:post, "/webhooks/test", ~s({"event":"good"}))
        |> put_req_header("content-type", "application/json")
        |> put_req_header("x-signature", "abc123")

      expected_raw_body = "{\"event\":\"good\"}"

      assert {:ok, raw_body, %Plug.Conn{} = updated_conn} = RawBodyReader.read_body(conn, [])
      assert raw_body == expected_raw_body
      assert updated_conn.private[:reversed_raw_body] == [expected_raw_body]
    end

    # invaid JSON will be rejected by Plug.Parsers after custom body parser is run
    test "caches raw bytes even when the JSON body is invalid" do
      conn =
        Plug.Test.conn(:post, "/webhooks/test", ~s({"event":"bad}))
        |> put_req_header("content-type", "application/json")
        |> put_req_header("x-signature", "abc123")

      invalid_raw_body = "{\"event\":\"bad}"

      assert {:ok, raw_body, %Plug.Conn{} = updated_conn} = RawBodyReader.read_body(conn, [])
      assert raw_body == invalid_raw_body
      assert updated_conn.private[:reversed_raw_body] == [invalid_raw_body]
    end
  end

  test "Plug.Parsers raises ParseError on invalid JSON" do
    conn =
      Plug.Test.conn(:post, "/webhooks/test", ~s({"event": bad}))
      |> put_req_header("content-type", "application/json")

    opts =
      Plug.Parsers.init(
        parsers: [:json],
        json_decoder: Jason,
        body_reader: {RawBodyReader, :read_body, []}
      )

    assert_raise Plug.Parsers.ParseError, fn ->
      Plug.Parsers.call(conn, opts)
    end
  end
end
