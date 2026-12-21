defmodule Lens.InspectorTest do
  use Lens.DataCase, async: true

  alias Lens.Inspector
  alias Lens.Inspector.CapturedRequest

  describe "captured requests" do
    test "create_captured_request/1 inserts a valid request" do
      attrs = %{
        method: "POST",
        path: "/webhooks/stripe",
        content_type: "application/json",
        raw_body: ~s({"event":"invoice.paid"}),
        parsed_body: %{"event" => "invoice.paid"},
        headers: %{"content-type" => "application/json"},
        status_code: 200
      }

      assert {:ok, %CapturedRequest{} = req} = Inspector.create_captured_request(attrs)
      assert req.id
      assert req.method == "POST"
      assert req.path == "/webhooks/stripe"
      assert req.parsed_body == %{"event" => "invoice.paid"}
    end

    test "create_captured_request/1 returns changeset error on missing required fields" do
      assert {:error, %Ecto.Changeset{} = changeset} = Inspector.create_captured_request(%{})
      assert %{method: ["can't be blank"], path: ["can't be blank"]} = errors_on(changeset)
    end

    test "get_captured_request!/1 returns the record and raises on missing id" do
      {:ok, req} = Inspector.create_captured_request(%{method: "GET", path: "/health"})

      assert Inspector.get_captured_request!(req.id).id == req.id

      assert_raise Ecto.NoResultsError, fn ->
        Inspector.get_captured_request!(req.id + 999_999)
      end
    end

    test "list_captured_requests/0 returns captured requests" do
      {:ok, first} = Inspector.create_captured_request(%{method: "POST", path: "/one"})
      {:ok, second} = Inspector.create_captured_request(%{method: "POST", path: "/two"})

      ids = Inspector.list_captured_requests() |> Enum.map(& &1.id)
      assert first.id in ids
      assert second.id in ids
    end
  end
end
