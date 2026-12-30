defmodule Hivex.VolumesTest do
  use Hivex.DataCase

  alias Hivex.Volumes

  describe "volumes" do
    alias Hivex.Volumes.Volume

    import Hivex.AccountsFixtures, only: [user_scope_fixture: 0]
    import Hivex.WorkersFixtures
    import Hivex.VolumesFixtures

    @invalid_attrs %{name: nil}

    test "list_worker_volumes/1 returns all scoped volumes" do
      scope = user_scope_fixture() |> worker_scope_fixture()
      other_scope = user_scope_fixture() |> worker_scope_fixture()
      volume = volume_fixture(scope)
      other_volume = volume_fixture(other_scope)
      assert Volumes.list_worker_volumes(scope) == [volume]
      assert Volumes.list_worker_volumes(other_scope) == [other_volume]
    end

    test "get_volume!/2 returns the volume with given id" do
      scope = user_scope_fixture() |> worker_scope_fixture()
      volume = volume_fixture(scope)
      other_scope = user_scope_fixture() |> worker_scope_fixture()
      assert Volumes.get_volume!(scope, volume.id).id == volume.id
      assert_raise Ecto.NoResultsError, fn -> Volumes.get_volume!(other_scope, volume.id) end
    end

    test "create_volume/2 with valid data creates a volume" do
      valid_attrs = %{name: "some name"}
      scope = user_scope_fixture() |> worker_scope_fixture()

      assert {:ok, %Volume{} = volume} = Volumes.create_volume(scope, valid_attrs)
      assert volume.name == "some name"
      assert volume.user_id == scope.user.id
      assert volume.worker_id == scope.worker.id
    end

    test "create_volume/2 with invalid data returns error changeset" do
      scope = user_scope_fixture() |> worker_scope_fixture()
      assert {:error, %Ecto.Changeset{}} = Volumes.create_volume(scope, @invalid_attrs)
    end

    test "delete_volume/1 deletes the volume" do
      scope = user_scope_fixture() |> worker_scope_fixture()
      volume = volume_fixture(scope) |> Hivex.Repo.preload([:worker])
      assert {:ok, %Volume{}} = Volumes.delete_volume(volume)
      assert_raise Ecto.NoResultsError, fn -> Volumes.get_volume!(scope, volume.id) end
    end
  end
end
