defmodule Hivex.Workers do
  @moduledoc """
  The Workers context.
  """

  require Logger

  import Ecto.Query, warn: false
  alias Hivex.Repo

  alias Hivex.Workers.Worker
  alias Hivex.Accounts.Scope
  alias Hivex.Accounts.User

  defp send_worker_disconnect(worker_id) do
    Logger.debug(
      message: "WORKER DICSONNECT",
      worker_id: worker_id
    )

    HivexWeb.Endpoint.broadcast("workers:#{worker_id}", "disconnect", %{})
  end

  defp send_worker_message(worker_id, event, message) do
    Logger.debug(
      message: "WORKER MESSAGE",
      worker_id: worker_id,
      event: event,
      message: message
    )

    HivexWeb.Endpoint.broadcast("hive:#{worker_id}", event, message)
  end

  def scope_worker!(%Scope{} = scope, worker_id) do
    Scope.put_worker(scope, get_worker!(scope, worker_id))
  end

  @doc """
  Returns the list of workers.

  ## Examples

      iex> list_workers(scope)
      [%Worker{}, ...]

  """
  def list_workers(%Scope{user: %User{super: true}}) do
    Repo.all(Worker)
  end

  def list_workers(%Scope{} = scope) do
    Repo.all_by(Worker, user_id: scope.user.id)
  end

  @doc """
  Gets a single worker.

  Raises `Ecto.NoResultsError` if the Worker does not exist.

  ## Examples

      iex> get_worker!(scope, 123)
      %Worker{}

      iex> get_worker!(scope, 456)
      ** (Ecto.NoResultsError)

  """
  def get_worker!(%Scope{user: %User{super: true}}, id) do
    Repo.get!(Worker, id)
  end

  def get_worker!(%Scope{} = scope, id) do
    Repo.get_by!(Worker, id: id, user_id: scope.user.id)
  end

  @doc """
  Creates a worker.

  ## Examples

      iex> create_worker(scope, %{field: value}, "key")
      {:ok, %Worker{}}

      iex> create_worker(scope, %{field: bad_value}, "key")
      {:error, %Ecto.Changeset{}}

  """
  def create_worker(%Scope{} = scope, attrs, access_key) do
    access_key_hash = hash_access_key(access_key)

    with {:ok, worker = %Worker{}} <-
           %Worker{}
           |> Worker.changeset(attrs, scope, access_key_hash)
           |> Repo.insert() do
      {:ok, worker}
    end
  end

  @doc """
  Updates a worker.

  ## Examples

      iex> update_worker(scope, worker, %{field: new_value})
      {:ok, %Worker{}}

      iex> update_worker(scope, worker, %{field: bad_value})
      {:error, %Ecto.Changeset{}}

  """
  def update_worker(%Scope{} = scope, %Worker{} = worker, attrs) do
    # TODO: update changes ownership, fix
    with {:ok, worker = %Worker{}} <-
           worker
           |> Worker.changeset(attrs, scope)
           |> Repo.update() do
      {:ok, worker}
    end
  end

  @doc """
  Deletes a worker.

  ## Examples

      iex> delete_worker(worker)
      {:ok, %Worker{}}

      iex> delete_worker(worker)
      {:error, %Ecto.Changeset{}}

  """
  def delete_worker(%Worker{} = worker) do
    with {:ok, worker = %Worker{}} <-
           Repo.delete(worker) do
      send_worker_disconnect(worker.id)
      {:ok, worker}
    end
  end

  @doc """
  Returns an `%Ecto.Changeset{}` for tracking worker changes.

  ## Examples

      iex> change_worker(scope, worker)
      %Ecto.Changeset{data: %Worker{}}

  """
  def change_worker(%Scope{} = scope, %Worker{} = worker, attrs \\ %{}) do
    Worker.changeset(worker, attrs, scope)
  end

  @doc """
  Validates the workers access key

  ## Examples

      iex> is_valid_access_key?(1, "correct")
      true
      iex> is_valid_access_key?(1, "invalid")
      false
  """
  def is_valid_access_key?(worker_id, access_key) do
    access_key_hash = :crypto.hash(:sha256, access_key)

    case Repo.get_by(Worker, id: worker_id, access_key_hash: access_key_hash) do
      nil -> false
      _ -> true
    end
  end

  defp hash_access_key(access_key) do
    :crypto.hash(:sha256, access_key)
  end

  alias Hivex.Workers.Worker.Image

  @doc """
  Returns the list of worker_images.

  ## Examples

      iex> list_worker_images(scope)
      [%Image{}, ...]

  """
  def list_worker_images(%Scope{worker: %Worker{}} = scope) do
    Repo.all_by(Image, worker_id: scope.worker.id)
  end

  @doc """
  Gets a single image.

  Image is accessible only by:
   * super user
   * creator of the image
   * creator of the worker

  Raises `Ecto.NoResultsError` if the Image does not exist.

  ## Examples

      iex> get_image!(scope, 123)
      %Image{}

      iex> get_image!(scope, 456)
      ** (Ecto.NoResultsError)

  """
  def get_image!(%Scope{user: %User{super: true}}, id) do
    Repo.get!(Image, id) |> Repo.preload([:worker])
  end

  def get_image!(%Scope{} = scope, id) do
    Repo.one!(
      from i in Image,
        join: w in assoc(i, :worker),
        where: i.id == ^id and (i.user_id == ^scope.user.id or w.owner_id == ^scope.user.id),
        preload: [worker: w]
    )
  end

  @doc """
  Sends a pull image request to worker.

  ## Examples

      iex> pull_image(scope, %{field: value})
      {:ok, %Image{}}

      iex> pull_image(scope, %{field: bad_value})
      {:error, %Ecto.Changeset{}}

  """
  def pull_image(%Scope{worker: %Worker{}} = scope, attrs) do
    create_image(scope, attrs, &Image.pull_changeset/3)
  end

  @doc """
  Sends a build image request to worker.

  ## Examples

      iex> build_image(scope, %{field: value})
      {:ok, %Image{}}

      iex> build_image(scope, %{field: bad_value})
      {:error, %Ecto.Changeset{}}

  """
  def build_image(%Scope{worker: %Worker{}} = scope, attrs) do
    create_image(scope, attrs, &Image.build_changeset/3)
  end

  @doc """
  Refreshes a image.

  The refresh is usefull for fixing failed creates and updates of
  the existing images.


  ## Examples

      iex> refresh_image(image)
      {:ok, %Image{}}

      iex> refresh_image(image)
      {:error, %Ecto.Changeset{}}

  """
  def refresh_image(%Image{} = image) do
    image_changeset = Ecto.Changeset.change(image, status: :initialized)

    with {:ok, image} <- Repo.update(image_changeset),
         :ok <- send_create_image_request(image.worker, image) do
      {:ok, image}
    end
  end

  @doc """
  Deletes a image.

  ## Examples

      iex> delete_image(image)
      {:ok, %Image{}}

      iex> delete_image(image)
      {:error, %Ecto.Changeset{}}

  """
  def delete_image(%Image{} = image) do
    with {:ok, image = %Image{}} <-
           Repo.delete(image) do
      # TODO: let worker handle deletes
      {:ok, image}
    end
  end

  defp create_image(%Scope{worker: %Worker{}} = scope, attrs, changeset_fn) do
    with {:ok, image = %Image{}} <-
           %Image{}
           |> changeset_fn.(attrs, scope)
           |> Repo.insert(),
         :ok <- send_create_image_request(scope.worker, image) do
      {:ok, image}
    end
  end

  defp send_create_image_request(%Worker{} = worker, %Image{create_type: :built} = image) do
    send_worker_message(worker.id, "build_image", %{
      "name" => image.name,
      "remote_url" => image.remote_url,
      "tag" => image.tag
    })
  end

  defp send_create_image_request(%Worker{} = worker, %Image{create_type: :pulled} = image) do
    send_worker_message(worker.id, "pull_image", %{
      "name" => image.name,
      "tag" => image.tag
    })
  end

  # CONTAINERS

  alias Hivex.Containers
  alias Hivex.Containers.Container

  def create_container(%Scope{worker: %Worker{}, user: %User{}} = scope, attrs) do
    with {:ok, container} <- Containers.create_container(scope, attrs) do
      {:ok, container}
    end
  end

  def list_worker_containers(%Scope{worker: %Worker{}} = scope) do
    Repo.all_by(Container, worker_id: scope.worker.id)
  end
end
