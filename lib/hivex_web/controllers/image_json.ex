defmodule HivexWeb.ImageJSON do
  alias Hivex.Workers.Worker.Image

  @doc """
  Renders a list of images.
  """
  def index(%{images: images}) do
    %{data: for(image <- images, do: data(image))}
  end

  @doc """
  Renders a single image.
  """
  def show(%{image: image}) do
    %{data: data(image)}
  end

  defp data(%Image{} = image) do
    %{
      id: image.id,
      name: image.name,
      tag: image.tag,
      remote_url: image.remote_url,
      status: image.status,
      create_type: image.create_type
    }
  end
end
