defmodule Hivex.ContainersFixtures do
  @moduledoc """
  This module defines test helpers for creating
  entities via the `Hivex.Containers` context.
  """

  import Hivex.WorkersFixtures, only: [created_image_fixture: 1]

  @doc """
  Generate a container.

  Unlike the image fixtures the defaults are made unique: `name` and
  `host_port` are unique per worker and `proxy_port` is unique across every
  worker, so two fixtures in the same test would otherwise collide.

  A `:created` image is generated on the scoped worker unless the caller
  passes an `:image_id`, since `create_container/2` rejects anything else.
  """
  def container_fixture(scope, attrs \\ %{}) do
    unique = System.unique_integer([:positive])

    attrs =
      attrs
      |> Enum.into(%{
        name: "container#{unique}",
        host_port: "#{unique}/tcp",
        container_port: "8080/tcp",
        proxy_port: "#{unique}"
      })
      |> Map.put_new_lazy(:image_id, fn -> created_image_fixture(scope).id end)

    {:ok, container} = Hivex.Containers.create_container(scope, attrs)
    container
  end
end
