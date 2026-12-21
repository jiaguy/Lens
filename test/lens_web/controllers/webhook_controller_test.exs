defmodule LensWeb.WebhookControllerTest do
  use LensWeb.ConnCase, async: true

  alias Lens.Inspector

  test "POST /webhooks/stripe captures raw and parsed JSON", %{conn: conn} do
    payload = ~s({"type":"invoice.paid","id":"evt_123"})

    conn =
      conn
      |> put_req_header("content-type", "application/json")
      |> put_req_header("x-signature", "sig_test")
      |> post("/webhooks/stripe", payload)

    assert %{"status" => "captured", "id" => id} = json_response(conn, 202)
    assert is_integer(id)

    record = Inspector.get_captured_request!(id)
    assert record.method == "POST"
    assert record.path == "/webhooks/stripe"
    assert record.raw_body == payload
    assert record.parsed_body == %{"type" => "invoice.paid", "id" => "evt_123"}
    assert record.headers["x-signature"] == "sig_test"
  end

  test "invalid JSON POST /webhooks/stripe returns 400 and ParseError", %{conn: conn} do
    payload = ~s({"type":"invoice.paid","id":"evt_123})

    conn =
      conn
      |> put_req_header("content-type", "application/json")
      |> put_req_header("x-signature", "sig_test")
      |> post("/webhooks/stripe", payload)

    assert %{"status" => "captured", "id" => id} = json_response(conn, 202)
    assert is_integer(id)

    record = Inspector.get_captured_request!(id)
    assert record.method == "POST"
    assert record.path == "/webhooks/stripe"
    assert record.raw_body == payload
    assert record.parsed_body == nil
    assert record.headers["x-signature"] == "sig_test"
  end
end
