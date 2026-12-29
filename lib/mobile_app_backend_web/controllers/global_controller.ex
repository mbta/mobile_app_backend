defmodule MobileAppBackendWeb.GlobalController do
  use MobileAppBackendWeb, :controller
  alias MobileAppBackend.GlobalDataCache

  def show(conn, _params) do
    # all_stops is large and only used by the server
    global_data = GlobalDataCache.get_data() |> Map.delete(:all_stops)

    json(conn, global_data)
  end
end
