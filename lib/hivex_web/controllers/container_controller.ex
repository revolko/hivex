defmodule HivexWeb.ContainerController do
  use HivexWeb, :controller

  alias Hivex.Workers
  alias Hivex.Containers, as: DbContainers
  alias Hivex.Containers.Container, as: DbContainer

  action_fallback HivexWeb.FallbackController

  def index(conn, _params) do
    containers = Workers.list_worker_containers(conn.assigns.current_scope)
    render(conn, :index, containers: containers)
  end

  def create(conn, %{"container" => %{} = container_params}) do
    with {:ok, container} <-
           Workers.create_container(conn.assigns.current_scope, container_params) do
      conn
      |> put_status(:created)
      |> render(:show, container: container)
    end
  end

  def show(conn, %{"id" => id}) do
    container = DbContainers.get_container!(conn.assigns.current_scope, id)
    render(conn, :show, container: container)
  end

  def delete(conn, %{"id" => id}) do
    container = DbContainers.get_container!(conn.assigns.current_scope, id)

    with {:ok, %DbContainer{}} <- DbContainers.delete_container(container) do
      send_resp(conn, :no_content, "")
    end
  end
end
