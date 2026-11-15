defmodule HivexWeb.ImageController do
  use HivexWeb, :controller

  alias Hivex.Workers

  action_fallback HivexWeb.FallbackController
  plug :assign_worker_scope when action in [:index, :pull, :build]

  def index(conn, _params) do
    images = Workers.list_worker_images(conn.assigns.current_scope)
    render(conn, :index, images: images)
  end

  def pull(conn, %{"image" => %{} = image_params}) do
    image_params = maybe_set_default_tag(image_params)

    with {:ok, image} <- Workers.pull_image(conn.assigns.current_scope, image_params) do
      conn
      |> put_status(:created)
      |> render(:show, image: image)
    end
  end

  def build(conn, %{"image" => %{} = image_params}) do
    image_params = maybe_set_default_tag(image_params)

    with {:ok, image} <- Workers.build_image(conn.assigns.current_scope, image_params) do
      conn
      |> put_status(:created)
      |> render(:show, image: image)
    end
  end

  def refresh(conn, %{"image_id" => image_id}) do
    image = Workers.get_image!(conn.assigns.current_scope, image_id)

    with {:ok, image} <- Workers.refresh_image(image) do
      conn
      |> put_status(:accepted)
      |> render(:show, image: image)
    end
  end

  defp assign_worker_scope(conn, _opts) do
    %{"worker_id" => worker_id} = conn.params

    assign(
      conn,
      :current_scope,
      Hivex.Workers.scope_worker!(conn.assigns.current_scope, worker_id)
    )
  end

  defp maybe_set_default_tag(image_params) do
    Map.update(image_params, "tag", "latest", fn tag ->
      case tag do
        nil -> "latest"
        tag -> tag
      end
    end)
  end
end
