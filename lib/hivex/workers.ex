defmodule Hivex.Workers do
  @moduledoc """
  The Workers context.
  """

  import Ecto.Query, warn: false
  alias Hivex.Repo

  alias Hivex.Workers.Worker
  alias Hivex.Accounts.Scope
  alias Hivex.Accounts.User
  alias Hivex.Dispatch

  def scope_worker!(%Scope{} = scope, worker_id) do
    Scope.put_worker(scope, get_worker!(scope, worker_id))
  end

  @doc """
  Returns the list of workers.

  TODO: fine grained worker permissions

  ## Examples

      iex> list_workers(scope)
      [%Worker{}, ...]

  """
  def list_workers(_scope) do
    Repo.all(Worker)
  end

  @doc """
  Gets a single worker.

  TODO: fine grained worker permissions

  Raises `Ecto.NoResultsError` if the Worker does not exist.

  ## Examples

      iex> get_worker!(scope, 123)
      %Worker{}

      iex> get_worker!(scope, 456)
      ** (Ecto.NoResultsError)

  """
  def get_worker!(_scope, id) do
    Repo.get!(Worker, id)
  end

  @doc """
  Gets a owner worker.

  Raises `Ecto.NoResultsError` if the Worker does not exist.

  ## Examples

      iex> get_owned_worker!(scope, 123)
      %Worker{}

      iex> get_owned_worker!(scope, 456)
      ** (Ecto.NoResultsError)

  """
  def get_owned_worker!(%Scope{user: %User{super: true}}, id), do: Repo.get!(Worker, id)

  def get_owned_worker!(%Scope{user: %User{}} = scope, id),
    do: Repo.get_by!(Worker, id: id, owner_id: scope.user.id)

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
      Dispatch.send_worker_disconnect(worker.id)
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
  Validates the workers access key and returns the worker

  ## Examples

      iex> get_worker_with_access_key(1, "correct")
      {:ok, worker}
      iex> get_worker_with_access_key(1, "invalid")
      {:error, :not_found}

  """
  def get_worker_with_access_key(worker_id, access_key) do
    access_key_hash = hash_access_key(access_key)

    case Repo.get_by(Worker, id: worker_id, access_key_hash: access_key_hash) do
      nil -> {:error, :not_found}
      worker -> {:ok, worker}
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
  Gets worker image.

  ## Examples

      iex> get_worker_image(scope, id)
      %Image{}

      iex> get_worker_image(scope, id)
      nil

  """
  def get_worker_image(%Scope{worker: %Worker{}} = _scope, nil), do: nil

  def get_worker_image(%Scope{worker: %Worker{}} = scope, id),
    do: Repo.get_by(Image, id: id, worker_id: scope.worker.id)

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

  def get_image!(%Scope{user: %User{}} = scope, id) do
    Repo.one!(
      from i in Image,
        join: w in assoc(i, :worker),
        where: i.id == ^id and (i.user_id == ^scope.user.id or w.owner_id == ^scope.user.id),
        preload: [worker: w]
    )
  end

  @doc """
  Gets a single image.

  ## Examples

      iex> get_image(scope, 123)
      %Image{}

      iex> get_image(scope, 456)
      nil

  """
  def get_image(%Scope{user: nil, worker: %Worker{}} = scope, id) do
    Repo.get_by(Image, id: id, worker_id: scope.worker.id)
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
  Sends an import image request to worker.

  ## Examples

      iex> import_image(scope, %{field: value}, archived_image_file_path)
      {:ok, %Image{}}

      iex> import_image(scope, %{field: bad_value}, archived_image_file_path)
      {:error, %Ecto.Changeset{}}

      iex> import_image(scope, %{field: bad_value}, bad_file_path)
      {:error, posix()}

  """
  def import_image(%Scope{worker: %Worker{}} = scope, attrs, archived_image_file_path) do
    # TODO: insert first, then read file
    with {:ok, archived_image} <- File.read(archived_image_file_path) do
      create_image(scope, attrs, archived_image, &Image.import_changeset/3)
    end
  end

  @doc """
  Refreshes an image.

  The refresh is usefull for fixing failed creates and updates of
  the existing images.

  ## Examples

      iex> refresh_image(image)
      {:ok, %Image{}}

      iex> refresh_image(image)
      {:error, %Ecto.Changeset{}}

      iex> refresh_image(image)
      {:error, {:bad_request, "error reason"}}

  """
  def refresh_image(%Image{create_type: :imported}),
    do: {:error, {:bad_request, "missing \"archived_image\""}}

  def refresh_image(%Image{} = image) do
    Repo.transact(fn ->
      with {:ok, image} <-
             image |> Ecto.Changeset.change(status: :initialized) |> Repo.update(),
           :ok <- Dispatch.send_create_image_request(image.worker, image) do
        {:ok, image}
      end
    end)
  end

  @doc """
  Refreshes an image with archived_image.

  Usefull only for `:imported` images. For other images use `refresh_image/1`

  ## Examples

      iex> refresh_image(image, archived_image)
      {:ok, %Image{}}

      iex> refresh_image(image, archived_image)
      {:error, %Ecto.Changeset{}}

      iex> refresh_image(image, archived_image)
      {:error, posix()}

  """
  def refresh_image(%Image{create_type: :imported} = image, archived_image_file_path) do
    # File is read first to reduce transaction time
    case File.read(archived_image_file_path) do
      {:ok, archived_image} ->
        # transaction "only" ensures that changes are saved only when the message was sent to the channel
        Repo.transact(fn ->
          with {:ok, image} <-
                 image |> Ecto.Changeset.change(status: :initialized) |> Repo.update(),
               :ok <- Dispatch.send_create_image_request(image.worker, image, archived_image) do
            {:ok, image}
          end
        end)

      error ->
        error
    end
  end

  def refresh_image(%Image{} = image, _archived_image_file_path) do
    refresh_image(image)
  end

  @doc """
  Deletes a image.

  ## Examples

      iex> delete_image(image)
      {:ok, %Image{}}

      iex> delete_image(image)
      {:error, %Ecto.Changeset{}}

  """
  def delete_image(%Image{worker: %Worker{}} = image) do
    with {:ok, image} <-
           image |> Ecto.Changeset.change() |> Image.delete_changeset() |> Repo.delete(),
         :ok <- Dispatch.send_delete_image_request(image.worker, image) do
      {:ok, image}
    end
  end

  @doc """
  Updates image status.

  ## Examples

      iex> update_image_status(image, status)
      {:ok, %Image{}}

  """
  def update_image_status(%Image{} = image, "ok"),
    do: image |> Ecto.Changeset.change(status: :created) |> Repo.update()

  def update_image_status(%Image{} = image, _status),
    do: image |> Ecto.Changeset.change(status: :failed) |> Repo.update()

  defp create_image(%Scope{worker: %Worker{}} = scope, attrs, changeset_fn) do
    with {:ok, image = %Image{}} <-
           %Image{}
           |> changeset_fn.(attrs, scope)
           |> Repo.insert(),
         :ok <- Dispatch.send_create_image_request(scope.worker, image) do
      {:ok, image}
    end
  end

  defp create_image(
         %Scope{worker: %Worker{}} = scope,
         attrs,
         archived_image,
         changeset_fn
       ) do
    with {:ok, image = %Image{}} <-
           %Image{}
           |> changeset_fn.(attrs, scope)
           |> Repo.insert(),
         :ok <-
           Dispatch.send_create_image_request(scope.worker, image, archived_image) do
      {:ok, image}
    end
  end
end
