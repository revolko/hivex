defmodule Hivex.Workers.Worker.Image do
  use Ecto.Schema
  import Ecto.Changeset

  schema "worker_images" do
    field :name, :string
    field :tag, :string
    field :remote_url, :string

    field :status, Ecto.Enum,
      values: [initialized: 1, created: 2, failed: 3],
      default: :initialized

    field :create_type, Ecto.Enum, values: [pulled: 1, built: 2, imported: 3]

    belongs_to :user, Hivex.Accounts.User
    belongs_to :worker, Hivex.Workers.Worker

    has_many :containers, Hivex.Containers.Container

    timestamps(type: :utc_datetime)
  end

  @doc false
  def pull_changeset(image, attrs, scope) do
    image
    |> cast(attrs, [:name, :tag])
    |> put_change(:create_type, :pulled)
    |> common_changeset(scope)
  end

  @doc false
  def build_changeset(image, attrs, scope) do
    image
    |> cast(attrs, [:name, :tag, :remote_url])
    |> validate_required([:remote_url])
    |> validate_remote_url()
    |> put_change(:create_type, :built)
    |> common_changeset(scope)
  end

  @doc false
  def import_changeset(image, attrs, scope) do
    image
    |> cast(attrs, [:name, :tag])
    |> put_change(:create_type, :imported)
    |> common_changeset(scope)
  end

  @doc false
  def delete_changeset(image) do
    image
    |> no_assoc_constraint(:containers)
  end

  defp common_changeset(changeset, scope) do
    changeset
    |> validate_required([:name, :tag])
    |> put_change(:user_id, scope.user.id)
    |> assoc_constraint(:user)
    |> put_change(:worker_id, scope.worker.id)
    |> assoc_constraint(:worker)
    |> unique_constraint(
      :name,
      name: :worker_images_worker_id_name_tag_index,
      message: "this version of the image already exists on this worker"
    )
  end

  defp validate_remote_url(changeset) do
    validate_change(changeset, :remote_url, fn :remote_url, url ->
      case URI.new(url) do
        {:ok, %URI{scheme: scheme, host: host}}
        when scheme in ["http", "https"] and is_binary(host) and host != "" ->
          []

        _ ->
          [remote_url: "must be valid http(s) URL"]
      end
    end)
  end
end
