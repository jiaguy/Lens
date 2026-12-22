defmodule Lens.Repo.Migrations.RenameRawByteSizeToBytesRead do
  use Ecto.Migration

  def change do
    rename table(:captured_requests), :raw_byte_size, to: :bytes_read
  end
end
