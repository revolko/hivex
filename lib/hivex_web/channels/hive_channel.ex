defmodule HivexWeb.HiveChannel do
  use HivexWeb, :channel

  require Logger

  alias Hivex.Workers
  alias Hivex.Containers
  alias Hivex.Volumes

  @impl true
  def join("hive:" <> worker_id, _payload, socket) do
    if authorized?(worker_id, socket) do
      {:ok, socket}
    else
      {:error, %{reason: "unauthorized"}}
    end
  end

  @impl true
  def handle_in("delete_" <> _ = event, %{"id" => id, "status" => "ok"}, socket) do
    Logger.info(
      message: "Received reply from the worker",
      event: event,
      worker_id: socket.assigns.current_scope.worker.id,
      status: "ok",
      id: id
    )

    {:noreply, socket}
  end

  @impl true
  def handle_in("delete_" <> _ = event, %{"id" => id, "status" => status}, socket) do
    Logger.error(
      message: "Received reply from the worker",
      event: event,
      worker_id: socket.assigns.current_scope.worker.id,
      status: status,
      id: id
    )

    {:noreply, socket}
  end

  @impl true
  def handle_in("create_volume" = event, %{"id" => id, "status" => status}, socket) do
    Logger.info(
      message: "Received reply from the worker",
      event: event,
      worker_id: socket.assigns.current_scope.worker.id,
      status: status,
      id: id
    )

    case Volumes.get_volume(socket.assigns.current_scope, id) do
      nil ->
        Logger.error(
          message: "Failed to update the volume status",
          reason: "Volume (ID=#{id}) not found"
        )

      volume ->
        case Volumes.update_volume_status(volume, status) do
          {:ok, volume} ->
            Logger.debug(message: "Volume status updated", volume_id: volume.id)

          {:error, reason} ->
            Logger.error(message: "Failed to update the volume status", reason: reason)
        end
    end

    {:noreply, socket}
  end

  @impl true
  def handle_in("create_container" = event, %{"id" => id, "status" => status}, socket) do
    Logger.info(
      message: "Received reply from the worker",
      event: event,
      worker_id: socket.assigns.current_scope.worker.id,
      status: status,
      id: id
    )

    case Containers.get_container(socket.assigns.current_scope, id) do
      nil ->
        Logger.error(
          message: "Failed to update the container status",
          reason: "Container (ID=#{id}) not found"
        )

      container ->
        case Containers.update_container_status(container, status) do
          {:ok, container} ->
            Logger.debug(message: "Container status updated", container_id: container.id)

          {:error, reason} ->
            Logger.error(message: "Failed to update the container status", reason: reason)
        end
    end

    {:noreply, socket}
  end

  @impl true
  def handle_in(event, %{"id" => id, "status" => status}, socket)
      when event in ["pull_image", "build_image", "import_image"] do
    Logger.info(
      message: "Received reply from the worker",
      event: event,
      worker_id: socket.assigns.current_scope.worker.id,
      status: status,
      id: id
    )

    case Workers.get_image(socket.assigns.current_scope, id) do
      nil ->
        Logger.error(
          message: "Failed to update the image status",
          reason: "Image (ID=#{id}) not found"
        )

      image ->
        case Workers.update_image_status(image, status) do
          {:ok, image} ->
            Logger.debug(message: "Image status updated", image_id: image.id)

          {:error, reason} ->
            Logger.error(message: "Failed to update the image status", reason: reason)
        end
    end

    {:noreply, socket}
  end

  @impl true
  def handle_in(event, payload, socket) do
    Logger.error(
      message: "Hive channel received unknown event",
      worker_id: socket.assigns.current_scope.worker.id,
      event: event,
      payload: payload
    )

    {:noreply, socket}
  end

  defp authorized?(worker_id, socket) do
    worker_id == to_string(socket.assigns.current_scope.worker.id)
  end
end
