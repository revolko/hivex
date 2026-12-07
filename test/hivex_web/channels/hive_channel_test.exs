defmodule HivexWeb.HiveChannelTest do
  use HivexWeb.ChannelCase

  import Hivex.AccountsFixtures, only: [user_scope_fixture: 0]
  import Hivex.ContainersFixtures
  import Hivex.WorkersFixtures

  alias Hivex.Containers
  alias Hivex.Workers

  # the handlers log the paths that do not update anything
  @moduletag :capture_log

  setup do
    scope = user_scope_fixture() |> worker_scope_fixture()
    worker = scope.worker
    worker_scope = channel_scope_fixture(worker)

    {:ok, _, socket} =
      HivexWeb.WorkerSocket
      |> socket("workers:#{worker.id}", %{current_scope: worker_scope})
      |> subscribe_and_join(HivexWeb.HiveChannel, "hive:#{worker.id}")

    %{socket: socket, scope: scope}
  end

  describe "join/3" do
    test "rejects a topic for another worker", %{scope: scope} do
      other_worker = worker_fixture(user_scope_fixture())

      assert {:error, %{reason: "unauthorized"}} =
               HivexWeb.WorkerSocket
               |> socket("workers:#{scope.worker.id}", %{
                 current_scope: channel_scope_fixture(scope.worker)
               })
               |> subscribe_and_join(HivexWeb.HiveChannel, "hive:#{other_worker.id}")
    end
  end

  describe "create_container replies" do
    test "\"ok\" marks the container running", ctx do
      container = container_fixture(ctx.scope)

      push(ctx.socket, "create_container", %{"id" => container.id, "status" => "ok"})
      await_channel(ctx.socket)

      assert Containers.get_container!(ctx.scope, container.id).status == :running
    end

    test "\"error\" marks the container failed", ctx do
      container = container_fixture(ctx.scope)

      push(ctx.socket, "create_container", %{"id" => container.id, "status" => "error"})
      await_channel(ctx.socket)

      assert Containers.get_container!(ctx.scope, container.id).status == :failed
    end

    test "a container of another worker is not touched", ctx do
      other_scope = user_scope_fixture() |> worker_scope_fixture()
      container = container_fixture(other_scope)

      push(ctx.socket, "create_container", %{"id" => container.id, "status" => "ok"})
      await_channel(ctx.socket)

      assert Containers.get_container!(other_scope, container.id).status == :initialized
    end

    test "an unknown id does not take the channel down", ctx do
      push(ctx.socket, "create_container", %{"id" => -1, "status" => "ok"})
      await_channel(ctx.socket)
    end
  end

  describe "image replies" do
    test "\"ok\" marks a pulled image created", ctx do
      image = image_fixture(ctx.scope)

      push(ctx.socket, "pull_image", %{"id" => image.id, "status" => "ok"})
      await_channel(ctx.socket)

      assert Workers.get_image!(ctx.scope, image.id).status == :created
    end

    test "\"ok\" marks a built image created", ctx do
      image = built_image_fixture(ctx.scope)

      push(ctx.socket, "build_image", %{"id" => image.id, "status" => "ok"})
      await_channel(ctx.socket)

      assert Workers.get_image!(ctx.scope, image.id).status == :created
    end

    test "\"error\" marks the image failed", ctx do
      image = image_fixture(ctx.scope)

      push(ctx.socket, "pull_image", %{"id" => image.id, "status" => "error"})
      await_channel(ctx.socket)

      assert Workers.get_image!(ctx.scope, image.id).status == :failed
    end

    test "an image of another worker is not touched", ctx do
      other_scope = user_scope_fixture() |> worker_scope_fixture()
      image = image_fixture(other_scope)

      push(ctx.socket, "pull_image", %{"id" => image.id, "status" => "ok"})
      await_channel(ctx.socket)

      assert Workers.get_image!(other_scope, image.id).status == :initialized
    end

    test "an unknown id does not take the channel down", ctx do
      push(ctx.socket, "build_image", %{"id" => -1, "status" => "ok"})
      await_channel(ctx.socket)
    end
  end

  describe "delete_container replies" do
    test "\"ok\" does not take the channel down", ctx do
      push(ctx.socket, "delete_container", %{"id" => 1, "status" => "ok"})
      await_channel(ctx.socket)
    end

    test "a failure does not take the channel down", ctx do
      push(ctx.socket, "delete_container", %{"id" => 1, "status" => "error"})
      await_channel(ctx.socket)
    end
  end

  describe "unhandled replies" do
    test "an unknown event does not take the channel down", ctx do
      push(ctx.socket, "wat", %{"id" => 1})
      await_channel(ctx.socket)
    end

    test "a known event with a missing status leaves the container alone", ctx do
      container = container_fixture(ctx.scope)

      push(ctx.socket, "create_container", %{"id" => container.id})
      await_channel(ctx.socket)

      assert Containers.get_container!(ctx.scope, container.id).status == :initialized
    end
  end

  test "broadcasts are pushed to the client", %{socket: socket} do
    broadcast_from!(socket, "broadcast", %{"some" => "data"})
    assert_push "broadcast", %{"some" => "data"}
  end

  # The reply handlers return `{:noreply, socket}`, so there is nothing to
  # `assert_reply` on. A sys call is served from the same mailbox, so it only
  # returns once the pushed message has been handled -- and it exits if the
  # channel died handling it, which is the regression worth catching here.
  defp await_channel(socket) do
    :sys.get_state(socket.channel_pid)
    assert Process.alive?(socket.channel_pid)
  end
end
