defmodule Hivex.WorkersTest do
  use Hivex.DataCase

  alias Hivex.Workers

  describe "workers" do
    alias Hivex.Workers.Worker

    import Hivex.AccountsFixtures, only: [user_scope_fixture: 0]
    import Hivex.WorkersFixtures

    @invalid_attrs %{name: nil, access_key_hash: nil}
    @access_key "random_key"

    test "list_workers/1 returns all scoped workers" do
      scope = user_scope_fixture()
      other_scope = user_scope_fixture()
      worker = worker_fixture(scope, @access_key)
      other_worker = worker_fixture(other_scope, @access_key)
      assert Workers.list_workers(scope) == [worker]
      assert Workers.list_workers(other_scope) == [other_worker]
    end

    test "get_worker!/2 returns the worker with given id" do
      scope = user_scope_fixture()
      worker = worker_fixture(scope, @access_key)
      other_scope = user_scope_fixture()
      assert Workers.get_worker!(scope, worker.id) == worker
      assert_raise Ecto.NoResultsError, fn -> Workers.get_worker!(other_scope, worker.id) end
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
    alias Hivex.Workers.Worker.Image

    import Hivex.AccountsFixtures, only: [user_scope_fixture: 0]
    import Hivex.WorkersFixtures

    @invalid_attrs %{name: nil, tag: nil}
    @remote_url "https://github.com/hivex/some-image"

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
      assert payload == %{"name" => image.name, "tag" => image.tag}
    end

    test "refresh_image/1 sends a build_image request for a built image" do
      scope = user_scope_fixture() |> worker_scope_fixture()
      image = Workers.get_image!(scope, built_image_fixture(scope).id)

      HivexWeb.Endpoint.subscribe("hive:#{scope.worker.id}")

      assert {:ok, %Image{}} = Workers.refresh_image(image)

      assert_receive %Phoenix.Socket.Broadcast{event: "build_image", payload: payload}

      assert payload == %{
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

    test "delete_image/1 deletes the image" do
      scope = user_scope_fixture() |> worker_scope_fixture()
      image = image_fixture(scope)
      assert {:ok, %Image{}} = Workers.delete_image(image)
      assert_raise Ecto.NoResultsError, fn -> Workers.get_image!(scope, image.id) end
    end
  end

  describe "worker_containers" do
    alias Hivex.Accounts.Scope
    alias Hivex.Containers.Container

    import Hivex.AccountsFixtures, only: [user_scope_fixture: 0]
    import Hivex.WorkersFixtures

    @valid_attrs %{
      name: "some name",
      image_name: "some image",
      host_port: "8080/tcp",
      container_port: "8080/tcp",
      proxy_port: "7080"
    }

    test "list_worker_containers/1 returns all containers of the scoped worker" do
      scope = user_scope_fixture() |> worker_scope_fixture()
      other_scope = user_scope_fixture() |> worker_scope_fixture()
      container = container_fixture(scope)
      other_container = container_fixture(other_scope)
      assert Workers.list_worker_containers(scope) == [container]
      assert Workers.list_worker_containers(other_scope) == [other_container]
    end

    test "list_worker_containers/1 includes containers created by other users" do
      scope = user_scope_fixture() |> worker_scope_fixture()
      foreign_scope = Scope.put_worker(user_scope_fixture(), scope.worker)

      container = container_fixture(scope)
      foreign_container = container_fixture(foreign_scope)

      ids = Workers.list_worker_containers(scope) |> Enum.map(& &1.id) |> Enum.sort()
      assert ids == Enum.sort([container.id, foreign_container.id])
    end

    test "list_worker_containers/1 requires a worker in the scope" do
      scope = user_scope_fixture()

      assert_raise FunctionClauseError, fn -> Workers.list_worker_containers(scope) end
    end

    test "create_container/2 with valid data creates a container" do
      scope = user_scope_fixture() |> worker_scope_fixture()

      assert {:ok, %Container{} = container} = Workers.create_container(scope, @valid_attrs)
      assert container.name == "some name"
      assert container.status == :initialized
      assert container.user_id == scope.user.id
      assert container.worker_id == scope.worker.id
    end

    test "create_container/2 with invalid data returns error changeset" do
      scope = user_scope_fixture() |> worker_scope_fixture()

      assert {:error, %Ecto.Changeset{}} =
               Workers.create_container(scope, %{name: nil, image_name: nil})
    end

    test "create_container/2 requires a worker in the scope" do
      scope = user_scope_fixture()

      assert_raise FunctionClauseError, fn -> Workers.create_container(scope, @valid_attrs) end
    end
  end
end
