defmodule Hivex.Repo.Migrations.CreateVolumes do
  use Ecto.Migration

  def change do
    create table(:volumes) do
      add :name, :string, null: false
      add :status, :integer, null: false, default: 1
      # TODO: dispatch delete message upon cascade delete
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :worker_id, references(:workers, on_delete: :delete_all), null: false

      timestamps(type: :utc_datetime)
    end

    create index(:volumes, [:user_id])

    create index(:volumes, [:worker_id])

    create unique_index(:volumes, [:name, :worker_id])
  end
end
