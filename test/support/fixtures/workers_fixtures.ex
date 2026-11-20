defmodule Hivex.WorkersFixtures do
  @moduledoc """
  This module defines test helpers for creating
  entities via the `Hivex.Workers` context.
  """

  alias Hivex.Accounts.Scope

  @access_key "random_key"
  @remote_url "https://github.com/hivex/some-image"

  @doc """
  Generate a worker.
  """
  def worker_fixture(scope, access_key, attrs \\ %{}) do
    attrs =
      Enum.into(attrs, %{
        access_key_hash: "some access_key_hash",
        name: "some name"
      })

    {:ok, worker} = Hivex.Workers.create_worker(scope, attrs, access_key)
    worker
  end

  @doc """
  Generate a scope with a worker in it.

  The image functions match on `%Scope{worker: %Worker{}}`, so they need a
  worker-scoped scope rather than a plain user scope.
  """
  def worker_scope_fixture(scope, access_key \\ @access_key) do
    Scope.put_worker(scope, worker_fixture(scope, access_key))
  end

  @doc """
  Generate a pulled image.
  """
  def image_fixture(scope, attrs \\ %{}) do
    attrs =
      Enum.into(attrs, %{
        name: "some name",
        tag: "some tag"
      })

    {:ok, image} = Hivex.Workers.pull_image(scope, attrs)
    image
  end

  @doc """
  Generate a built image.
  """
  def built_image_fixture(scope, attrs \\ %{}) do
    attrs =
      Enum.into(attrs, %{
        name: "some name",
        tag: "some tag",
        remote_url: @remote_url
      })

    {:ok, image} = Hivex.Workers.build_image(scope, attrs)
    image
  end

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

    {:ok, container} = Hivex.Workers.create_container(scope, attrs)
    container
  end
end
