defmodule Lens.Repo.Migrations.CreateCapturedRequests do
  use Ecto.Migration

  def change do
    create table(:captured_requests) do
      add :method, :string, null: false
      add :path, :string, null: false
      add :content_type, :string
      add :raw_body, :text
      add :parsed_body, :map
      add :headers, :map, default: %{}
      add :status_code, :integer, default: 200

      timestamps(type: :utc_datetime_usec)
    end
  end
end
