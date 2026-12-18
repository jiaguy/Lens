defmodule Lens.Inspector.PayloadParserTest do
  use ExUnit.Case, async: true

  alias Lens.Inspector.PayloadParser

  describe "parse_body/2" do
    test "parses JSON object with charset parameter" do
      body = ~s({"event":"invoice.paid","amount":1999})

      assert {:ok, %{"event" => "invoice.paid", "amount" => 1999}} =
               PayloadParser.parse_body(body, "application/json; charset=utf-8")
    end

    test "parses +json vendor media types" do
      body = ~s({"ref":"refs/heads/main"})

      assert {:ok, %{"ref" => "refs/heads/main"}} =
               PayloadParser.parse_body(body, "application/vnd.github+json")
    end

    test "normalizes top-level JSON arrays and scalars into maps" do
      assert {:ok, %{"items" => [1, 2, 3]}} =
               PayloadParser.parse_body("[1, 2, 3]", "application/json")

      assert {:ok, %{"value" => true}} =
               PayloadParser.parse_body("true", "application/json")
    end

    test "returns {:error, :invalid_json} on malformed JSON" do
      assert {:error, :invalid_json} =
               PayloadParser.parse_body("{broken", "application/json")
    end

    test "parses application/x-www-form-urlencoded payloads" do
      assert {:ok, %{"event" => "checkout.done", "retry" => "1"}} =
               PayloadParser.parse_body(
                 "event=checkout.done&retry=1",
                 "application/x-www-form-urlencoded"
               )
    end

    test "returns {:ok, nil} for empty/nil bodies or non-structured content types" do
      assert {:ok, nil} = PayloadParser.parse_body("", "application/json")
      assert {:ok, nil} = PayloadParser.parse_body(nil, "application/json")
      assert {:ok, nil} = PayloadParser.parse_body("raw text", "text/plain")
      assert {:ok, nil} = PayloadParser.parse_body("raw text", nil)
    end
  end

  describe "sanitize_headers/1" do
    test "lowercases header names and redacts sensitive headers" do
      headers = [
        {"Content-Type", "application/json"},
        {"Authorization", "Bearer top-secret"},
        {"Cookie", "session_id=abc123"},
        {"X-Api-Key", "key_live_999"},
        {"X-Sender-Server", "billing-service"}
      ]

      assert PayloadParser.sanitize_headers(headers) == %{
               "content-type" => "application/json",
               "authorization" => "[REDACTED]",
               "cookie" => "[REDACTED]",
               "x-api-key" => "[REDACTED]",
               "x-sender-server" => "billing-service"
             }
    end

    test "handles map inputs and non-enumerable fallbacks" do
      assert PayloadParser.sanitize_headers(%{
               "AUTHORIZATION" => "Basic xyz",
               "Host" => "localhost:4000"
             }) ==
               %{
                 "authorization" => "[REDACTED]",
                 "host" => "localhost:4000"
               }

      assert PayloadParser.sanitize_headers(nil) == %{}
    end
  end
end
