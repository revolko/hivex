defmodule Hivex.Repo.Migrations.ContainerBelongsToWorker do
  use Ecto.Migration

  def change do
    alter table(:containers) do
      add :worker_id, references(:workers, on_delete: :restrict), null: false
    end
  end
end
