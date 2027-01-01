defmodule Hivex.Volumes.Volume do
  use Ecto.Schema
  import Ecto.Changeset

  schema "volumes" do
    field :name, :string

    field :status, Ecto.Enum,
      values: [initialized: 1, created: 2, failed: 3],
      default: :initialized

    belongs_to :user, Hivex.Accounts.User
    belongs_to :worker, Hivex.Workers.Worker

    has_many :mounted_containers, Hivex.Containers.ContainersMounts

    timestamps(type: :utc_datetime)
  end

  @doc false
  def changeset(volume, attrs, scope) do
    volume
    |> cast(attrs, [:name])
    |> validate_required([:name])
    |> unique_constraint(
      :name,
      name: :volumes_name_worker_id_index,
      message: "volume with this name already exists on the worker"
    )
    |> put_change(:user_id, scope.user.id)
    |> put_change(:worker_id, scope.worker.id)
    |> assoc_constraint(:user)
    |> assoc_constraint(:worker)
  end
end
