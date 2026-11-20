defmodule Hivex.Containers.Container do
  use Ecto.Schema
  import Ecto.Changeset

  schema "containers" do
    field :name, :string
    field :image_name, :string
    field :host_port, :string
    field :container_port, :string
    field :proxy_port, :string

    field :status, Ecto.Enum,
      values: [initialized: 1, created: 2, running: 3, failed: 4],
      default: :initialized

    belongs_to :user, Hivex.Accounts.User
    belongs_to :worker, Hivex.Workers.Worker

    timestamps(type: :utc_datetime)
  end

  @doc false
  def changeset(container, attrs, scope) do
    container
    |> cast(attrs, [:name, :image_name, :host_port, :container_port, :proxy_port])
    |> validate_required([:name, :image_name, :host_port, :container_port, :proxy_port])
    |> put_change(:user_id, scope.user.id)
    |> put_change(:worker_id, scope.worker.id)
    |> validate_changeset()
  end

  @doc false
  def update_changeset(container, attrs) do
    container
    |> cast(attrs, [:name])
    |> validate_required([:name])
    |> validate_changeset()
  end

  defp validate_changeset(changeset) do
    changeset
    |> unique_constraint(:proxy_port)
    |> unique_constraint(
      :name,
      name: :containers_worker_id_name_index,
      message: "container with given name already exists on the worker"
    )
    |> unique_constraint(
      :host_port,
      name: :containers_worker_id_host_port_index,
      message: "host_port already taken on the worker"
    )
    |> assoc_constraint(:user)
    |> assoc_constraint(:worker)
  end
end
