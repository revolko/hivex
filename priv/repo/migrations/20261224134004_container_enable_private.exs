defmodule Hivex.Repo.Migrations.ContainerEnablePrivate do
  use Ecto.Migration

  def change do
    alter table(:containers) do
      add :private, :boolean, null: false, default: false
    end
  end
end
