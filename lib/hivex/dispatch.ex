defmodule Hivex.Dispatch do
  @moduledoc """
  Dispatch context.

  Handles sending messages from queen to workers over the channel.
  """

  require Logger

  alias Hivex.Workers.Worker
  alias Hivex.Workers.Worker.Image
  alias Hivex.Containers.Container
  alias Hivex.Volumes.Volume

  @doc """
  Disconnects worker from the channel

  ## Examples

      iex> send_worker_disconnect(1)
      :ok

  """
  def send_worker_disconnect(worker_id) do
    Logger.debug(
      message: "WORKER DICSONNECT",
      worker_id: worker_id
    )

    HivexWeb.Endpoint.broadcast("workers:#{worker_id}", "disconnect", %{})
  end

  @doc """
  Sends create image request.

  The images `create_type` decides the request type:
   * `build_image` if create_type == :built
   * `pull_image` if create_type == :pulled

  ## Examples

      iex> send_create_image_request(worker, image)
      :ok

  """
  def send_create_image_request(%Worker{} = worker, %Image{create_type: :built} = image) do
    send_worker_message(worker.id, "build_image", %{
      "id" => image.id,
      "name" => image.name,
      "remote_url" => image.remote_url,
      "tag" => image.tag
    })
  end

  def send_create_image_request(%Worker{} = worker, %Image{create_type: :pulled} = image) do
    send_worker_message(worker.id, "pull_image", %{
      "id" => image.id,
      "name" => image.name,
      "tag" => image.tag
    })
  end

  def send_create_image_request(
        %Worker{} = worker,
        %Image{create_type: :imported} = image,
        archived_image
      ) do
    send_worker_message(worker.id, "import_image", %{
      "id" => image.id,
      "name" => image.name,
      "tag" => image.tag,
      # inefficient -- TODO: convert to binary; but fucking works :D
      # TODO: is it possible to send a file over channel differently??
      "archived_image" => Base.encode64(archived_image)
    })
  end

  @doc """
  Sends delete image request.

  ## Examples

      iex> send_delete_image_request(worker, image)
      :ok

  """
  def send_delete_image_request(%Worker{} = worker, %Image{} = image) do
    send_worker_message(worker.id, "delete_image", %{
      "id" => image.id,
      "name" => image.name,
      "tag" => image.tag
    })
  end

  @doc """
  Sends create container request.

  ## Examples

      iex> send_create_container_request(worker, container)
      :ok
  """
  def send_create_container_request(%Worker{} = worker, %Container{} = container) do
    mounts =
      container.mounts
      |> Enum.map(fn mount ->
        %{
          "Target" => mount.target,
          "Source" => mount.volume.name,
          "Type" => "volume",
          "ReadOnly" => mount.read_only
        }
      end)

    send_worker_message(worker.id, "create_container", %{
      "id" => container.id,
      "name" => container.name,
      "image_name" => "#{container.image.name}:#{container.image.tag}",
      "container_port" => container.container_port,
      "host_port" => container.host_port,
      "proxy_port" => container.proxy_port,
      "private" => container.private,
      "mounts" => mounts,
      "env" => container.env
    })
  end

  def send_delete_container_request(%Worker{} = worker, %Container{} = container) do
    send_worker_message(worker.id, "delete_container", %{
      "id" => container.id,
      "name" => container.name
    })
  end

  @doc """
  Sends create volume request.

  ## Examples

      iex> send_create_volume_request(worker, container)
      :ok
  """
  def send_create_volume_request(%Worker{} = worker, %Volume{} = volume) do
    send_worker_message(worker.id, "create_volume", %{
      "id" => volume.id,
      "name" => volume.name
    })
  end

  @doc """
  Sends delete volume request.

  ## Examples

      iex> send_delete_volume_request(worker, container)
      :ok
  """
  def send_delete_volume_request(%Worker{} = worker, %Volume{} = volume) do
    send_worker_message(worker.id, "delete_volume", %{
      "id" => volume.id,
      "name" => volume.name
    })
  end

  defp send_worker_message(worker_id, event, message) do
    Logger.debug(
      message: "WORKER MESSAGE",
      worker_id: worker_id,
      event: event,
      message: message
    )

    HivexWeb.Endpoint.broadcast("hive:#{worker_id}", event, message)
  end
end
