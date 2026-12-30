defmodule HivexWeb.VolumeController do
  use HivexWeb, :controller

  alias Hivex.Volumes
  alias Hivex.Volumes.Volume

  action_fallback HivexWeb.FallbackController

  def index(conn, _params) do
    volumes = Volumes.list_worker_volumes(conn.assigns.current_scope)
    render(conn, :index, volumes: volumes)
  end

  def create(conn, %{"volume" => %{} = volume_params}) do
    with {:ok, %Volume{} = volume} <-
           Volumes.create_volume(conn.assigns.current_scope, volume_params) do
      conn
      |> put_status(:created)
      |> render(:show, volume: volume)
    end
  end

  def show(conn, %{"id" => id}) do
    volume = Volumes.get_volume!(conn.assigns.current_scope, id)
    render(conn, :show, volume: volume)
  end

  def delete(conn, %{"id" => id}) do
    volume = Volumes.get_volume!(conn.assigns.current_scope, id)

    with {:ok, %Volume{}} <- Volumes.delete_volume(volume) do
      send_resp(conn, :no_content, "")
    end
  end
end
