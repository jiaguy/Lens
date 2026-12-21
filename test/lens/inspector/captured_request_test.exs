defmodule Lens.Inspector.CapturedRequestTest do
  use Lens.DataCase, async: true

  alias Lens.Inspector.CapturedRequest

  describe "changeset/2" do
    test "is valid with required fields and applies defaults" do
      changeset = CapturedRequest.changeset(%{method: "POST", path: "/webhooks/test"})

      assert changeset.valid?
      assert Ecto.Changeset.get_field(changeset, :headers) == %{}
      assert Ecto.Changeset.get_field(changeset, :status_code) == 200
    end

    test "is invalid when method or path is missing" do
      changeset = CapturedRequest.changeset(%{})

      refute changeset.valid?
      assert %{method: ["can't be blank"], path: ["can't be blank"]} = errors_on(changeset)
    end

    test "casts payload fields including nested maps" do
      attrs = %{
        method: "POST",
        path: "/webhooks/stripe",
        content_type: "application/json",
        raw_body: ~s({"event":"payment_intent.succeeded"}),
        parsed_body: %{"event" => "payment_intent.succeeded"},
        headers: %{"content-type" => "application/json"},
        status_code: 202
      }

      changeset = CapturedRequest.changeset(attrs)
      assert changeset.valid?

      {:ok, record} = Repo.insert(changeset)
      assert record.id
      assert record.parsed_body == %{"event" => "payment_intent.succeeded"}
      assert record.status_code == 202
    end
  end
end
