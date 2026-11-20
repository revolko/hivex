defmodule Hivex.Repo.Migrations.ContainerAddStatus do
  use Ecto.Migration

  def change do
    alter table(:containers) do
      add :status, :integer, null: false, default: 1
    end
  end
end
