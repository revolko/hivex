defmodule Hivex.Containers do
  @moduledoc """
  The Containers context
  """

  import Ecto.Query, warn: false
  alias Hivex.Repo

  alias Hivex.Containers.Container
  alias Hivex.Containers.ContainersMounts
  alias Hivex.Accounts.User
  alias Hivex.Workers
  alias Hivex.Workers.Worker
  alias Hivex.Accounts.Scope
  alias Hivex.Dispatch

  @doc """
  Gets a single container

  Raises `Ecto.NoResultsError` if the Container does not exist.

  ## Examples

      iex> get_container!(scope, 123)
      %Container{}

      iex> get_container!(scope, 456)
      ** (Ecto.NoResultsError)
  """
  def get_container!(%Scope{user: %User{super: true}}, id),
    do: Repo.get!(Container, id) |> Repo.preload([:worker, :image, :mounts])

  def get_container!(%Scope{user: %User{}} = scope, id) do
    Repo.one!(
      from c in Container,
        join: w in assoc(c, :worker),
        where: c.id == ^id and (c.user_id == ^scope.user.id or w.owner_id == ^scope.user.id),
        preload: [:mounts, :image, worker: w]
    )
  end

  @doc """
  Gets a single container.

  ## Examples

      iex> get_container(scope, 123)
      %Container{}

      iex> get_container(scope, 456)
      nil

  """
  def get_container(%Scope{user: nil, worker: %Worker{}} = scope, id),
    do: Repo.get_by(Container, id: id, worker_id: scope.worker.id)

  @doc """
  Lists containers belonging to a worker.

  ## Examples

      iex> list_worker_containers(scope)
      [%Container{}]

  """
  def list_worker_containers(%Scope{worker: %Worker{}} = scope) do
    Repo.all_by(Container, worker_id: scope.worker.id) |> Repo.preload([:image, :mounts])
  end

  @doc """
  Creates a container.

  ## Examples

      iex> create_container(scope, %{
        name: "name",
        image_id: 1,
        host_port: "8080/tcp",
        container_port: "8080/tcp",
        proxy_port: "7080"
      })
      {:ok, %Container{}}

      iex> create_container(scope, %{name: "name"})
      {:error, %Ecto.Changeset{}}
  """
  def create_container(%Scope{worker: %Worker{}} = scope, attrs) do
    changeset = Container.create_changeset(%Container{}, attrs, scope)
    image = Workers.get_worker_image(scope, Ecto.Changeset.get_change(changeset, :image_id))

    with {:ok, container} <-
           changeset |> Container.validate_image(image) |> Repo.insert(),
         container = container |> Repo.preload(mounts: :volume),
         container = %{container | image: image},
         :ok <- Dispatch.send_create_container_request(scope.worker, container) do
      {:ok, container}
    end
  end

  @doc """
  Update a container.

  ## Examples

      iex> update_container(container, %{name: "new_name"})
      {:ok, %Container{}}

      iex> update_container(container, %{name: 1})
      {:error, %Ecto.Changeset{}}
  """
  def update_container(%Container{} = container, attrs) do
    container |> Container.update_changeset(attrs) |> Repo.update()
  end

  @doc """
  Updates a container status.

  ## Examples

      iex> update_container_status(container, status)
      {:ok, %Container{}}

  """
  def update_container_status(%Container{} = container, "ok"),
    do: container |> Ecto.Changeset.change(status: :running) |> Repo.update()

  def update_container_status(%Container{} = container, _status),
    do: container |> Ecto.Changeset.change(status: :failed) |> Repo.update()

  @doc """
  Deletes container.

  ## Examples

      iex> delete_container(container)
      {:ok, %Container{}}

      iex> delete_container(container)
      {:error, %Ecto.Changeset{}}
  """
  def delete_container(%Container{} = container) do
    worker = container.worker

    with {:ok, container} <- Repo.delete(container),
         :ok <- Dispatch.send_delete_container_request(worker, container) do
      {:ok, container}
    end
  end

  @doc """
  Returns an `%Ecto.Changeset{}` for tracking service changes.

  ## Examples

      iex> change_container(container)
      %Ecto.Changeset{data: %Container{}}
  """
  def change_container(%Container{} = container, attrs \\ %{}) do
    Container.update_changeset(container, attrs)
  end
end
