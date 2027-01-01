defmodule Hivex.Volumes do
  @moduledoc """
  The Volumes context.
  """

  import Ecto.Query, warn: false
  alias Hivex.Repo

  alias Hivex.Dispatch
  alias Hivex.Volumes.Volume
  alias Hivex.Accounts.Scope
  alias Hivex.Accounts.User
  alias Hivex.Workers.Worker

  @doc """
  Returns the list of worker volumes.

  ## Examples

      iex> list_worker_volumes(scope)
      [%Volume{}, ...]

  """
  def list_worker_volumes(%Scope{user: %User{super: true}, worker: %Worker{}} = scope) do
    Repo.all_by(Volume, worker_id: scope.worker.id)
  end

  def list_worker_volumes(%Scope{user: %User{}, worker: %Worker{}} = scope) do
    Repo.all_by(Volume, worker_id: scope.worker.id, user_id: scope.user.id)
  end

  @doc """
  Gets a single volume.

  Raises `Ecto.NoResultsError` if the Volume does not exist.

  ## Examples

      iex> get_volume!(scope, 123)
      %Volume{}

      iex> get_volume!(scope, 456)
      ** (Ecto.NoResultsError)

  """
  def get_volume!(%Scope{user: %User{super: true}}, id) do
    Repo.get_by!(Volume, id: id) |> Repo.preload([:worker])
  end

  def get_volume!(%Scope{user: %User{}} = scope, id) do
    Repo.get_by!(Volume, id: id, user_id: scope.user.id) |> Repo.preload([:worker])
  end

  @doc """
  Gets a single volume.

  ## Examples

      iex> get_volume(scope, 123)
      %Volume{}

      iex> get_volume(scope, 456)
      nil

  """
  def get_volume(%Scope{} = _scope, nil),
    do: nil

  def get_volume(%Scope{user: nil, worker: %Worker{}} = scope, id),
    do: Repo.get_by(Volume, id: id, worker_id: scope.worker.id)

  def get_volume(%Scope{user: %User{super: true}, worker: %Worker{}} = scope, id) do
    Repo.get_by(Volume, id: id, worker_id: scope.worker.id)
  end

  def get_volume(%Scope{user: %User{}, worker: %Worker{}} = scope, id) do
    Repo.get_by(Volume, id: id, user_id: scope.user.id, worker_id: scope.worker.id)
  end

  @doc """
  Creates a volume.

  ## Examples

      iex> create_volume(scope, %{field: value})
      {:ok, %Volume{}}

      iex> create_volume(scope, %{field: bad_value})
      {:error, %Ecto.Changeset{}}

  """
  def create_volume(%Scope{worker: %Worker{}, user: %User{}} = scope, attrs) do
    with {:ok, volume = %Volume{}} <-
           %Volume{}
           |> Volume.changeset(attrs, scope)
           |> Repo.insert(),
         :ok <- Dispatch.send_create_volume_request(scope.worker, volume) do
      {:ok, volume}
    end
  end

  @doc """
  Deletes a volume.

  ## Examples

      iex> delete_volume(scope, volume)
      {:ok, %Volume{}}

      iex> delete_volume(scope, volume)
      {:error, %Ecto.Changeset{}}

  """
  def delete_volume(%Volume{worker: %Worker{}} = volume) do
    with {:ok, volume = %Volume{}} <-
           volume
           |> Ecto.Changeset.change()
           |> Ecto.Changeset.foreign_key_constraint(:mounted_containers,
             name: :containers_mounts_volume_id_fkey,
             message: "cannot delete mounted volume"
           )
           |> Repo.delete(),
         :ok <- Dispatch.send_delete_volume_request(volume.worker, volume) do
      {:ok, volume}
    end
  end

  @doc """
  Updates a volume status.

  ## Examples

      iex> update_volume_status(container, status)
      {:ok, %Volume{}}

  """
  def update_volume_status(%Volume{} = volume, "ok"),
    do: volume |> Ecto.Changeset.change(status: :created) |> Repo.update()

  def update_volume_status(%Volume{} = volume, _status),
    do: volume |> Ecto.Changeset.change(status: :failed) |> Repo.update()
end
