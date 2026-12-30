defmodule HivexWeb.VolumeJSON do
  alias Hivex.Volumes.Volume

  @doc """
  Renders a list of volumes.
  """
  def index(%{volumes: volumes}) do
    %{data: for(volume <- volumes, do: data(volume))}
  end

  @doc """
  Renders a single volume.
  """
  def show(%{volume: volume}) do
    %{data: data(volume)}
  end

  defp data(%Volume{} = volume) do
    %{
      id: volume.id,
      name: volume.name,
      status: volume.status,
      user_id: volume.user_id,
      worker_id: volume.worker_id
    }
  end
end
