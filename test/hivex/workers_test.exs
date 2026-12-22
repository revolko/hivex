defmodule Hivex.WorkersTest do
  use Hivex.DataCase

  alias Hivex.Workers

  describe "workers" do
    alias Hivex.Workers.Worker

    import Hivex.AccountsFixtures, only: [user_scope_fixture: 0]
    import Hivex.WorkersFixtures

    @invalid_attrs %{name: nil, access_key_hash: nil}
    @access_key "random_key"

    test "list_workers/1 returns all workers" do
      scope = user_scope_fixture()
      other_scope = user_scope_fixture()
      worker = worker_fixture(scope, @access_key)
      other_worker = worker_fixture(other_scope, @access_key)

      assert Workers.list_workers(scope) |> Enum.sort(fn a, b -> a.id >= b.id end) == [
               other_worker,
               worker
             ]

      assert Workers.list_workers(other_scope) |> Enum.sort(fn a, b -> a.id >= b.id end) == [
               other_worker,
               worker
             ]
    end

    test "get_worker!/2 returns the worker with given id" do
      scope = user_scope_fixture()
      worker = worker_fixture(scope, @access_key)
      other_scope = user_scope_fixture()
      assert Workers.get_worker!(scope, worker.id) == worker
      assert Workers.get_worker!(other_scope, worker.id) == worker
    end

    test "create_worker/2 with valid data creates a worker" do
      valid_attrs = %{name: "some name"}
      scope = user_scope_fixture()

      assert {:ok, %Worker{} = worker} =
               Workers.create_worker(scope, valid_attrs, @access_key)

      assert worker.name == "some name"
      assert worker.access_key_hash == :crypto.hash(:sha256, @access_key)
      assert worker.user_id == scope.user.id
    end

    test "create_worker/2 with invalid data returns error changeset" do
      scope = user_scope_fixture()

      assert {:error, %Ecto.Changeset{}} =
               Workers.create_worker(scope, @invalid_attrs, @access_key)
    end

    # test "update_worker/3 with valid data updates the worker" do
    #   scope = user_scope_fixture()
    #   worker = worker_fixture(scope, @access_key)
    #   update_attrs = %{name: "some updated name", access_key: "some updated access_key"}
    #
    #   assert {:ok, %Worker{} = worker} = Workers.update_worker(scope, worker, update_attrs)
    #   assert worker.name == "some updated name"
    #   assert worker.access_key == "some updated access_key"
    # end
    #
    # test "update_worker/3 with invalid scope raises" do
    #   scope = user_scope_fixture()
    #   other_scope = user_scope_fixture()
    #   worker = worker_fixture(scope, @access_key)
    #
    #   assert_raise MatchError, fn ->
    #     Workers.update_worker(other_scope, worker, %{})
    #   end
    # end
    #
    # test "update_worker/3 with invalid data returns error changeset" do
    #   scope = user_scope_fixture()
    #   worker = worker_fixture(scope, @access_key)
    #   assert {:error, %Ecto.Changeset{}} = Workers.update_worker(scope, worker, @invalid_attrs)
    #   assert worker == Workers.get_worker!(scope, worker.id)
    # end

    test "delete_worker/1 deletes the worker" do
      scope = user_scope_fixture()
      worker = worker_fixture(scope, @access_key)
      assert {:ok, %Worker{}} = Workers.delete_worker(worker)
      assert_raise Ecto.NoResultsError, fn -> Workers.get_worker!(scope, worker.id) end
    end

    test "change_worker/2 returns a worker changeset" do
      scope = user_scope_fixture()
      worker = worker_fixture(scope, @access_key)
      assert %Ecto.Changeset{} = Workers.change_worker(scope, worker)
    end
  end

  describe "worker_images" do
    alias Hivex.Accounts.Scope
    alias Hivex.Workers.Worker.Image

    import Hivex.AccountsFixtures, only: [user_scope_fixture: 0]
    import Hivex.WorkersFixtures

    @invalid_attrs %{name: nil, tag: nil}
    @remote_url "https://github.com/hivex/some-image"
    @archive_content "not a real docker archive"

    test "list_worker_images/1 returns all images of the scoped worker" do
      scope = user_scope_fixture() |> worker_scope_fixture()
      other_scope = user_scope_fixture() |> worker_scope_fixture()
      image = image_fixture(scope)
      other_image = image_fixture(other_scope)
      assert Workers.list_worker_images(scope) == [image]
      assert Workers.list_worker_images(other_scope) == [other_image]
    end

    test "get_image!/2 returns the image with given id" do
      scope = user_scope_fixture() |> worker_scope_fixture()
      other_scope = user_scope_fixture() |> worker_scope_fixture()
      image = image_fixture(scope)

      fetched = Workers.get_image!(scope, image.id)
      assert fetched.id == image.id
      # refresh_image/1 reads image.worker, so the preload is part of the contract
      assert fetched.worker.id == scope.worker.id

      assert_raise Ecto.NoResultsError, fn -> Workers.get_image!(other_scope, image.id) end
    end

    test "get_image/2 returns the image of the scoped worker" do
      scope = user_scope_fixture() |> worker_scope_fixture()
      image = image_fixture(scope)

      assert Workers.get_image(channel_scope_fixture(scope.worker), image.id).id == image.id
    end

    test "get_image/2 returns an image another user created on the worker" do
      scope = user_scope_fixture() |> worker_scope_fixture()
      foreign_scope = Scope.put_worker(user_scope_fixture(), scope.worker)
      image = image_fixture(foreign_scope)

      assert Workers.get_image(channel_scope_fixture(scope.worker), image.id).id == image.id
    end

    test "get_image/2 returns nil for an image of another worker" do
      scope = user_scope_fixture() |> worker_scope_fixture()
      other_scope = user_scope_fixture() |> worker_scope_fixture()
      image = image_fixture(other_scope)

      assert Workers.get_image(channel_scope_fixture(scope.worker), image.id) == nil
    end

    test "get_image/2 returns nil for an unknown id" do
      scope = user_scope_fixture() |> worker_scope_fixture()

      assert Workers.get_image(channel_scope_fixture(scope.worker), -1) == nil
    end

    test "get_image/2 rejects a scope carrying a user" do
      # a user scope has to go through get_image!/2, otherwise the ownership
      # check would be skipped in favour of the worker check
      scope = user_scope_fixture() |> worker_scope_fixture()
      image = image_fixture(scope)

      assert_raise FunctionClauseError, fn -> Workers.get_image(scope, image.id) end
    end

    test "update_image_status/2 with \"ok\" marks the image created" do
      scope = user_scope_fixture() |> worker_scope_fixture()
      image = image_fixture(scope)
      assert image.status == :initialized

      assert {:ok, %Image{status: :created}} = Workers.update_image_status(image, "ok")
      assert Workers.get_image!(scope, image.id).status == :created
    end

    test "update_image_status/2 with \"error\" marks the image failed" do
      scope = user_scope_fixture() |> worker_scope_fixture()
      image = image_fixture(scope)

      assert {:ok, %Image{status: :failed}} = Workers.update_image_status(image, "error")
      assert Workers.get_image!(scope, image.id).status == :failed
    end

    test "update_image_status/2 treats any other status as a failure" do
      scope = user_scope_fixture() |> worker_scope_fixture()
      image = image_fixture(scope)

      # "ok" is the only success word the worker can send
      for status <- ["", "ok ", "OK", "created", nil, 1, %{}, ["ok"]] do
        assert {:ok, %Image{status: :failed}} = Workers.update_image_status(image, status)
      end
    end

    test "update_image_status/2 keeps the create_type" do
      scope = user_scope_fixture() |> worker_scope_fixture()
      image = built_image_fixture(scope)

      assert {:ok, %Image{create_type: :built}} = Workers.update_image_status(image, "ok")
    end

    test "update_image_status/2 can move a failed image back to created" do
      scope = user_scope_fixture() |> worker_scope_fixture()
      image = image_fixture(scope)

      assert {:ok, failed} = Workers.update_image_status(image, "error")
      assert {:ok, %Image{status: :created}} = Workers.update_image_status(failed, "ok")
    end

    test "pull_image/2 with valid data creates a image" do
      valid_attrs = %{name: "some name", tag: "some tag"}
      scope = user_scope_fixture() |> worker_scope_fixture()

      assert {:ok, %Image{} = image} = Workers.pull_image(scope, valid_attrs)
      assert image.name == "some name"
      assert image.tag == "some tag"
      assert image.create_type == :pulled
      assert image.status == :initialized
      assert image.user_id == scope.user.id
      assert image.worker_id == scope.worker.id
    end

    test "pull_image/2 with invalid data returns error changeset" do
      scope = user_scope_fixture() |> worker_scope_fixture()
      assert {:error, %Ecto.Changeset{}} = Workers.pull_image(scope, @invalid_attrs)
    end

    test "build_image/2 with valid data creates a image" do
      valid_attrs = %{name: "some name", tag: "some tag", remote_url: @remote_url}
      scope = user_scope_fixture() |> worker_scope_fixture()

      assert {:ok, %Image{} = image} = Workers.build_image(scope, valid_attrs)
      assert image.name == "some name"
      assert image.tag == "some tag"
      assert image.remote_url == @remote_url
      assert image.create_type == :built
      assert image.status == :initialized
      assert image.user_id == scope.user.id
      assert image.worker_id == scope.worker.id
    end

    test "build_image/2 with invalid data returns error changeset" do
      scope = user_scope_fixture() |> worker_scope_fixture()
      assert {:error, %Ecto.Changeset{}} = Workers.build_image(scope, @invalid_attrs)
    end

    test "build_image/2 without a remote_url returns error changeset" do
      scope = user_scope_fixture() |> worker_scope_fixture()

      assert {:error, %Ecto.Changeset{} = changeset} =
               Workers.build_image(scope, %{name: "some name", tag: "some tag"})

      assert %{remote_url: ["can't be blank"]} = errors_on(changeset)
    end

    test "build_image/2 with a non http(s) remote_url returns error changeset" do
      scope = user_scope_fixture() |> worker_scope_fixture()

      attrs = %{name: "some name", tag: "some tag", remote_url: "ftp://example.com"}

      assert {:error, %Ecto.Changeset{} = changeset} = Workers.build_image(scope, attrs)
      assert %{remote_url: ["must be valid http(s) URL"]} = errors_on(changeset)
    end

    test "build_image/2 with the same name and tag twice returns error changeset" do
      scope = user_scope_fixture() |> worker_scope_fixture()
      attrs = %{name: "some name", tag: "some tag", remote_url: @remote_url}

      assert {:ok, %Image{}} = Workers.build_image(scope, attrs)
      assert {:error, %Ecto.Changeset{} = changeset} = Workers.build_image(scope, attrs)

      assert %{name: ["this version of the image already exists on this worker"]} =
               errors_on(changeset)
    end

    test "build_image/2 allows the same name and tag on a different worker" do
      user_scope = user_scope_fixture()
      scope = worker_scope_fixture(user_scope)
      other_scope = worker_scope_fixture(user_scope)
      attrs = %{name: "some name", tag: "some tag", remote_url: @remote_url}

      assert {:ok, %Image{}} = Workers.build_image(scope, attrs)
      assert {:ok, %Image{}} = Workers.build_image(other_scope, attrs)
    end

    test "import_image/3 with valid data creates a image" do
      valid_attrs = %{name: "some name", tag: "some tag"}
      scope = user_scope_fixture() |> worker_scope_fixture()

      assert {:ok, %Image{} = image} =
               Workers.import_image(scope, valid_attrs, archived_image_fixture())

      assert image.name == "some name"
      assert image.tag == "some tag"
      assert image.create_type == :imported
      assert image.status == :initialized
      assert image.user_id == scope.user.id
      assert image.worker_id == scope.worker.id
    end

    test "import_image/3 with invalid data returns error changeset" do
      scope = user_scope_fixture() |> worker_scope_fixture()

      assert {:error, %Ecto.Changeset{}} =
               Workers.import_image(scope, @invalid_attrs, archived_image_fixture())
    end

    test "import_image/3 with the same name and tag twice returns error changeset" do
      scope = user_scope_fixture() |> worker_scope_fixture()
      attrs = %{name: "some name", tag: "some tag"}

      assert {:ok, %Image{}} = Workers.import_image(scope, attrs, archived_image_fixture())

      assert {:error, %Ecto.Changeset{} = changeset} =
               Workers.import_image(scope, attrs, archived_image_fixture())

      assert %{name: ["this version of the image already exists on this worker"]} =
               errors_on(changeset)
    end

    test "import_image/3 with an unreadable archive inserts nothing" do
      scope = user_scope_fixture() |> worker_scope_fixture()

      assert {:error, :enoent} =
               Workers.import_image(
                 scope,
                 %{name: "some name", tag: "some tag"},
                 "/does/not/exist.tar"
               )

      assert Workers.list_worker_images(scope) == []
    end

    test "import_image/3 sends an import_image request carrying the archive" do
      scope = user_scope_fixture() |> worker_scope_fixture()
      archive = archived_image_fixture(@archive_content)

      HivexWeb.Endpoint.subscribe("hive:#{scope.worker.id}")

      assert {:ok, %Image{} = image} =
               Workers.import_image(scope, %{name: "some name", tag: "some tag"}, archive)

      assert_receive %Phoenix.Socket.Broadcast{event: "import_image", payload: payload}

      assert payload == %{
               "id" => image.id,
               "name" => image.name,
               "tag" => image.tag,
               "archived_image" => Base.encode64(@archive_content)
             }
    end

    test "refresh_image/1 resets a failed image back to initialized" do
      scope = user_scope_fixture() |> worker_scope_fixture()
      image = image_fixture(scope)
      Repo.update!(change(image, status: :failed))

      image = Workers.get_image!(scope, image.id)
      assert image.status == :failed

      assert {:ok, %Image{} = refreshed} = Workers.refresh_image(image)
      assert refreshed.status == :initialized
      assert Workers.get_image!(scope, image.id).status == :initialized
    end

    test "refresh_image/1 resets a created image back to initialized" do
      scope = user_scope_fixture() |> worker_scope_fixture()
      image = built_image_fixture(scope)
      Repo.update!(change(image, status: :created))

      image = Workers.get_image!(scope, image.id)

      assert {:ok, %Image{} = refreshed} = Workers.refresh_image(image)
      assert refreshed.status == :initialized
      assert refreshed.create_type == :built
    end

    test "refresh_image/1 leaves an already initialized image initialized" do
      scope = user_scope_fixture() |> worker_scope_fixture()
      image = Workers.get_image!(scope, image_fixture(scope).id)
      assert image.status == :initialized

      assert {:ok, %Image{status: :initialized}} = Workers.refresh_image(image)
    end

    test "refresh_image/1 sends a pull_image request for a pulled image" do
      scope = user_scope_fixture() |> worker_scope_fixture()
      image = Workers.get_image!(scope, image_fixture(scope).id)

      HivexWeb.Endpoint.subscribe("hive:#{scope.worker.id}")

      assert {:ok, %Image{}} = Workers.refresh_image(image)

      assert_receive %Phoenix.Socket.Broadcast{event: "pull_image", payload: payload}
      assert payload == %{"id" => image.id, "name" => image.name, "tag" => image.tag}
    end

    test "refresh_image/1 sends a build_image request for a built image" do
      scope = user_scope_fixture() |> worker_scope_fixture()
      image = Workers.get_image!(scope, built_image_fixture(scope).id)

      HivexWeb.Endpoint.subscribe("hive:#{scope.worker.id}")

      assert {:ok, %Image{}} = Workers.refresh_image(image)

      assert_receive %Phoenix.Socket.Broadcast{event: "build_image", payload: payload}

      assert payload == %{
               "id" => image.id,
               "name" => image.name,
               "tag" => image.tag,
               "remote_url" => image.remote_url
             }
    end

    test "refresh_image/1 requires the worker association to be loaded" do
      scope = user_scope_fixture() |> worker_scope_fixture()
      # image_fixture returns the insert result, where worker is still NotLoaded.
      # refresh_image/1 reads image.worker, so callers must go through get_image!/2.
      image = image_fixture(scope)

      assert_raise FunctionClauseError, fn -> Workers.refresh_image(image) end
    end

    test "refresh_image/1 on an imported image asks for the archive" do
      scope = user_scope_fixture() |> worker_scope_fixture()
      image = imported_image_fixture(scope)
      Repo.update!(change(image, status: :failed))

      # the worker cannot re-import without the bytes, so the caller has to
      # come back through refresh_image/2
      assert {:error, {:bad_request, "missing \"archived_image\""}} =
               Workers.refresh_image(image)

      assert Workers.get_image!(scope, image.id).status == :failed
    end

    test "refresh_image/2 resets an imported image and resends the archive" do
      scope = user_scope_fixture() |> worker_scope_fixture()

      image =
        scope
        |> imported_image_fixture()
        |> change(status: :failed)
        |> Repo.update!()
        |> Repo.preload(:worker)

      HivexWeb.Endpoint.subscribe("hive:#{scope.worker.id}")

      assert {:ok, %Image{} = refreshed} =
               Workers.refresh_image(image, archived_image_fixture(@archive_content))

      assert refreshed.status == :initialized
      assert refreshed.create_type == :imported
      assert Workers.get_image!(scope, image.id).status == :initialized

      assert_receive %Phoenix.Socket.Broadcast{event: "import_image", payload: payload}

      assert payload == %{
               "id" => image.id,
               "name" => image.name,
               "tag" => image.tag,
               "archived_image" => Base.encode64(@archive_content)
             }
    end

    test "refresh_image/2 with an unreadable archive leaves the image alone" do
      scope = user_scope_fixture() |> worker_scope_fixture()
      image = Workers.get_image!(scope, imported_image_fixture(scope).id)
      Repo.update!(change(image, status: :failed))

      assert {:error, :enoent} = Workers.refresh_image(image, "/does/not/exist.tar")

      # the status is only reset once the archive is in hand
      assert Workers.get_image!(scope, image.id).status == :failed
    end

    test "delete_image/1 deletes the image" do
      scope = user_scope_fixture() |> worker_scope_fixture()
      image = Workers.get_image!(scope, built_image_fixture(scope).id)
      assert {:ok, %Image{}} = Workers.delete_image(image)
      assert_raise Ecto.NoResultsError, fn -> Workers.get_image!(scope, image.id) end
    end
  end
end
