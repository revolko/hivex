defmodule HivexWeb.ImageController do
  use HivexWeb, :controller

  alias Hivex.Workers

  action_fallback HivexWeb.FallbackController

  def index(conn, _params) do
    images = Workers.list_worker_images(conn.assigns.current_scope)
    render(conn, :index, images: images)
  end

  def show(conn, %{"id" => id}) do
    image = Workers.get_image!(conn.assigns.current_scope, id)
    render(conn, :show, image: image)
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

  def archived_import(conn, %{
        "image" =>
          %{"archived_image" => %Plug.Upload{path: archived_image_file_path}} = image_params
      }) do
    image_params = maybe_set_default_tag(image_params)

    with {:ok, image} <-
           Workers.import_image(
             conn.assigns.current_scope,
             image_params,
             archived_image_file_path
           ) do
      conn
      |> put_status(:created)
      |> render(:show, image: image)
    end
  end

  def refresh(conn, %{
        "image_id" => image_id,
        "image" => %{"archived_image" => %Plug.Upload{path: archived_image_file_path}}
      }) do
    image = Workers.get_image!(conn.assigns.current_scope, image_id)

    with {:ok, image} <- Workers.refresh_image(image, archived_image_file_path) do
      conn
      |> put_status(:accepted)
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

  def delete(conn, %{"id" => image_id}) do
    image = Workers.get_image!(conn.assigns.current_scope, image_id)

    with {:ok, %Workers.Worker.Image{}} <- Workers.delete_image(image) do
      send_resp(conn, :no_content, "")
    end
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
