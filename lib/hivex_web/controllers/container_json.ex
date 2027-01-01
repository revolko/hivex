defmodule HivexWeb.ContainerJSON do
  alias Hivex.Containers.Container

  @doc """
  Renders a list of containers.
  """
  def index(%{containers: containers}) do
    %{data: for(container <- containers, do: data(container))}
  end

  @doc """
  Renders a single container.
  """
  def show(%{container: container}) do
    %{data: data(container)}
  end

  defp data(%Container{} = container) do
    %{
      id: container.id,
      name: container.name,
      image_name: "#{container.image.name}:#{container.image.tag}",
      host_port: container.host_port,
      container_port: container.container_port,
      proxy_port: container.proxy_port,
      status: container.status,
      private: container.private,
      mounts:
        container.mounts
        |> Enum.map(fn mount ->
          %{target: mount.target, volume_id: mount.volume_id, read_only: mount.read_only}
        end),
      user_id: container.user_id,
      worker_id: container.worker_id
    }
  end
end
