defmodule Hivex.Repo.Migrations.ContainerUniqueIndexes do
  use Ecto.Migration

  def change do
    # cleanup deprecated indexes
    drop unique_index(:containers, [:name])
    drop unique_index(:containers, [:host_port])

    create unique_index(:containers, [:worker_id, :name])
    create unique_index(:containers, [:worker_id, :host_port])
  end
end
