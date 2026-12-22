defmodule Lens.Inspector.CapturedRequest do
  @moduledoc """
  Defines the CapturedRequest schema so incoming webhooks/requests
  can be persisted to PostgreSQL db
  """

  use Ecto.Schema
  import Ecto.Changeset

  # shorthand for Lens.Inspector.CapturedRequest{}
  # CapturedRequest.t() vs
  # CapturedRequest.captured_request()
  @type t :: %__MODULE__{}

  schema "captured_requests" do
    field :method, :string
    field :path, :string
    field :content_type, :string
    field :raw_body, :string
    field :parsed_body, :map
    field :headers, :map, default: %{}
    field :status_code, :integer, default: 200
    field :truncated, :boolean, default: false
    field :bytes_read, :integer, default: 0

    timestamps(type: :utc_datetime_usec)
  end

  # validates entry but does not touch db
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  # first arg defaults empty CapturedRequest struct if not passed in
  # second arg eg %{"method" => "POST", "path" => "/webhooks"}
  def changeset(captured_request \\ %__MODULE__{}, attrs) do
    captured_request
    |> cast(attrs, [
      :method,
      :path,
      :content_type,
      :raw_body,
      :parsed_body,
      :headers,
      :status_code,
      :truncated,
      :bytes_read
    ])
    |> validate_required([:method, :path])
  end
end
