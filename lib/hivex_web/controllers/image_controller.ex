defmodule HivexWeb.ImageController do
  use HivexWeb, :controller

  alias DockerEx.Images
  alias Hivex.Workers

  def index(conn, %{"worker_id" => worker_id}) do
    worker = Workers.get_worker!(conn.assigns.current_scope, worker_id)
    {:ok, images} = Workers.list_worker_images(conn.assigns.current_scope, worker)

    # filter named images
    images = Enum.filter(images, fn image -> length(image["RepoTags"]) != 0 end)

    render(conn, :index, images: images)
  end

  def pull(conn, %{"from_image" => from_image} = params) do
    tag = Map.get(params, "tag", "latest")
    # TODO: make it async -- it takes too long
    {:ok, _} = Images.create_image(from_image, tag: tag)

    send_resp(conn, :created, "")
  end

  def build(conn, %{"remote_url" => remote_url, "name" => name} = params) do
    tag = Map.get(params, "tag", "latest")
    # TODO: make it async -- it takes too long
    {:ok, _} = Images.build_image(remote_url, name, tag)

    send_resp(conn, :created, "")
  end
end
