defmodule Hivex.Containers.ContainersMounts do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key false
  schema "containers_mounts" do
    field :target, :string
    field :read_only, :boolean, default: false
    field :worker_id, :integer

    belongs_to :container, Hivex.Containers.Container, primary_key: true
    belongs_to :volume, Hivex.Volumes.Volume, primary_key: true

    timestamps(type: :utc_datetime)
  end

  def changeset(mount, attrs, scope) do
    mount
    |> cast(attrs, [:volume_id, :target, :read_only])
    |> validate_required([:volume_id, :target, :read_only])
    |> validate_volume(scope)
    |> put_change(:worker_id, scope.worker.id)
    |> assoc_constraint(:volume)
    |> unique_constraint(:volume_id,
      name: :containers_mounts_pkey,
      message: "volume is already mounted to this container"
    )
  end

  def validate_volume(%Ecto.Changeset{} = changeset, scope) do
    case get_change(changeset, :volume_id) do
      nil ->
        changeset

      volume_id ->
        case Hivex.Volumes.get_volume(scope, volume_id) do
          nil ->
            add_error(changeset, :volume, "does not exist on the worker")

          %Hivex.Volumes.Volume{status: :created} ->
            changeset

          %Hivex.Volumes.Volume{status: status} ->
            add_error(changeset, :volume, "not created [current status: #{status}]")
        end
    end
  end
end
