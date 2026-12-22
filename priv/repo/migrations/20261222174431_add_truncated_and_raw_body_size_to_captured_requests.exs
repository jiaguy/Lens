defmodule Lens.Repo.Migrations.AddTruncatedAndRawBodySizeToCapturedRequests do
  use Ecto.Migration

  def change do
    alter table(:captured_requests) do
      add :truncated, :boolean, default: false, null: false
      add :raw_byte_size, :integer, default: 0
    end
  end
end
