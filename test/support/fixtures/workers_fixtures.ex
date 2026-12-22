defmodule Hivex.WorkersFixtures do
  @moduledoc """
  This module defines test helpers for creating
  entities via the `Hivex.Workers` context.
  """

  alias Hivex.Accounts.Scope

  @access_key "random_key"
  @remote_url "https://github.com/hivex/some-image"
  @archive_content "not a real docker archive"

  @doc """
  Generate a worker.
  """
  def worker_fixture(scope, access_key \\ @access_key, attrs \\ %{}) do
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
  Generate the scope the worker socket assigns for a worker.

  `get_image/2` and `get_container/2` match on `user: nil`, so the scope a
  channel carries is not interchangeable with a `worker_scope_fixture/2` one,
  even though both point at the same worker.
  """
  def channel_scope_fixture(worker) do
    Scope.for_worker(worker)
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
  Generate an image the worker has reported as created.

  A container can only reference a `:created` image, so this is the fixture to
  reach for whenever one has to back a container. The name is made unique per
  call because `worker_images` is unique per worker on name and tag, and a
  single worker usually needs more than one image in a test.
  """
  def created_image_fixture(scope, attrs \\ %{}) do
    attrs = Enum.into(attrs, %{name: "image#{System.unique_integer([:positive])}"})

    {:ok, image} =
      scope
      |> image_fixture(attrs)
      |> Hivex.Workers.update_image_status("ok")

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
  Generate an imported image.
  """
  def imported_image_fixture(scope, attrs \\ %{}) do
    attrs =
      Enum.into(attrs, %{
        name: "some name",
        tag: "some tag"
      })

    {:ok, image} = Hivex.Workers.import_image(scope, attrs, archived_image_fixture())
    image
  end

  @doc """
  Generate a file standing in for a docker image archive and return its path.

  The contents are never read as a tar, both the context and the worker treat
  the archive as opaque bytes. The file is removed when the test exits, the
  same way `Plug.Upload` disposes of a real upload.
  """
  def archived_image_fixture(content \\ @archive_content) do
    path =
      Path.join(
        System.tmp_dir!(),
        "hivex-archive-#{System.unique_integer([:positive])}.tar"
      )

    File.write!(path, content)
    ExUnit.Callbacks.on_exit(fn -> File.rm(path) end)

    path
  end

  @doc """
  Generate the `%Plug.Upload{}` a controller sees for an uploaded archive.
  """
  def archived_image_upload_fixture(content \\ @archive_content) do
    %Plug.Upload{
      path: archived_image_fixture(content),
      filename: "image.tar",
      content_type: "application/x-tar"
    }
  end
end
