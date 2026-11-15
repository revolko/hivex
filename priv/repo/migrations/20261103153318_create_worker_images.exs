defmodule Hivex.Repo.Migrations.CreateWorkerImages do
  use Ecto.Migration

  def change do
    create table(:worker_images) do
      add :name, :string, null: false
      add :tag, :string, null: false
      add :remote_url, :string, null: true
      add :status, :integer, null: false, default: 1
      add :create_type, :integer, null: false
      add :worker_id, references(:workers, on_delete: :delete_all), null: false
      add :user_id, references(:users, on_delete: :delete_all), null: false

      timestamps(type: :utc_datetime)
    end

    create index(:worker_images, [:user_id])

    create index(:worker_images, [:worker_id])

    create unique_index(:worker_images, [:worker_id, :name, :tag])
  end
end
