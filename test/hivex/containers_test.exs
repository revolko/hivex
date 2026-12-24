defmodule Hivex.ContainersTest do
  use Hivex.DataCase

  alias Hivex.Containers

  describe "containers" do
    alias Hivex.Accounts.Scope
    alias Hivex.Containers.Container
    alias Hivex.Workers

    import Hivex.AccountsFixtures, only: [user_scope_fixture: 0, user_scope_fixture: 1]
    import Hivex.WorkersFixtures
    import Hivex.ContainersFixtures

    # no `image_id`: the image has to live on the worker the container is
    # created on, so it can only be picked once a scope exists. `valid_attrs/2`
    # adds it.
    @valid_attrs %{
      name: "some name",
      host_port: "8080/tcp",
      container_port: "8080/tcp",
      proxy_port: "7080"
    }
    @invalid_attrs %{name: nil, image_id: nil}

    test "list_worker_containers/1 returns all containers of the scoped worker" do
      scope = user_scope_fixture() |> worker_scope_fixture()
      other_scope = user_scope_fixture() |> worker_scope_fixture()
      container = container_fixture(scope)
      other_container = container_fixture(other_scope)
      assert Containers.list_worker_containers(scope) == [container]
      assert Containers.list_worker_containers(other_scope) == [other_container]
    end

    test "list_worker_containers/1 includes containers created by other users" do
      scope = user_scope_fixture() |> worker_scope_fixture()
      foreign_scope = Scope.put_worker(user_scope_fixture(), scope.worker)

      container = container_fixture(scope)
      foreign_container = container_fixture(foreign_scope)

      ids = Containers.list_worker_containers(scope) |> Enum.map(& &1.id) |> Enum.sort()
      assert ids == Enum.sort([container.id, foreign_container.id])
    end

    test "list_worker_containers/1 requires a worker in the scope" do
      scope = user_scope_fixture()

      assert_raise FunctionClauseError, fn -> Containers.list_worker_containers(scope) end
    end

    test "create_container/2 with valid data creates a container" do
      scope = user_scope_fixture() |> worker_scope_fixture()
      image = created_image_fixture(scope)

      assert {:ok, %Container{} = container} =
               Containers.create_container(scope, Map.put(@valid_attrs, :image_id, image.id))

      assert container.name == "some name"
      assert container.image_id == image.id
      # the image is returned loaded, the create request is dispatched from it
      assert container.image.id == image.id
      assert container.host_port == "8080/tcp"
      assert container.container_port == "8080/tcp"
      assert container.proxy_port == "7080"
      assert container.status == :initialized
      assert container.user_id == scope.user.id
      assert container.worker_id == scope.worker.id
    end

    test "create_container/2 with valid data creates a private container" do
      scope = user_scope_fixture() |> worker_scope_fixture()
      image = created_image_fixture(scope)
      private_attrs = Map.put(@valid_attrs, :private, true)

      assert {:ok, %Container{} = container} =
               Containers.create_container(scope, Map.put(private_attrs, :image_id, image.id))

      assert container.name == "some name"
      assert container.image_id == image.id
      # the image is returned loaded, the create request is dispatched from it
      assert container.image.id == image.id
      assert container.host_port == "8080/tcp"
      assert container.container_port == "8080/tcp"
      assert container.proxy_port == nil
      assert container.status == :initialized
      assert container.private == true
      assert container.user_id == scope.user.id
      assert container.worker_id == scope.worker.id
    end

    test "create_container/2 with invalid data returns error changeset" do
      scope = user_scope_fixture() |> worker_scope_fixture()
      assert {:error, %Ecto.Changeset{}} = Containers.create_container(scope, @invalid_attrs)
    end

    test "create_container/2 without an image returns error changeset" do
      scope = user_scope_fixture() |> worker_scope_fixture()

      assert {:error, changeset} = Containers.create_container(scope, @valid_attrs)
      assert %{image_id: ["can't be blank"]} = errors_on(changeset)
    end

    test "create_container/2 with an unknown image returns error changeset" do
      scope = user_scope_fixture() |> worker_scope_fixture()

      attrs = Map.put(@valid_attrs, :image_id, -1)

      assert {:error, changeset} = Containers.create_container(scope, attrs)
      assert %{image_id: ["does not exist on the worker"]} = errors_on(changeset)
    end

    test "create_container/2 with an image of another worker returns error changeset" do
      scope = user_scope_fixture() |> worker_scope_fixture()
      other_scope = user_scope_fixture() |> worker_scope_fixture()

      attrs = Map.put(@valid_attrs, :image_id, created_image_fixture(other_scope).id)

      assert {:error, changeset} = Containers.create_container(scope, attrs)
      assert %{image_id: ["does not exist on the worker"]} = errors_on(changeset)
    end

    test "create_container/2 with an image the worker has not created returns error changeset" do
      scope = user_scope_fixture() |> worker_scope_fixture()
      image = image_fixture(scope)
      assert image.status == :initialized

      attrs = Map.put(@valid_attrs, :image_id, image.id)

      assert {:error, changeset} = Containers.create_container(scope, attrs)
      assert %{image_id: ["not created [current status: initialized]"]} = errors_on(changeset)
    end

    test "create_container/2 with an image the worker failed to create returns error changeset" do
      scope = user_scope_fixture() |> worker_scope_fixture()
      {:ok, image} = image_fixture(scope) |> Workers.update_image_status("error")

      attrs = Map.put(@valid_attrs, :image_id, image.id)

      assert {:error, changeset} = Containers.create_container(scope, attrs)
      assert %{image_id: ["not created [current status: failed]"]} = errors_on(changeset)
    end

    test "create_container/2 ignores a user_id given in the attrs" do
      scope = user_scope_fixture() |> worker_scope_fixture()
      other_scope = user_scope_fixture()

      attrs = valid_attrs(scope, %{user_id: other_scope.user.id})

      assert {:ok, %Container{} = container} = Containers.create_container(scope, attrs)
      assert container.user_id == scope.user.id
    end

    test "create_container/2 with a name taken on the same worker returns error changeset" do
      scope = user_scope_fixture() |> worker_scope_fixture()
      assert {:ok, %Container{}} = Containers.create_container(scope, valid_attrs(scope))

      attrs = valid_attrs(scope, %{host_port: "8081/tcp", proxy_port: "7081"})

      assert {:error, changeset} = Containers.create_container(scope, attrs)

      assert %{name: ["container with given name already exists on the worker"]} =
               errors_on(changeset)
    end

    test "create_container/2 with a host_port taken on the same worker returns error changeset" do
      scope = user_scope_fixture() |> worker_scope_fixture()
      assert {:ok, %Container{}} = Containers.create_container(scope, valid_attrs(scope))

      attrs = valid_attrs(scope, %{name: "some other name", proxy_port: "7081"})

      assert {:error, changeset} = Containers.create_container(scope, attrs)
      assert %{host_port: ["host_port already taken on the worker"]} = errors_on(changeset)
    end

    test "create_container/2 allows the same name and host_port on a different worker" do
      user_scope = user_scope_fixture()
      scope = worker_scope_fixture(user_scope)
      other_scope = worker_scope_fixture(user_scope)

      assert {:ok, %Container{}} = Containers.create_container(scope, valid_attrs(scope))

      assert {:ok, %Container{}} =
               Containers.create_container(
                 other_scope,
                 valid_attrs(other_scope, %{proxy_port: "7081"})
               )
    end

    test "create_container/2 with a proxy_port taken on another worker returns error changeset" do
      user_scope = user_scope_fixture()
      scope = worker_scope_fixture(user_scope)
      other_scope = worker_scope_fixture(user_scope)

      assert {:ok, %Container{}} = Containers.create_container(scope, valid_attrs(scope))

      assert {:error, changeset} =
               Containers.create_container(other_scope, valid_attrs(other_scope))

      assert %{proxy_port: ["has already been taken"]} = errors_on(changeset)
    end

    test "create_container/2 requires a worker in the scope" do
      scope = user_scope_fixture()

      assert_raise FunctionClauseError, fn -> Containers.create_container(scope, @valid_attrs) end
    end

    test "get_container!/2 returns the container with given id" do
      scope = user_scope_fixture() |> worker_scope_fixture()
      other_scope = user_scope_fixture() |> worker_scope_fixture()
      container = container_fixture(scope)

      fetched = Containers.get_container!(scope, container.id)
      assert fetched.id == container.id
      # the worker preload is part of the contract for both clauses
      assert fetched.worker.id == scope.worker.id

      assert_raise Ecto.NoResultsError, fn ->
        Containers.get_container!(other_scope, container.id)
      end
    end

    test "get_container!/2 lets the worker owner read a container of another user" do
      scope = user_scope_fixture() |> worker_scope_fixture()
      foreign_scope = Scope.put_worker(user_scope_fixture(), scope.worker)
      container = container_fixture(foreign_scope)

      assert Containers.get_container!(scope, container.id).id == container.id
      assert Containers.get_container!(foreign_scope, container.id).id == container.id
    end

    test "get_container!/2 returns any container with its worker for a super user" do
      scope = user_scope_fixture() |> worker_scope_fixture()
      container = container_fixture(scope)

      super_scope =
        user_scope_fixture().user
        |> change(super: true)
        |> Repo.update!()
        |> user_scope_fixture()

      fetched = Containers.get_container!(super_scope, container.id)
      assert fetched.id == container.id
      assert fetched.worker.id == scope.worker.id
    end

    test "get_container/2 returns the container of the scoped worker" do
      scope = user_scope_fixture() |> worker_scope_fixture()
      container = container_fixture(scope)

      assert Containers.get_container(channel_scope_fixture(scope.worker), container.id).id ==
               container.id
    end

    test "get_container/2 returns a container another user created on the worker" do
      scope = user_scope_fixture() |> worker_scope_fixture()
      foreign_scope = Scope.put_worker(user_scope_fixture(), scope.worker)
      container = container_fixture(foreign_scope)

      assert Containers.get_container(channel_scope_fixture(scope.worker), container.id).id ==
               container.id
    end

    test "get_container/2 returns nil for a container of another worker" do
      scope = user_scope_fixture() |> worker_scope_fixture()
      other_scope = user_scope_fixture() |> worker_scope_fixture()
      container = container_fixture(other_scope)

      assert Containers.get_container(channel_scope_fixture(scope.worker), container.id) == nil
    end

    test "get_container/2 returns nil for an unknown id" do
      scope = user_scope_fixture() |> worker_scope_fixture()

      assert Containers.get_container(channel_scope_fixture(scope.worker), -1) == nil
    end

    test "get_container/2 rejects a scope carrying a user" do
      # a user scope has to go through get_container!/2, otherwise the ownership
      # check would be skipped in favour of the worker check
      scope = user_scope_fixture() |> worker_scope_fixture()
      container = container_fixture(scope)

      assert_raise FunctionClauseError, fn -> Containers.get_container(scope, container.id) end
    end

    test "update_container_status/2 with \"ok\" marks the container running" do
      scope = user_scope_fixture() |> worker_scope_fixture()
      container = container_fixture(scope)
      assert container.status == :initialized

      assert {:ok, %Container{status: :running}} =
               Containers.update_container_status(container, "ok")

      assert Containers.get_container!(scope, container.id).status == :running
    end

    test "update_container_status/2 with \"error\" marks the container failed" do
      scope = user_scope_fixture() |> worker_scope_fixture()
      container = container_fixture(scope)

      assert {:ok, %Container{status: :failed}} =
               Containers.update_container_status(container, "error")

      assert Containers.get_container!(scope, container.id).status == :failed
    end

    test "update_container_status/2 treats any other status as a failure" do
      scope = user_scope_fixture() |> worker_scope_fixture()
      container = container_fixture(scope)

      # "ok" is the only success word the worker can send
      for status <- ["", "ok ", "OK", "created", nil, 1, %{}, ["ok"]] do
        assert {:ok, %Container{status: :failed}} =
                 Containers.update_container_status(container, status)
      end
    end

    test "update_container_status/2 only touches the status" do
      scope = user_scope_fixture() |> worker_scope_fixture()
      container = container_fixture(scope)

      assert {:ok, updated} = Containers.update_container_status(container, "ok")
      assert updated.name == container.name
      assert updated.image_id == container.image_id
      assert updated.host_port == container.host_port
      assert updated.container_port == container.container_port
      assert updated.proxy_port == container.proxy_port
      assert updated.user_id == container.user_id
      assert updated.worker_id == container.worker_id
    end

    test "update_container_status/2 can move a failed container back to running" do
      scope = user_scope_fixture() |> worker_scope_fixture()
      container = container_fixture(scope)

      assert {:ok, failed} = Containers.update_container_status(container, "error")

      assert {:ok, %Container{status: :running}} =
               Containers.update_container_status(failed, "ok")
    end

    test "update_container/2 updates the name" do
      scope = user_scope_fixture() |> worker_scope_fixture()
      container = container_fixture(scope)

      assert {:ok, %Container{} = updated} =
               Containers.update_container(container, %{name: "some updated name"})

      assert updated.name == "some updated name"
      assert Containers.get_container!(scope, container.id).name == "some updated name"
    end

    test "update_container/2 does not reassign the owner or the worker" do
      scope = user_scope_fixture() |> worker_scope_fixture()
      foreign_scope = Scope.put_worker(user_scope_fixture(), scope.worker)
      container = container_fixture(foreign_scope)

      assert {:ok, updated} = Containers.update_container(container, %{name: "renamed"})
      assert updated.user_id == foreign_scope.user.id
      assert updated.worker_id == scope.worker.id
    end

    test "update_container/2 only accepts the name" do
      scope = user_scope_fixture() |> worker_scope_fixture()
      container = container_fixture(scope)

      attrs = %{
        name: "renamed",
        image_id: created_image_fixture(scope).id,
        host_port: "9999/tcp",
        container_port: "9999/tcp",
        proxy_port: "9999",
        status: :running
      }

      assert {:ok, updated} = Containers.update_container(container, attrs)
      assert updated.name == "renamed"
      assert updated.image_id == container.image_id
      assert updated.host_port == container.host_port
      assert updated.container_port == container.container_port
      assert updated.proxy_port == container.proxy_port
      assert updated.status == :initialized
    end

    test "update_container/2 with a blank name returns error changeset" do
      scope = user_scope_fixture() |> worker_scope_fixture()
      container = container_fixture(scope)

      assert {:error, changeset} = Containers.update_container(container, %{name: nil})
      assert %{name: ["can't be blank"]} = errors_on(changeset)
      assert Containers.get_container!(scope, container.id).name == container.name
    end

    test "update_container/2 with a name taken on the same worker returns error changeset" do
      scope = user_scope_fixture() |> worker_scope_fixture()
      taken = container_fixture(scope)
      container = container_fixture(scope)

      assert {:error, changeset} = Containers.update_container(container, %{name: taken.name})

      assert %{name: ["container with given name already exists on the worker"]} =
               errors_on(changeset)
    end

    test "delete_container/1 deletes the container" do
      scope = user_scope_fixture() |> worker_scope_fixture()
      container = container_fixture(scope) |> Hivex.Repo.preload([:worker])

      assert {:ok, %Container{}} = Containers.delete_container(container)

      assert_raise Ecto.NoResultsError, fn ->
        Containers.get_container!(scope, container.id)
      end
    end

    test "change_container/1 returns a container changeset" do
      scope = user_scope_fixture() |> worker_scope_fixture()
      assert %Ecto.Changeset{} = Containers.change_container(container_fixture(scope))
    end
  end

  # Each call generates its own image, so the same scope can be used more than
  # once in a test without tripping the name and tag unique index.
  defp valid_attrs(scope, overrides \\ %{}) do
    image = Hivex.WorkersFixtures.created_image_fixture(scope)

    @valid_attrs |> Map.put(:image_id, image.id) |> Map.merge(overrides)
  end
end
