defmodule Hivex.ContainersFixtures do
  @moduledoc """
  This module defines test helpers for creating
  entities via the `Hivex.Containers` context.
  """

  @doc """
  Generate a container.

  Unlike the image fixtures the defaults are made unique: `name` and
  `host_port` are unique per worker and `proxy_port` is unique across every
  worker, so two fixtures in the same test would otherwise collide.
  """
  def container_fixture(scope, attrs \\ %{}) do
    unique = System.unique_integer([:positive])

    attrs =
      Enum.into(attrs, %{
        name: "container#{unique}",
        image_name: "some image",
        host_port: "#{unique}/tcp",
        container_port: "8080/tcp",
        proxy_port: "#{unique}"
      })

    {:ok, container} = Hivex.Containers.create_container(scope, attrs)
    container
  end
end
