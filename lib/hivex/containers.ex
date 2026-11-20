defmodule Hivex.Containers do
  @moduledoc """
  The Containers context
  """

  import Ecto.Query, warn: false
  alias Hivex.Repo

  alias Hivex.Containers.Container
  alias Hivex.Accounts.User
  alias Hivex.Accounts.Scope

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
    do: Repo.get!(Container, id) |> Repo.preload([:worker])

  def get_container!(%Scope{user: %User{}} = scope, id) do
    Repo.one!(
      from c in Container,
        join: w in assoc(c, :worker),
        where: c.id == ^id and (c.user_id == ^scope.user.id or w.owner_id == ^scope.user.id),
        preload: [worker: w]
    )
  end

  @doc """
  Creates a container.

  ## Examples

      iex> create_container(scope, %{
        name: "name",
        image_name: "image",
        host_port: "8080/tcp",
        container_port: "8080/tcp",
        proxy_port: "7080"
      })
      {:ok, %Container{}}

      iex> create_container(scope, %{name: "name"})
      {:error, %Ecto.Changeset{}}
  """
  def create_container(%Scope{} = scope, attrs) do
    %Container{}
    |> Container.changeset(attrs, scope)
    |> Repo.insert()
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
  Deletes container.

  ## Examples

      iex> delete_container(container)
      {:ok, %Container{}}

      iex> delete_container(container)
      {:error, %Ecto.Changeset{}}
  """
  def delete_container(%Container{} = container) do
    # TODO: handle sending delete to the worker
    Repo.delete(container)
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
