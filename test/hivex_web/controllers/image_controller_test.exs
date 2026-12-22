defmodule HivexWeb.ImageControllerTest do
  use HivexWeb.ConnCase

  import Hivex.AccountsFixtures, only: [user_scope_fixture: 0]
  import Hivex.WorkersFixtures

  @remote_url "https://github.com/hivex/some-image"

  setup :register_and_log_in_user

  setup %{conn: conn} do
    {:ok, conn: put_req_header(conn, "accept", "application/json")}
  end

  describe "index" do
    setup [:create_worker_scope]

    test "lists no images for a new worker", %{conn: conn, worker: worker} do
      conn = get(conn, ~p"/api/v1/workers/#{worker}/images")
      assert json_response(conn, 200)["data"] == []
    end

    test "lists the images of the worker", %{
      conn: conn,
      worker: worker,
      worker_scope: worker_scope
    } do
      image = image_fixture(worker_scope)

      conn = get(conn, ~p"/api/v1/workers/#{worker}/images")

      assert [
               %{
                 "id" => id,
                 "name" => "some name",
                 "tag" => "some tag",
                 "remote_url" => nil,
                 "status" => "initialized",
                 "create_type" => "pulled"
               }
             ] = json_response(conn, 200)["data"]

      assert id == image.id
    end

    test "does not list the images of another worker", %{
      conn: conn,
      scope: scope,
      worker_scope: worker_scope
    } do
      image = image_fixture(worker_scope)
      other_worker_scope = worker_scope_fixture(scope)
      _other_image = image_fixture(other_worker_scope)

      conn = get(conn, ~p"/api/v1/workers/#{worker_scope.worker}/images")

      assert [%{"id" => id}] = json_response(conn, 200)["data"]
      assert id == image.id
    end
  end

  describe "pull image" do
    setup [:create_worker_scope]

    test "renders image when data is valid", %{conn: conn, worker: worker} do
      conn =
        post(conn, ~p"/api/v1/workers/#{worker}/images/pull",
          image: %{name: "nginx", tag: "1.27"}
        )

      assert %{
               "name" => "nginx",
               "tag" => "1.27",
               "remote_url" => nil,
               "status" => "initialized",
               "create_type" => "pulled"
             } = json_response(conn, 201)["data"]
    end

    test "defaults the tag to latest when it is missing", %{conn: conn, worker: worker} do
      conn = post(conn, ~p"/api/v1/workers/#{worker}/images/pull", image: %{name: "nginx"})

      assert %{"tag" => "latest"} = json_response(conn, 201)["data"]
    end

    test "defaults the tag to latest when it is null", %{conn: conn, worker: worker} do
      conn =
        post(conn, ~p"/api/v1/workers/#{worker}/images/pull", image: %{name: "nginx", tag: nil})

      assert %{"tag" => "latest"} = json_response(conn, 201)["data"]
    end

    test "renders errors when data is invalid", %{conn: conn, worker: worker} do
      conn = post(conn, ~p"/api/v1/workers/#{worker}/images/pull", image: %{name: nil})

      assert json_response(conn, 422)["errors"]["name"] != nil
    end

    test "renders errors when the image already exists on the worker", %{
      conn: conn,
      worker: worker
    } do
      attrs = %{name: "nginx", tag: "1.27"}

      conn1 = post(conn, ~p"/api/v1/workers/#{worker}/images/pull", image: attrs)
      assert json_response(conn1, 201)

      conn2 = post(conn, ~p"/api/v1/workers/#{worker}/images/pull", image: attrs)

      assert json_response(conn2, 422)["errors"]["name"] == [
               "this version of the image already exists on this worker"
             ]
    end

    test "returns 400 when image is not a map", %{conn: conn, worker: worker} do
      assert_error_sent 400, fn ->
        post(conn, ~p"/api/v1/workers/#{worker}/images/pull", image: "nginx")
      end
    end
  end

  describe "build image" do
    setup [:create_worker_scope]

    test "renders image when data is valid", %{conn: conn, worker: worker} do
      conn =
        post(conn, ~p"/api/v1/workers/#{worker}/images/build",
          image: %{name: "nginx", tag: "1.27", remote_url: @remote_url}
        )

      assert %{
               "name" => "nginx",
               "tag" => "1.27",
               "remote_url" => @remote_url,
               "status" => "initialized",
               "create_type" => "built"
             } = json_response(conn, 201)["data"]
    end

    test "renders errors when the remote_url is missing", %{conn: conn, worker: worker} do
      conn = post(conn, ~p"/api/v1/workers/#{worker}/images/build", image: %{name: "nginx"})

      assert json_response(conn, 422)["errors"]["remote_url"] == ["can't be blank"]
    end

    test "renders errors when the remote_url is not http(s)", %{conn: conn, worker: worker} do
      conn =
        post(conn, ~p"/api/v1/workers/#{worker}/images/build",
          image: %{name: "nginx", remote_url: "ftp://example.com"}
        )

      assert json_response(conn, 422)["errors"]["remote_url"] == ["must be valid http(s) URL"]
    end

    test "returns 400 when image is not a map", %{conn: conn, worker: worker} do
      assert_error_sent 400, fn ->
        post(conn, ~p"/api/v1/workers/#{worker}/images/build", image: "nginx")
      end
    end
  end

  describe "import image" do
    setup [:create_worker_scope]

    test "renders image when data is valid", %{conn: conn, worker: worker} do
      conn =
        post(conn, ~p"/api/v1/workers/#{worker}/images/import",
          image: %{
            name: "nginx",
            tag: "1.27",
            archived_image: archived_image_upload_fixture()
          }
        )

      assert %{
               "name" => "nginx",
               "tag" => "1.27",
               "remote_url" => nil,
               "status" => "initialized",
               "create_type" => "imported"
             } = json_response(conn, 201)["data"]
    end

    test "defaults the tag to latest when it is missing", %{conn: conn, worker: worker} do
      conn =
        post(conn, ~p"/api/v1/workers/#{worker}/images/import",
          image: %{name: "nginx", archived_image: archived_image_upload_fixture()}
        )

      assert %{"tag" => "latest"} = json_response(conn, 201)["data"]
    end

    test "renders errors when data is invalid", %{conn: conn, worker: worker} do
      conn =
        post(conn, ~p"/api/v1/workers/#{worker}/images/import",
          image: %{name: nil, archived_image: archived_image_upload_fixture()}
        )

      assert json_response(conn, 422)["errors"]["name"] != nil
    end

    test "returns 400 when the archived_image is missing", %{conn: conn, worker: worker} do
      assert_error_sent 400, fn ->
        post(conn, ~p"/api/v1/workers/#{worker}/images/import", image: %{name: "nginx"})
      end
    end

    test "returns 400 when the archived_image is not an upload", %{conn: conn, worker: worker} do
      assert_error_sent 400, fn ->
        post(conn, ~p"/api/v1/workers/#{worker}/images/import",
          image: %{name: "nginx", archived_image: "nginx.tar"}
        )
      end
    end
  end

  describe "refresh image" do
    setup [:create_worker_scope]

    test "resets a failed image and renders it", %{conn: conn, worker_scope: worker_scope} do
      image = image_fixture(worker_scope)
      Hivex.Repo.update!(Ecto.Changeset.change(image, status: :failed))

      conn = patch(conn, ~p"/api/v1/images/#{image}")

      assert %{"id" => id, "status" => "initialized"} = json_response(conn, 202)["data"]
      assert id == image.id
    end

    test "refreshes a built image", %{conn: conn, worker_scope: worker_scope} do
      image = built_image_fixture(worker_scope)

      conn = patch(conn, ~p"/api/v1/images/#{image}")

      assert %{
               "status" => "initialized",
               "create_type" => "built",
               "remote_url" => @remote_url
             } = json_response(conn, 202)["data"]
    end

    test "refreshes an imported image when an archive is attached", %{
      conn: conn,
      worker_scope: worker_scope
    } do
      image = imported_image_fixture(worker_scope)

      conn =
        patch(conn, ~p"/api/v1/images/#{image}", %{
          "image" => %{"archived_image" => archived_image_upload_fixture()}
        })

      assert %{"status" => "initialized", "create_type" => "imported"} =
               json_response(conn, 202)["data"]
    end

    test "returns 400 when an imported image is refreshed without an archive", %{
      conn: conn,
      worker_scope: worker_scope
    } do
      image = imported_image_fixture(worker_scope)

      conn = patch(conn, ~p"/api/v1/images/#{image}")

      assert json_response(conn, 400)["errors"] == ["missing \"archived_image\""]
    end

    test "returns 404 for an image of another user", %{conn: conn} do
      other_scope = user_scope_fixture() |> worker_scope_fixture()
      other_image = image_fixture(other_scope)

      assert_error_sent 404, fn ->
        patch(conn, ~p"/api/v1/images/#{other_image}")
      end
    end
  end

  describe "delete image" do
    setup [:create_worker_scope]

    test "deletes image", %{conn: conn, worker_scope: worker_scope} do
      image = image_fixture(worker_scope)

      conn = delete(conn, ~p"/api/v1/images/#{image}")

      assert response(conn, 204)
    end

    test "tries deleting image of another user", %{conn: conn} do
      other_scope = user_scope_fixture() |> worker_scope_fixture()
      other_image = image_fixture(other_scope)

      assert_error_sent 404, fn ->
        delete(conn, ~p"/api/v1/images/#{other_image.id}")
      end
    end
  end

  defp create_worker_scope(%{scope: scope}) do
    worker_scope = worker_scope_fixture(scope)

    %{worker_scope: worker_scope, worker: worker_scope.worker}
  end
end
