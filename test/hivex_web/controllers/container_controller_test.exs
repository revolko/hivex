defmodule HivexWeb.ContainerControllerTest do
  use HivexWeb.ConnCase

  import Hivex.AccountsFixtures, only: [user_scope_fixture: 0]
  import Hivex.WorkersFixtures
  import Hivex.ContainersFixtures

  alias Hivex.Accounts.Scope

  # no `image_id`: the image has to live on the worker the container is posted
  # to, so it is only known once the setup has run. `create_attrs/2` adds it.
  @create_attrs %{
    name: "some name",
    host_port: "8080/tcp",
    container_port: "8080/tcp",
    proxy_port: "7080"
  }
  @invalid_attrs %{name: nil, image_id: nil}

  setup :register_and_log_in_user

  setup %{conn: conn} do
    {:ok, conn: put_req_header(conn, "accept", "application/json")}
  end

  describe "index" do
    setup [:create_worker_scope]

    test "lists no containers for a new worker", %{conn: conn, worker: worker} do
      conn = get(conn, ~p"/api/v1/workers/#{worker}/containers")
      assert json_response(conn, 200)["data"] == []
    end

    test "lists the containers of the worker", %{
      conn: conn,
      worker: worker,
      worker_scope: worker_scope,
      image: image,
      user: user
    } do
      container = container_fixture(worker_scope, create_attrs(image))

      conn = get(conn, ~p"/api/v1/workers/#{worker}/containers")

      assert [
               %{
                 "id" => id,
                 "name" => "some name",
                 "image_name" => image_name,
                 "host_port" => "8080/tcp",
                 "container_port" => "8080/tcp",
                 "proxy_port" => "7080",
                 "status" => "initialized",
                 "user_id" => user_id,
                 "worker_id" => worker_id
               }
             ] = json_response(conn, 200)["data"]

      assert id == container.id
      # the rendered name is built from the association, not stored on the container
      assert image_name == "#{image.name}:#{image.tag}"
      assert user_id == user.id
      assert worker_id == worker.id
    end

    test "lists containers created by another user on the worker", %{conn: conn, worker: worker} do
      foreign_scope = Scope.put_worker(user_scope_fixture(), worker)
      container = container_fixture(foreign_scope)

      conn = get(conn, ~p"/api/v1/workers/#{worker}/containers")

      assert [%{"id" => id}] = json_response(conn, 200)["data"]
      assert id == container.id
    end

    test "does not list the containers of another worker", %{
      conn: conn,
      scope: scope,
      worker_scope: worker_scope
    } do
      container = container_fixture(worker_scope)
      other_worker_scope = worker_scope_fixture(scope)
      _other_container = container_fixture(other_worker_scope)

      conn = get(conn, ~p"/api/v1/workers/#{worker_scope.worker}/containers")

      assert [%{"id" => id}] = json_response(conn, 200)["data"]
      assert id == container.id
    end
  end

  describe "create container" do
    setup [:create_worker_scope]

    test "renders container when data is valid", %{
      conn: conn,
      worker: worker,
      image: image,
      user: user
    } do
      conn = post(conn, ~p"/api/v1/workers/#{worker}/containers", container: create_attrs(image))

      assert %{
               "name" => "some name",
               "image_name" => image_name,
               "host_port" => "8080/tcp",
               "container_port" => "8080/tcp",
               "proxy_port" => "7080",
               "status" => "initialized",
               "user_id" => user_id,
               "worker_id" => worker_id
             } = json_response(conn, 201)["data"]

      assert image_name == "#{image.name}:#{image.tag}"
      assert user_id == user.id
      assert worker_id == worker.id
    end

    test "renders private container when data is valid", %{
      conn: conn,
      worker: worker,
      image: image,
      user: user
    } do
      conn =
        post(conn, ~p"/api/v1/workers/#{worker}/containers",
          container: create_attrs(image, %{"private" => true})
        )

      assert %{
               "name" => "some name",
               "image_name" => image_name,
               "host_port" => "8080/tcp",
               "container_port" => "8080/tcp",
               "proxy_port" => nil,
               "status" => "initialized",
               "user_id" => user_id,
               "worker_id" => worker_id,
               "private" => true
             } = json_response(conn, 201)["data"]

      assert image_name == "#{image.name}:#{image.tag}"
      assert user_id == user.id
      assert worker_id == worker.id
    end

    test "renders errors when data is invalid", %{conn: conn, worker: worker} do
      conn = post(conn, ~p"/api/v1/workers/#{worker}/containers", container: @invalid_attrs)

      assert json_response(conn, 422)["errors"]["name"] == ["can't be blank"]
    end

    test "renders errors when the image is on another worker", %{conn: conn, worker: worker} do
      other_image = created_image_fixture(user_scope_fixture() |> worker_scope_fixture())

      conn =
        post(conn, ~p"/api/v1/workers/#{worker}/containers", container: create_attrs(other_image))

      assert json_response(conn, 422)["errors"]["image_id"] == ["does not exist on the worker"]
    end

    test "renders errors when the image is not created yet", %{
      conn: conn,
      worker: worker,
      worker_scope: worker_scope
    } do
      image = image_fixture(worker_scope)

      conn = post(conn, ~p"/api/v1/workers/#{worker}/containers", container: create_attrs(image))

      assert json_response(conn, 422)["errors"]["image_id"] == [
               "not created [current status: initialized]"
             ]
    end

    test "renders errors when the name is taken on the worker", %{
      conn: conn,
      worker: worker,
      image: image
    } do
      conn1 = post(conn, ~p"/api/v1/workers/#{worker}/containers", container: create_attrs(image))
      assert json_response(conn1, 201)

      attrs = create_attrs(image, %{host_port: "8081/tcp", proxy_port: "7081"})
      conn2 = post(conn, ~p"/api/v1/workers/#{worker}/containers", container: attrs)

      assert json_response(conn2, 422)["errors"]["name"] == [
               "container with given name already exists on the worker"
             ]
    end

    test "renders errors when the host_port is taken on the worker", %{
      conn: conn,
      worker: worker,
      image: image
    } do
      conn1 = post(conn, ~p"/api/v1/workers/#{worker}/containers", container: create_attrs(image))
      assert json_response(conn1, 201)

      attrs = create_attrs(image, %{name: "some other name", proxy_port: "7081"})
      conn2 = post(conn, ~p"/api/v1/workers/#{worker}/containers", container: attrs)

      assert json_response(conn2, 422)["errors"]["host_port"] == [
               "host_port already taken on the worker"
             ]
    end

    test "allows the same name and host_port on another worker", %{
      conn: conn,
      worker: worker,
      image: image,
      scope: scope
    } do
      other_worker_scope = worker_scope_fixture(scope)
      other_image = created_image_fixture(other_worker_scope)

      conn1 = post(conn, ~p"/api/v1/workers/#{worker}/containers", container: create_attrs(image))
      assert json_response(conn1, 201)

      attrs = create_attrs(other_image, %{proxy_port: "7081"})

      conn2 =
        post(conn, ~p"/api/v1/workers/#{other_worker_scope.worker}/containers", container: attrs)

      assert json_response(conn2, 201)
    end

    test "renders errors when the proxy_port is taken on another worker", %{
      conn: conn,
      worker: worker,
      image: image,
      scope: scope
    } do
      other_worker_scope = worker_scope_fixture(scope)
      other_image = created_image_fixture(other_worker_scope)

      conn1 = post(conn, ~p"/api/v1/workers/#{worker}/containers", container: create_attrs(image))
      assert json_response(conn1, 201)

      conn2 =
        post(conn, ~p"/api/v1/workers/#{other_worker_scope.worker}/containers",
          container: create_attrs(other_image)
        )

      assert json_response(conn2, 422)["errors"]["proxy_port"] == ["has already been taken"]
    end

    test "returns 400 when container is not a map", %{conn: conn, worker: worker} do
      assert_error_sent 400, fn ->
        post(conn, ~p"/api/v1/workers/#{worker}/containers", container: "some name")
      end
    end
  end

  describe "show container" do
    setup [:create_worker_scope]

    test "renders the container", %{
      conn: conn,
      worker: worker,
      worker_scope: worker_scope,
      image: image
    } do
      container = container_fixture(worker_scope, create_attrs(image))

      conn = get(conn, ~p"/api/v1/containers/#{container}")

      assert %{
               "id" => id,
               "name" => "some name",
               "image_name" => image_name,
               "worker_id" => worker_id
             } = json_response(conn, 200)["data"]

      assert id == container.id
      # show/2 goes through get_container!/2, so this covers its image preload
      assert image_name == "#{image.name}:#{image.tag}"
      assert worker_id == worker.id
    end

    test "renders a container created by another user on an owned worker", %{
      conn: conn,
      worker: worker
    } do
      foreign_scope = Scope.put_worker(user_scope_fixture(), worker)
      container = container_fixture(foreign_scope)

      conn = get(conn, ~p"/api/v1/containers/#{container}")

      assert json_response(conn, 200)["data"]["id"] == container.id
    end

    test "returns 404 for a container of another user", %{conn: conn} do
      other_scope = user_scope_fixture() |> worker_scope_fixture()
      container = container_fixture(other_scope)

      assert_error_sent 404, fn ->
        get(conn, ~p"/api/v1/containers/#{container}")
      end
    end
  end

  describe "delete container" do
    setup [:create_worker_scope]

    test "deletes chosen container", %{conn: conn, worker_scope: worker_scope} do
      container = container_fixture(worker_scope)

      conn = delete(conn, ~p"/api/v1/containers/#{container}")
      assert response(conn, 204)

      assert_error_sent 404, fn ->
        get(conn, ~p"/api/v1/containers/#{container}")
      end
    end

    test "deletes a container created by another user on an owned worker", %{
      conn: conn,
      worker: worker
    } do
      foreign_scope = Scope.put_worker(user_scope_fixture(), worker)
      container = container_fixture(foreign_scope)

      conn = delete(conn, ~p"/api/v1/containers/#{container}")

      assert response(conn, 204)
    end

    test "returns 404 for a container of another user", %{conn: conn} do
      other_scope = user_scope_fixture() |> worker_scope_fixture()
      container = container_fixture(other_scope)

      assert_error_sent 404, fn ->
        delete(conn, ~p"/api/v1/containers/#{container}")
      end
    end
  end

  defp create_worker_scope(%{scope: scope}) do
    worker_scope = worker_scope_fixture(scope)

    %{
      worker_scope: worker_scope,
      worker: worker_scope.worker,
      image: created_image_fixture(worker_scope)
    }
  end

  # Fills the `image_id` `@create_attrs` leaves out. The overrides are merged
  # last so a test can keep the image and vary a port or the name.
  defp create_attrs(image, overrides \\ %{}) do
    @create_attrs |> Map.put(:image_id, image.id) |> Map.merge(overrides)
  end
end
