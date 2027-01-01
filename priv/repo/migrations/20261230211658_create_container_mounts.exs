defmodule Hivex.Repo.Migrations.CreateContainerMounts do
  use Ecto.Migration

  def change do
    create unique_index(:volumes, [:id, :worker_id])
    create unique_index(:containers, [:id, :worker_id])

    create table(:containers_mounts, primary_key: false) do
      add :worker_id, :bigint, null: false

      add :container_id,
          references(:containers, on_delete: :delete_all, with: [worker_id: :worker_id]),
          primary_key: true

      add :volume_id, references(:volumes, on_delete: :restrict, with: [worker_id: :worker_id]),
        primary_key: true

      add :target, :string, null: false
      add :read_only, :boolean, null: false, default: false

      timestamps(type: :utc_datetime)
    end
  end
end
