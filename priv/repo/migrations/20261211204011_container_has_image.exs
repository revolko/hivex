defmodule Hivex.Repo.Migrations.ContainerHasImage do
  use Ecto.Migration

  def change do
    create unique_index(:worker_images, [:id, :worker_id])

    alter table(:containers) do
      add :image_id,
          references(:worker_images, with: [worker_id: :worker_id], on_delete: :restrict),
          null: false

      remove :image_name, :string
    end
  end
end
