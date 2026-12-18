defmodule LensWeb.PageController do
  use LensWeb, :controller

  def home(conn, _params) do
    render(conn, :home)
  end
end
