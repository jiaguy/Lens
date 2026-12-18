defmodule Lens.Inspector do
  @moduledoc """
  Context module for capturing, querying, and inspecting incoming HTTP
  requests and webhooks.
  """

  import Ecto.Query, warn: false

  alias Lens.Inspector.CapturedRequest
  alias Lens.Repo

  @doc """
  Creates and persists a captured request from an attribute map.
  """
  @spec create_captured_request(map()) ::
          {:ok, CapturedRequest.t()} | {:error, Ecto.Changeset.t()}
  def create_captured_request(attrs) when is_map(attrs) do
    attrs
    # validate first before inserting
    |> CapturedRequest.changeset()
    |> Repo.insert()
  end

  @doc """
  Lists captured requests ordered from newest to oldest.
  """
  @spec list_captured_requests() :: [CapturedRequest.t()]
  def list_captured_requests do
    CapturedRequest
    |> order_by([r], desc: r.inserted_at, desc: r.id)
    |> Repo.all()
  end

  @doc """
  Fetches a single captured request by ID, returning `nil` if not found.
  """
  @spec get_captured_request(integer() | String.t()) :: CapturedRequest.t() | nil
  def get_captured_request(id) do
    Repo.get(CapturedRequest, id)
  end

  @doc """
  Fetches a single captured request by ID, raising `Ecto.NoResultsError`
  if not found.
  """
  @spec get_captured_request!(integer() | String.t()) :: CapturedRequest.t()
  def get_captured_request!(id) do
    Repo.get!(CapturedRequest, id)
  end
end
