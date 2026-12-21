defmodule LensWeb.WebhookController do
  @moduledoc """
  Minimal webhook handler acknowledges receipt of http requests.
  """
  use LensWeb, :controller

  def ingest(conn, _params) do
    captured_id =
      case conn.assigns[:captured_request] do
        %{id: id} -> id
        _ -> nil
      end

    conn
    |> put_status(:accepted)
    |> json(%{status: "captured", id: captured_id})
  end
end
